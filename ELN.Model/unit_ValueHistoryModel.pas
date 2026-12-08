unit unit_ValueHistoryModel;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Aurelius.Engine.ObjectManager,
  unit_Item,
  unit_ValueHistory;

function RecordValueHistory(Manager: TObjectManager; Val: TValue;
  const Operation, SnapshotJson: string; ChangedBy: Integer;
  const ClientInfo: string = ''; const SessionId: string = ''): TValueHistory;

function ListValueHistoryForValue(Manager: TObjectManager;
  ValueId: Integer): TArray<TValueHistory>;

function ListValueHistoryForItem(Manager: TObjectManager;
  ItemId: Integer): TArray<TValueHistory>;

implementation

uses
  Aurelius.Criteria.Linq,
  unit_TimeHelper;

function NextRevisionNo(Manager: TObjectManager; ValueId: Integer): Integer;
var
  Existing: TList<TValueHistory>;
  Row: TValueHistory;
begin
  Result := 0;
  Existing := Manager.Find<TValueHistory>
    .Where(Linq['ValueId'] = ValueId)
    .List;
  try
    for Row in Existing do
      if Row.RevisionNo > Result then
        Result := Row.RevisionNo;
  finally
    Existing.Free;
  end;
  Inc(Result);
end;

function RecordValueHistory(Manager: TObjectManager; Val: TValue;
  const Operation, SnapshotJson: string; ChangedBy: Integer;
  const ClientInfo, SessionId: string): TValueHistory;
var
  Hist: TValueHistory;
begin
  Result := nil;
  if (Manager = nil) or (Val = nil) or (Val.Id <= 0) then
    Exit;
  Hist := TValueHistory.Create;
  Hist.ValueId := Val.Id;
  if Assigned(Val.Item) then
    Hist.ItemId := Val.Item.Id
  else
    Hist.ItemId := 0;
  Hist.RevisionNo := NextRevisionNo(Manager, Val.Id);
  Hist.Operation := Copy(Operation, 1, 20);
  Hist.ChangedDate := UTCNow;
  if ChangedBy > 0 then
    Hist.ChangedBy := ChangedBy;
  if Trim(ClientInfo) <> '' then
    Hist.ClientInfo := Copy(Trim(ClientInfo), 1, 200);
  if Trim(SessionId) <> '' then
    Hist.SessionId := Copy(Trim(SessionId), 1, 64);
  if Assigned(Val.ValueType) then
    Hist.OldTypeId := Val.ValueType.Id
  else
    Hist.OldTypeId := 0;
  Hist.OldRecType := Val.RecType;
  Hist.OldValue := Val.Value;
  Hist.OldTolerance := Val.Tol;
  if Val.Description <> '' then
    Hist.OldDescription := Copy(Val.Description, 1, 1000);
  Hist.OldSourceKind := Val.SourceKind;
  Hist.OldSourceFileId := Val.SourceFileId;
  if Val.ReaderId <> '' then
    Hist.OldReaderId := Copy(Val.ReaderId, 1, 100);
  if Val.ReaderVersion <> '' then
    Hist.OldReaderVersion := Copy(Val.ReaderVersion, 1, 50);
  if Val.KeyName <> '' then
    Hist.OldKeyName := Copy(Val.KeyName, 1, 255);
  if Val.ReaderUnits.HasValue then
    Hist.OldReaderUnits := Copy(Val.ReaderUnits.Value, 1, 100);
  Hist.OldConversionFactor := Val.ConversionFactor;
  if Val.SourceNote <> '' then
    Hist.OldSourceNote := Copy(Val.SourceNote, 1, 1000);
  if Val.FormulaId.HasValue then
    Hist.OldFormulaId := Copy(Val.FormulaId.Value, 1, 100);
  Hist.OldFormulaVersion := Val.FormulaVersion;
  if SnapshotJson <> '' then
    Hist.OldSnapshotJson := Copy(SnapshotJson, 1, 2000);
  Manager.Save(Hist);
  Result := Hist;
end;

function ListValueHistoryForValue(Manager: TObjectManager;
  ValueId: Integer): TArray<TValueHistory>;
var
  Rows: TList<TValueHistory>;
begin
  Rows := Manager.Find<TValueHistory>
    .Where(Linq['ValueId'] = ValueId)
    .OrderBy('RevisionNo')
    .List;
  try
    Result := Rows.ToArray;
  finally
    Rows.Free;
  end;
end;

function ListValueHistoryForItem(Manager: TObjectManager;
  ItemId: Integer): TArray<TValueHistory>;
var
  Rows: TList<TValueHistory>;
begin
  Rows := Manager.Find<TValueHistory>
    .Where(Linq['ItemId'] = ItemId)
    .OrderBy('ValueId')
    .OrderBy('RevisionNo')
    .List;
  try
    Result := Rows.ToArray;
  finally
    Rows.Free;
  end;
end;

end.
