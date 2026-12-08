unit unit_ROCrateExport;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  Aurelius.Engine.ObjectManager,
  unit_NotebookStorage;

type
  TROCrateExportStats = record
    ItemCount: Integer;
    FileCount: Integer;
    ValueCount: Integer;
    ZipBytes: Int64;
    Sha256: string;
  end;

function BuildProvenanceJSONLD(Manager: TObjectManager;
  const Storage: INotebookStorage; ProjectId, RootItemId: Integer;
  out Stats: TROCrateExportStats): TJSONObject;

function ExportELNCrateZip(Manager: TObjectManager;
  const Storage: INotebookStorage; ProjectId, RootItemId: Integer;
  const DestZipPath: string): TROCrateExportStats;

implementation

uses
  System.IOUtils,
  System.Hash,
  System.Zip,
  Aurelius.Criteria.Linq,
  unit_Project,
  unit_Item,
  unit_ItemTypes,
  unit_ValueSource,
  unit_User,
  unit_AnalysisSettingsModel,
  unit_FilePaths;

function IdRef(const Id: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('@id', Id);
end;

function StrArr(const Items: array of string): TJSONArray;
var
  S: string;
begin
  Result := TJSONArray.Create;
  for S in Items do
    Result.Add(S);
end;

function RefArr(const Ids: TArray<string>): TJSONArray;
var
  S: string;
begin
  Result := TJSONArray.Create;
  for S in Ids do
    Result.AddElement(IdRef(S));
end;

function SafeZipSegment(const S: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '';
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if CharInSet(C, ['a'..'z', 'A'..'Z', '0'..'9', '.', '_', '-', ' ']) then
      Result := Result + C
    else
      Result := Result + '_';
  end;
  Result := Trim(Result);
  if Result = '' then
    Result := 'file';
end;

function CollectScopeItems(Manager: TObjectManager;
  ProjectId, RootItemId: Integer; out Project: TProject): TArray<TItem>;
var
  AllItems: TList<TItem>;
  ById: TDictionary<Integer, TItem>;
  Included: TDictionary<Integer, Boolean>;
  Item, Cur: TItem;
  List: TList<TItem>;
  FoundRoot: Boolean;
begin
  Project := nil;
  if RootItemId > 0 then
  begin
    Cur := Manager.Find<TItem>(RootItemId);
    if (Cur = nil) or Cur.IsDeleted then
      raise Exception.CreateFmt('Item not found: %d', [RootItemId]);
    ProjectId := Cur.ProjectID;
  end;
  Project := Manager.Find<TProject>(ProjectId);
  if Project = nil then
    raise Exception.CreateFmt('Project not found: %d', [ProjectId]);

  AllItems := Manager.Find<TItem>
    .Where((Linq['ProjectID'] = ProjectId) and (Linq['IsDeleted'] = False))
    .OrderBy('Id')
    .List;
  ById := TDictionary<Integer, TItem>.Create;
  Included := TDictionary<Integer, Boolean>.Create;
  List := TList<TItem>.Create;
  try
    for Item in AllItems do
      ById.AddOrSetValue(Item.Id, Item);
    for Item in AllItems do
    begin
      if RootItemId <= 0 then
      begin
        Included.AddOrSetValue(Item.Id, True);
        List.Add(Item);
      end
      else
      begin
        FoundRoot := False;
        Cur := Item;
        while Assigned(Cur) do
        begin
          if Cur.Id = RootItemId then
          begin
            FoundRoot := True;
            Break;
          end;
          if Cur.Parent <= 0 then
            Break;
          if not ById.TryGetValue(Cur.Parent, Cur) then
            Break;
        end;
        if FoundRoot then
        begin
          Included.AddOrSetValue(Item.Id, True);
          List.Add(Item);
        end;
      end;
    end;
    Result := List.ToArray;
  finally
    List.Free;
    Included.Free;
    ById.Free;
    AllItems.Free;
  end;
end;

function BuildProvenanceData(Manager: TObjectManager;
  const Storage: INotebookStorage; ProjectId, RootItemId: Integer;
  out Stats: TROCrateExportStats;
  const ZipEntries: TDictionary<string, string>): TJSONObject;
var
  Project: TProject;
  Items: TArray<TItem>;
  Item: TItem;
  F: unit_Item.TFile;
  Val: TValue;
  Inp: TDerivedValueInput;
  Graph: TJSONArray;
  CtxArr, RootParts, ItemParts, UsedArr: TJSONArray;
  CtxObj, MetaNode, RootNode, ItemNode, FileNode, ValNode, ActNode, AgentNode: TJSONObject;
  Settings: TAnalysisSettingsModel;
  SeenAgents: TDictionary<string, Boolean>;
  FileIdToUri: TDictionary<Int64, string>;
  ItemZipDir, RelStorage, ZipPath, Snap, Sha, AgentId, UserLabel: string;
  RawBytes: TBytes;
  Hasher: THashSHA2;
  U: TUser;
  SourceKindStr: string;
  DerivedFromIds: TList<string>;

  function FileRefUri(AFileId: Int64): string;
  begin
    if not FileIdToUri.TryGetValue(AFileId, Result) then
      Result := Format('#file-%d', [AFileId]);
  end;
begin
  Stats := Default(TROCrateExportStats);
  Items := CollectScopeItems(Manager, ProjectId, RootItemId, Project);

  Result := nil;
  FileIdToUri := nil;
  Settings := nil;
  SeenAgents := nil;
  try
    try
      FileIdToUri := TDictionary<Int64, string>.Create;
      for Item in Items do
        for F in Item.Files do
          FileIdToUri.AddOrSetValue(F.Id,
            Format('items/%d/%s', [Item.Id, SafeZipSegment(F.FullName)]));

      Result := TJSONObject.Create;
      Graph := TJSONArray.Create;
      CtxArr := TJSONArray.Create;
      CtxArr.Add('https://w3id.org/ro/crate/1.1/context');
      CtxObj := TJSONObject.Create;
      CtxObj.AddPair('prov', 'http://www.w3.org/ns/prov#');
      CtxObj.AddPair('eln', 'https://aps-techno.github.io/eln/ns#');
      CtxArr.AddElement(CtxObj);
      Result.AddPair('@context', CtxArr);
      Result.AddPair('@graph', Graph);

      MetaNode := TJSONObject.Create;
      MetaNode.AddPair('@id', 'ro-crate-metadata.json');
      MetaNode.AddPair('@type', 'CreativeWork');
      MetaNode.AddPair('conformsTo', IdRef('https://w3id.org/ro/crate/1.1'));
      MetaNode.AddPair('about', IdRef('./'));
      Graph.AddElement(MetaNode);

      RootNode := TJSONObject.Create;
      RootNode.AddPair('@id', './');
      RootNode.AddPair('@type', 'Dataset');
      RootNode.AddPair('name', Project.Title);
      if Project.Description <> '' then
        RootNode.AddPair('description', Project.Description);
      RootParts := TJSONArray.Create;
      RootNode.AddPair('hasPart', RootParts);
      Graph.AddElement(RootNode);

      Settings := TAnalysisSettingsModel.Create(Manager);
      SeenAgents := TDictionary<string, Boolean>.Create;
    for Item in Items do
    begin
      Inc(Stats.ItemCount);
      ItemZipDir := Format('items/%d/', [Item.Id]);
      RootParts.AddElement(IdRef(ItemZipDir));

      ItemNode := TJSONObject.Create;
      ItemNode.AddPair('@id', ItemZipDir);
      ItemNode.AddPair('@type', 'Dataset');
      ItemNode.AddPair('name', Item.Title);
      ItemNode.AddPair('eln:itemId', TJSONNumber.Create(Item.Id));
      if Item.Parent > 0 then
        ItemNode.AddPair('isPartOf', IdRef(Format('items/%d/', [Item.Parent])));
      if Item.Description <> '' then
        ItemNode.AddPair('description', Item.Description);
      ItemParts := TJSONArray.Create;
      ItemNode.AddPair('hasPart', ItemParts);
      Graph.AddElement(ItemNode);

      for F in Item.Files do
      begin
        Inc(Stats.FileCount);
        ZipPath := ItemZipDir + SafeZipSegment(F.FullName);
        if Assigned(ZipEntries) then
        begin
          RelStorage := AttachmentRelativePath(Project.FileFolder,
            Item.FolderName, F.FullName);
          if Assigned(Storage) and Storage.Exists(RelStorage) then
            ZipEntries.AddOrSetValue(ZipPath, RelStorage);
        end;
        ItemParts.AddElement(IdRef(ZipPath));

        FileNode := TJSONObject.Create;
        FileNode.AddPair('@id', ZipPath);
        FileNode.AddPair('@type', StrArr(['File', 'prov:Entity']));
        FileNode.AddPair('name', F.FullName);
        FileNode.AddPair('eln:fileId', TJSONNumber.Create(F.Id));
        if F.Hash <> '' then
          FileNode.AddPair('eln:md5', F.Hash);
        if Assigned(Storage) then
        begin
          RelStorage := AttachmentRelativePath(Project.FileFolder,
            Item.FolderName, F.FullName);
          if Storage.Exists(RelStorage) then
          begin
            RawBytes := Storage.ReadBytes(RelStorage);
            Hasher := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
            if Length(RawBytes) > 0 then
              Hasher.Update(RawBytes[0], Length(RawBytes));
            Sha := LowerCase(Hasher.HashAsString);
            FileNode.AddPair('sha256', Sha);
          end;
        end;
        if F.SourceFileId.HasValue and (F.SourceFileId.Value > 0) then
          FileNode.AddPair('prov:wasDerivedFrom',
            IdRef(FileRefUri(F.SourceFileId.Value)));
        FileNode.AddPair('eln:fileRef', IdRef(Format('#file-%d', [F.Id])));
        Graph.AddElement(FileNode);
      end;

      for Val in Item.Values do
      begin
        Inc(Stats.ValueCount);
        ItemParts.AddElement(IdRef(Format('#value-%d', [Val.Id])));

        ValNode := TJSONObject.Create;
        ValNode.AddPair('@id', Format('#value-%d', [Val.Id]));
        ValNode.AddPair('@type', StrArr(['PropertyValue', 'prov:Entity']));
        if Assigned(Val.ValueType) then
        begin
          ValNode.AddPair('name', Val.ValueType.Title);
          ValNode.AddPair('unitText', Val.ValueType.Units);
        end;
        ValNode.AddPair('value', TJSONNumber.Create(Val.Value));
        ValNode.AddPair('eln:tolerance', TJSONNumber.Create(Val.Tol));
        SourceKindStr := SourceKindName(Val.EffectiveSourceKind);
        ValNode.AddPair('eln:sourceKind', SourceKindStr);
        if Val.CreatedClient.HasValue and (Val.CreatedClient.Value <> '') then
          ValNode.AddPair('eln:createdClient', Val.CreatedClient.Value);
        if Val.CreatedSessionId.HasValue and (Val.CreatedSessionId.Value <> '') then
          ValNode.AddPair('eln:createdSessionId', Val.CreatedSessionId.Value);
        ValNode.AddPair('prov:wasGeneratedBy',
          IdRef(Format('#activity-value-%d', [Val.Id])));
        Graph.AddElement(ValNode);

        DerivedFromIds := TList<string>.Create;
        try
          if Val.SourceFileId.HasValue and (Val.SourceFileId.Value > 0) then
            DerivedFromIds.Add(FileRefUri(Val.SourceFileId.Value));

          ActNode := TJSONObject.Create;
          try
            ActNode.AddPair('@id', Format('#activity-value-%d', [Val.Id]));
            ActNode.AddPair('@type', StrArr(['CreateAction', 'prov:Activity']));
            ActNode.AddPair('name', Format('Record %s value %d', [SourceKindStr, Val.Id]));
            ActNode.AddPair('prov:generated', IdRef(Format('#value-%d', [Val.Id])));

            UsedArr := TJSONArray.Create;
            try
              if Val.SourceFileId.HasValue and (Val.SourceFileId.Value > 0) then
                UsedArr.AddElement(IdRef(FileRefUri(Val.SourceFileId.Value)));
              if Val.EffectiveSourceKind = vskReader then
              begin
                ActNode.AddPair('eln:readerId', Val.ReaderId);
                ActNode.AddPair('eln:readerVersion', Val.ReaderVersion);
                ActNode.AddPair('eln:keyName', Val.KeyName);
                if Val.ReaderUnits.HasValue then
                  ActNode.AddPair('eln:readerUnits', Val.ReaderUnits.Value);
                if Val.ConversionFactor.HasValue then
                  ActNode.AddPair('eln:conversionFactor',
                    TJSONNumber.Create(Val.ConversionFactor.Value));
                Settings.LoadSnapshot(Val, Snap);
                if Snap <> '' then
                  ActNode.AddPair('eln:analysisSnapshot', Snap);
                AgentId := '#reader-' + Val.ReaderId + '@' + Val.ReaderVersion;
                if not SeenAgents.ContainsKey(AgentId) then
                begin
                  SeenAgents.Add(AgentId, True);
                  AgentNode := TJSONObject.Create;
                  AgentNode.AddPair('@id', AgentId);
                  AgentNode.AddPair('@type', StrArr(['SoftwareApplication', 'prov:SoftwareAgent']));
                  AgentNode.AddPair('name', Val.ReaderId);
                  AgentNode.AddPair('softwareVersion', Val.ReaderVersion);
                  Graph.AddElement(AgentNode);
                end;
                ActNode.AddPair('prov:wasAssociatedWith', IdRef(AgentId));
              end
              else if Val.EffectiveSourceKind = vskDerived then
              begin
                if Val.FormulaId.HasValue then
                  ActNode.AddPair('eln:formulaId', Val.FormulaId.Value);
                if Val.FormulaVersion.HasValue then
                  ActNode.AddPair('eln:formulaVersion', TJSONNumber.Create(Val.FormulaVersion.Value));
                for Inp in Val.DerivedInputs do
                begin
                  UsedArr.AddElement(IdRef(Format('#value-%d', [Inp.InputValueId])));
                  DerivedFromIds.Add(Format('#value-%d', [Inp.InputValueId]));
                end;
              end;
              if UsedArr.Count > 0 then
              begin
                ActNode.AddPair('prov:used', UsedArr);
                UsedArr := nil;
              end;
            finally
              UsedArr.Free;
            end;

            if DerivedFromIds.Count = 1 then
              ValNode.AddPair('prov:wasDerivedFrom', IdRef(DerivedFromIds[0]))
            else if DerivedFromIds.Count > 1 then
              ValNode.AddPair('prov:wasDerivedFrom', RefArr(DerivedFromIds.ToArray));

            if Val.CreatedBy.HasValue and (Val.CreatedBy.Value > 0) then
            begin
              AgentId := Format('#user-%d', [Val.CreatedBy.Value]);
              if not SeenAgents.ContainsKey(AgentId) then
              begin
                SeenAgents.Add(AgentId, True);
                U := Manager.Find<TUser>(Val.CreatedBy.Value);
                if Assigned(U) then
                  UserLabel := Trim(U.FirstName + ' ' + U.LastName)
                else
                  UserLabel := Format('User %d', [Val.CreatedBy.Value]);
                AgentNode := TJSONObject.Create;
                AgentNode.AddPair('@id', AgentId);
                AgentNode.AddPair('@type', StrArr(['Person', 'prov:Person']));
                AgentNode.AddPair('name', UserLabel);
                Graph.AddElement(AgentNode);
              end;
              ValNode.AddPair('prov:wasAttributedTo', IdRef(AgentId));
            end;
            Graph.AddElement(ActNode);
            ActNode := nil;
          finally
            ActNode.Free;
          end;
        finally
          DerivedFromIds.Free;
        end;
      end;
    end;
    except
      FreeAndNil(Result);
      raise;
    end;
  finally
    FileIdToUri.Free;
    SeenAgents.Free;
    Settings.Free;
  end;
end;

function BuildProvenanceJSONLD(Manager: TObjectManager;
  const Storage: INotebookStorage; ProjectId, RootItemId: Integer;
  out Stats: TROCrateExportStats): TJSONObject;
begin
  Result := BuildProvenanceData(Manager, Storage, ProjectId, RootItemId, Stats, nil);
end;

function ExportELNCrateZip(Manager: TObjectManager;
  const Storage: INotebookStorage; ProjectId, RootItemId: Integer;
  const DestZipPath: string): TROCrateExportStats;
var
  JsonObj: TJSONObject;
  ZipEntries: TDictionary<string, string>;
  Zip: TZipFile;
  MetaBytes, FileBytes: TBytes;
  MetaStream, FileStream: TBytesStream;
  FS: TFileStream;
  Pair: TPair<string, string>;
  Dir: string;
begin
  ZipEntries := TDictionary<string, string>.Create;
  try
    JsonObj := BuildProvenanceData(Manager, Storage, ProjectId, RootItemId,
      Result, ZipEntries);
    try
      Dir := ExtractFileDir(DestZipPath);
      if (Dir <> '') and not TDirectory.Exists(Dir) then
        ForceDirectories(Dir);
      if System.IOUtils.TFile.Exists(DestZipPath) then
        System.IOUtils.TFile.Delete(DestZipPath);
      MetaBytes := TEncoding.UTF8.GetBytes(JsonObj.Format(2));
      Zip := TZipFile.Create;
      try
        Zip.Open(DestZipPath, zmWrite);
        MetaStream := TBytesStream.Create(MetaBytes);
        try
          Zip.Add(MetaStream, 'ro-crate-metadata.json');
        finally
          MetaStream.Free;
        end;
        for Pair in ZipEntries do
        begin
          FileBytes := Storage.ReadBytes(Pair.Value);
          FileStream := TBytesStream.Create(FileBytes);
          try
            Zip.Add(FileStream, Pair.Key);
          finally
            FileStream.Free;
          end;
        end;
        Zip.Close;
      finally
        Zip.Free;
      end;
      FS := TFileStream.Create(DestZipPath, fmOpenRead or fmShareDenyNone);
      try
        Result.ZipBytes := FS.Size;
      finally
        FS.Free;
      end;
      Result.Sha256 := LowerCase(THashSHA2.GetHashStringFromFile(DestZipPath,
        THashSHA2.TSHA2Version.SHA256));
    finally
      JsonObj.Free;
    end;
  finally
    ZipEntries.Free;
  end;
end;

end.
