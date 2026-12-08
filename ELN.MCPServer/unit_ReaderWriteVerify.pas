unit unit_ReaderWriteVerify;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  unit_MCPTools,
  unit_ValueSource,
  unit_ValueDrift;

type
  TReaderWriteVerifier = class
  private
    FContext: TToolContext;
    FLocalFiles: TDictionary<Int64, string>;
    FRuns: TDictionary<string, TReaderRun>;
    function RunFor(FileId: Int64; const AnalysisSnapshot: string): TReaderRun;
  public
    constructor Create(const AContext: TToolContext);
    destructor Destroy; override;
    procedure Verify(const Source: TValueSourceInfo; SubmittedValue: Double;
      const AnalysisSnapshot: string);
  end;

implementation

uses
  System.JSON,
  System.StrUtils,
  unit_Project,
  unit_Item,
  unit_ItemTypes,
  unit_FilePaths,
  unit_ELNPluginTypes,
  unit_ToolDownloads;

function SnapshotKeyPresent(const Keys: TArray<string>;
  const KeyName: string): Boolean;
var
  K: string;
begin
  for K in Keys do
    if K = KeyName then
      Exit(True);
  Result := False;
end;

function SnapshotFileHash(const Snapshot: string): string;
var
  Parsed: TJSONValue;
  Field: TJSONValue;
begin
  Result := '';
  if Snapshot = '' then
    Exit;
  Parsed := TJSONObject.ParseJSONValue(Snapshot);
  try
    if Parsed is TJSONObject then
    begin
      Field := TJSONObject(Parsed).GetValue('file_hash');
      if (Field is TJSONString) and not (Field is TJSONNumber) then
        Result := Field.Value;
    end;
  finally
    Parsed.Free;
  end;
end;

constructor TReaderWriteVerifier.Create(const AContext: TToolContext);
begin
  inherited Create;
  FContext := AContext;
  FLocalFiles := TDictionary<Int64, string>.Create;
  FRuns := TDictionary<string, TReaderRun>.Create;
end;

destructor TReaderWriteVerifier.Destroy;
var
  Path: string;
begin
  for Path in FLocalFiles.Values do
    DeleteLocalDownload(Path);
  FLocalFiles.Free;
  FRuns.Free;
  inherited Destroy;
end;

function TReaderWriteVerifier.RunFor(FileId: Int64;
  const AnalysisSnapshot: string): TReaderRun;
var
  CacheKey, LocalPath, Ext: string;
  F: TFile;
  Project: TProject;
  KeyValues: TArray<TPluginKeyValue>;
  I: Integer;
begin
  CacheKey := IntToStr(FileId) + '|' + AnalysisSnapshot;
  if FRuns.TryGetValue(CacheKey, Result) then
    Exit;

  Result := Default(TReaderRun);
  if FContext.Storage = nil then
  begin
    Result.Error := 'This server has no notebook storage.';
    FRuns.Add(CacheKey, Result);
    Exit;
  end;
  F := FContext.Manager.Find<TFile>(FileId);
  if (F = nil) or (F.Item = nil) then
  begin
    Result.Error := Format('Source file %d not found.', [FileId]);
    FRuns.Add(CacheKey, Result);
    Exit;
  end;
  Project := FContext.Manager.Find<TProject>(F.Item.ProjectID);
  if (Project = nil) or (F.FileType = nil) then
  begin
    Result.Error := Format('Storage path of file %d cannot be resolved.', [FileId]);
    FRuns.Add(CacheKey, Result);
    Exit;
  end;
  if not FLocalFiles.TryGetValue(FileId, LocalPath) then
  begin
    if not FContext.Storage.Exists(AttachmentRelativePath(Project.FileFolder,
      F.Item.FolderName, F.FullName)) then
    begin
      Result.FileMissing := True;
      Result.Error := Format('File %d is not in notebook storage.', [FileId]);
      FRuns.Add(CacheKey, Result);
      Exit;
    end;
    LocalPath := DownloadFileToLocal(FContext, FileId);
    FLocalFiles.Add(FileId, LocalPath);
  end;

  Ext := FileFormatExtension(F.Title + F.FileType.Ext, F.FileType.Ext);
  try
    KeyValues := FContext.PluginHost.ExtractReaderSnapshotReplay(LocalPath,
      Ext, FileId, AnalysisSnapshot, Result.ReaderId, Result.ReaderVersion,
      Result.CurrentFileHash, Result.AnalysisStatus, Result.SnapshotKeys);
    SetLength(Result.Values, Length(KeyValues));
    for I := 0 to High(KeyValues) do
    begin
      Result.Values[I].Name := KeyValues[I].Name;
      Result.Values[I].Value := KeyValues[I].Value;
      Result.Values[I].Units := KeyValues[I].Units;
    end;
    Result.Succeeded := True;
  except
    on E: Exception do
      Result.Error := E.Message;
  end;
  FRuns.Add(CacheKey, Result);
