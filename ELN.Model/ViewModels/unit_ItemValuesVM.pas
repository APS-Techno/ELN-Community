unit unit_ItemValuesVM;

interface

uses
  System.SysUtils, System.Classes,
  unit_ItemTypes, unit_Item, unit_ValueType, unit_ItemModel;

type
  TValueFields = record
    TypeId: Integer;
    RecType: TRecType;
    Value: Double;
    Tol: Double;
    Description: string;
    class function Read(V: TValue): TValueFields; static;
    function SameAs(const Other: TValueFields): Boolean;
  end;
  TValueRow = record
    Quantity: string;
    Value: string;
    Kind: string;
    Note: string;
  end;

  TItemValuesVM = class
  private
    FValuesDisplay: TArray<string>;
    FValueRows: TArray<TValueRow>;
    class function BuildValueRow(Val: TValue): TValueRow; static;
    class function FormatValueLine(Val: TValue): string; static;
  protected
    FItemModel: TItemModel;
    FUserId: Integer;
    FItem: TItem;
    FOwnItem: Boolean;
    FIsEditMode: Boolean;
    FOnChanged: TNotifyEvent;
    procedure DoChanged;
    procedure RefreshValuesDisplay;
  public
    constructor Create(AItemModel: TItemModel; AUserId: Integer);
    destructor Destroy; override;

    procedure BeginNew;
    procedure BeginEdit(AItem: TItem);

    procedure AddValue(AValueType: TValueType; ARecType: TRecType;
      AValue, ATol: Double; const ADesc: string);
    procedure DeleteValue(Index: Integer);
    procedure ValueEdited(Value: TValue; const Before: TValueFields);
    procedure MoveNewValuesTo(Target: TItem);
    function IndexOfValue(AValueId: Integer): Integer;

    class function ValueSummary(V: TValue): string; static;

    property Item: TItem read FItem;
    property IsEditMode: Boolean read FIsEditMode;
    property ValuesDisplay: TArray<string> read FValuesDisplay;
    property ValueRows: TArray<TValueRow> read FValueRows;
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
  end;

implementation

uses
  unit_ValueTypeModel,
  unit_ValueSource,
  unit_TimeHelper;

class function TValueFields.Read(V: TValue): TValueFields;
begin
  if Assigned(V.ValueType) then
    Result.TypeId := V.ValueType.Id
  else
    Result.TypeId := 0;
  Result.RecType := V.RecType;
  Result.Value := V.Value;
  Result.Tol := V.Tol;
  Result.Description := V.Description;
end;

function TValueFields.SameAs(const Other: TValueFields): Boolean;
begin
  Result := (TypeId = Other.TypeId) and (RecType = Other.RecType) and
    (Value = Other.Value) and (Tol = Other.Tol) and
    (Description = Other.Description);
end;

constructor TItemValuesVM.Create(AItemModel: TItemModel; AUserId: Integer);
begin
  inherited Create;
  FItemModel := AItemModel;
  FUserId := AUserId;
end;

destructor TItemValuesVM.Destroy;
begin
  if FOwnItem then
    FreeAndNil(FItem);
  inherited;
end;

procedure TItemValuesVM.DoChanged;
begin
  if Assigned(FOnChanged) then
    FOnChanged(Self);
end;

procedure TItemValuesVM.BeginNew;
begin
  if FOwnItem then
    FreeAndNil(FItem);
  FIsEditMode := False;
  FItem := TItem.Create;
  FOwnItem := True;
  RefreshValuesDisplay;
end;

procedure TItemValuesVM.BeginEdit(AItem: TItem);
begin
  if FOwnItem then
    FreeAndNil(FItem);
  FIsEditMode := True;
  FItem := AItem;
  FOwnItem := False;
  RefreshValuesDisplay;
end;

procedure TItemValuesVM.AddValue(AValueType: TValueType; ARecType: TRecType;
  AValue, ATol: Double; const ADesc: string);
var
  V: TValue;
begin
  if not Assigned(FItem) then Exit;

  if FIsEditMode then
    FItemModel.AddValue(AValueType, ARecType, AValue, FUserId, FItem, ATol,
      ADesc, TValueSourceInfo.Manual)
  else
  begin
    V := TValue.Create;
    V.ValueType := AValueType;
    V.RecType := ARecType;
    V.Value := AValue;
    V.Tol := ATol;
    V.Description := ADesc;
    V.Item := FItem;
    ApplySource(V, TValueSourceInfo.Manual);
    FItem.Values.Add(V);
  end;

  RefreshValuesDisplay;
  DoChanged;
end;

procedure TItemValuesVM.DeleteValue(Index: Integer);
begin
  if not Assigned(FItem) then Exit;
  if (Index < 0) or (Index >= FItem.Values.Count) then Exit;

  if FIsEditMode then
    FItemModel.RemoveValue(FItem.Values[Index], FItem, FUserId)
  else
    FItem.Values.Delete(Index);

  RefreshValuesDisplay;
  DoChanged;
end;

procedure TItemValuesVM.ValueEdited(Value: TValue; const Before: TValueFields);
begin
  if not Assigned(FItem) then Exit;
  if FIsEditMode then
  begin
    if not Before.SameAs(TValueFields.Read(Value)) then
    begin
      Value.ModifiedDate := UTCNow;
      Value.ModifiedBy := FUserId;
    end;
    if not FItemModel.UpdateItem(FItem, FUserId) then Exit;
  end;
  RefreshValuesDisplay;
  DoChanged;
end;

procedure TItemValuesVM.MoveNewValuesTo(Target: TItem);
var
  Value: TValue;
begin
  if FIsEditMode or not Assigned(FItem) then Exit;
  while FItem.Values.Count > 0 do
  begin
    Value := FItem.Values.Extract(FItem.Values[0]);
    Value.Item := Target;
    Target.Values.Add(Value);
  end;
  RefreshValuesDisplay;
end;

function TItemValuesVM.IndexOfValue(AValueId: Integer): Integer;
var
  I: Integer;
begin
  if Assigned(FItem) and (AValueId > 0) then
    for I := 0 to FItem.Values.Count - 1 do
      if FItem.Values[I].Id = AValueId then
        Exit(I);
  Result := -1;
end;

class function TItemValuesVM.BuildValueRow(Val: TValue): TValueRow;
begin
  Result.Quantity := Val.ValueType.Symbol;
  Result.Value := FormatSIValue(Val.Value, Val.ValueType.Units);
  case Val.RecType of
    EXP_CONDITION: Result.Kind := 'Condition';
    TEST_RESULT:   Result.Kind := 'Result';
  else
    Result.Kind := '';
  end;
  Result.Note := Val.Description;
end;

class function TItemValuesVM.FormatValueLine(Val: TValue): string;
var
  Row: TValueRow;
begin
  Row := BuildValueRow(Val);
  Result := Row.Quantity + ' = ' + Row.Value + ' [' + Row.Kind + ']';
  if Row.Note <> '' then
    Result := Result + '  '#$2014' ' + Row.Note;
end;

class function TItemValuesVM.ValueSummary(V: TValue): string;
var
  Row: TValueRow;
begin
  Row := BuildValueRow(V);
  Result := Row.Quantity + ' = ' + Row.Value;
  if V.Tol > 0 then
    Result := Result + ' '#$00B1' ' + FormatSIValue(V.Tol, V.ValueType.Units);
  Result := Result + ' [' + Row.Kind + ']';
end;

procedure TItemValuesVM.RefreshValuesDisplay;
var
  I: Integer;
begin
  if not Assigned(FItem) then
  begin
    SetLength(FValuesDisplay, 0);
    SetLength(FValueRows, 0);
    Exit;
  end;
  SetLength(FValuesDisplay, FItem.Values.Count);
  SetLength(FValueRows, FItem.Values.Count);
  for I := 0 to FItem.Values.Count - 1 do
  begin
    FValuesDisplay[I] := FormatValueLine(FItem.Values[I]);
    FValueRows[I] := BuildValueRow(FItem.Values[I]);
  end;
end;

end.