end;

procedure TReaderWriteVerifier.Verify(const Source: TValueSourceInfo;
  SubmittedValue: Double; const AnalysisSnapshot: string);
var
  Run: TReaderRun;
  KV: TReaderKeyValue;
  Found: Boolean;
  EmittedValue: Double;
  EmittedUnits, ExpectedUnits, SnapHash: string;
begin
  if (Source.Kind <> vskReader) or (FContext.PluginHost = nil) then
    Exit;

  Run := RunFor(Source.FileId, AnalysisSnapshot);
  if not Run.Succeeded then
    raise Exception.CreateFmt('reader_verification_failed: %s', [Run.Error]);
  if not SameText(Run.ReaderId, Source.ReaderId) then
    raise Exception.CreateFmt(
      'reader_verification_failed: file %d routes to reader "%s", not "%s".',
      [Source.FileId, Run.ReaderId, Source.ReaderId]);
  if not SameText(Run.ReaderVersion, Source.ReaderVersion) then
    raise Exception.CreateFmt(
      'reader_verification_failed: reader "%s" version is "%s", not "%s".',
      [Run.ReaderId, Run.ReaderVersion, Source.ReaderVersion]);

  Found := False;
  EmittedValue := 0;
  EmittedUnits := '';
  for KV in Run.Values do
    if KV.Name = Source.KeyName then
    begin
      Found := True;
      EmittedValue := KV.Value;
      EmittedUnits := KV.Units;
      Break;
    end;
  if not Found then
    raise Exception.CreateFmt(
      'reader_verification_failed: key "%s" not extracted from file %d by %s.',
      [Source.KeyName, Source.FileId, Run.ReaderId]);

  ExpectedUnits := '';
  if Source.ReaderUnits.HasValue then
    ExpectedUnits := Source.ReaderUnits.Value;
  if not SameText(EmittedUnits, ExpectedUnits) then
    raise Exception.CreateFmt(
      'reader_verification_failed: key "%s" emitted units "%s", not "%s".',
      [Source.KeyName, EmittedUnits, ExpectedUnits]);

  if SnapshotKeyPresent(Run.SnapshotKeys, Source.KeyName) and
    (AnalysisSnapshot = '') then
    raise Exception.CreateFmt(
      'reader_verification_failed: key "%s" requires analysis_snapshot from extraction.',
      [Source.KeyName]);

  if AnalysisSnapshot <> '' then
  begin
    SnapHash := SnapshotFileHash(AnalysisSnapshot);
    if not SameText(SnapHash, Run.CurrentFileHash) then
      raise Exception.CreateFmt(
        'reader_verification_failed: analysis_snapshot file_hash does not match file %d.',
        [Source.FileId]);
    if SameText(Run.AnalysisStatus, 'interval_unusable') then
      raise Exception.CreateFmt(
        'reader_verification_failed: analysis_snapshot interval is unusable for key "%s".',
        [Source.KeyName]);
  end;

  if not Source.ConversionFactor.HasValue then
    raise Exception.Create('reader_verification_failed: missing conversion_factor.');

  if ValuesDiffer(SubmittedValue, EmittedValue * Source.ConversionFactor.Value) then
    raise Exception.CreateFmt(
      'reader_verification_failed: submitted value %g does not match reader output %g (%s * %g).',
      [SubmittedValue, EmittedValue * Source.ConversionFactor.Value,
       Source.KeyName, Source.ConversionFactor.Value]);
end;

end.
