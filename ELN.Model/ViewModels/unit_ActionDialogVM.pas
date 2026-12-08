unit unit_ActionDialogVM;

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections,
  unit_ItemTypes, unit_Item, unit_ActionType, unit_Equipment, unit_EquipmentType,
  unit_ValueType, unit_ActionTypeModel, unit_EquipmentModel, unit_ItemModel,
  unit_ItemValuesVM;

type
  TValueFields = unit_ItemValuesVM.TValueFields;
  TValueRow = unit_ItemValuesVM.TValueRow;

  TActionDialogVM = class(TItemValuesVM)
  private
    FActionTypeModel: TActionTypeModel;
    FEquipmentModel: TEquipmentModel;

    FAllowedLevels: TItemLevels;
    FLevel: TItemLevel;
    FItemTypes: TArray<TItemType>;
    FSelectedItemTypeIndex: Integer;

    FAllActionTypes: TActionTypes;
    FActionTypes: TActionTypes;
    FSelectedActionTypeIndex: Integer;

    FEquipments: TEquipments;
    FSelectedEquipmentIndex: Integer;

    FTitle: string;
    FDescription: string;
    FProperties: string;

    procedure FilterItemTypes;
    procedure FilterActionTypes;
    procedure FilterEquipments;
  public
    constructor Create(
      AActionTypeModel: TActionTypeModel;
      AEquipmentModel: TEquipmentModel;
      AItemModel: TItemModel;
      AUserId: Integer);
    destructor Destroy; override;

    procedure LoadForNew(AllowedLevels: TItemLevels);
    procedure Prefill(AItem: TItem);
    procedure LoadForEdit(Item: TItem; AllowedLevels: TItemLevels);

    procedure SetLevel(Value: TItemLevel);
    procedure SetItemTypeIndex(Index: Integer);
    procedure SetActionTypeIndex(Index: Integer);

    procedure SetEquipmentIndex(Index: Integer);

    procedure AddActionType(const ATitle: string; AKind: TActionKind);
    procedure AddEquipment(const AModel, AManufacturer, ALocation: string);

    procedure ApplyTo(Item: TItem);

    function GetSelectedItemType: TItemType;
    function GetSelectedActionType: TActionType;

    function ShowValues: Boolean;
    function CanSave: Boolean;
    function CanAddActionType: Boolean;
    function CanAddEquipment: Boolean;
    function ShowLevelSelector: Boolean;

    property AllowedLevels: TItemLevels read FAllowedLevels;
    property Level: TItemLevel read FLevel;
    property ItemTypes: TArray<TItemType> read FItemTypes;
    property SelectedItemTypeIndex: Integer read FSelectedItemTypeIndex;
    property ActionTypes: TActionTypes read FActionTypes;
    property SelectedActionTypeIndex: Integer read FSelectedActionTypeIndex;
    property Equipments: TEquipments read FEquipments;
    property SelectedEquipmentIndex: Integer read FSelectedEquipmentIndex;
    property Title: string read FTitle write FTitle;
    property Description: string read FDescription write FDescription;
    property Properties: string read FProperties write FProperties;
  end;

implementation

constructor TActionDialogVM.Create(
  AActionTypeModel: TActionTypeModel;
  AEquipmentModel: TEquipmentModel;
  AItemModel: TItemModel;
  AUserId: Integer);
begin
  inherited Create(AItemModel, AUserId);
  FActionTypeModel := AActionTypeModel;
  FEquipmentModel := AEquipmentModel;
  FActionTypes := TActionTypes.Create;
  FEquipments := TEquipments.Create;
  FSelectedItemTypeIndex := -1;
  FSelectedActionTypeIndex := -1;
  FSelectedEquipmentIndex := -1;
end;

destructor TActionDialogVM.Destroy;
begin
  FreeAndNil(FActionTypes);
  FreeAndNil(FEquipments);
  inherited;
end;

procedure TActionDialogVM.FilterItemTypes;
var
  ItemType: TItemType;
  Count: Integer;
begin
  SetLength(FItemTypes, 0);
  Count := 0;
  for ItemType := Low(TItemType) to High(TItemType) do
    if ItemType in [TItemType.Synthesis, TItemType.Treatment,
                    TItemType.Measurement, TItemType.Testing,
                    TItemType.Computing, TItemType.Characterization] then
    begin
      SetLength(FItemTypes, Count + 1);
      FItemTypes[Count] := ItemType;
      Inc(Count);
    end;

  if Length(FItemTypes) > 0 then
    FSelectedItemTypeIndex := 0
  else
    FSelectedItemTypeIndex := -1;

  FilterActionTypes;
end;

procedure TActionDialogVM.FilterActionTypes;
var
  AType: TActionType;
  SelItemType: TItemType;
begin
  FreeAndNil(FActionTypes);
  FActionTypes := TActionTypes.Create;
  FSelectedActionTypeIndex := -1;

  if (FSelectedItemTypeIndex < 0) or (FSelectedItemTypeIndex > High(FItemTypes)) then
  begin
    FilterEquipments;
    Exit;
  end;

  SelItemType := FItemTypes[FSelectedItemTypeIndex];

  FAllActionTypes := FActionTypeModel.GetTypes;
  for AType in FAllActionTypes do
    if AType.ItemType = SelItemType then
      FActionTypes.Add(AType);

  FilterEquipments;
end;

procedure TActionDialogVM.FilterEquipments;
var
  SelActionType: TActionType;
  AllEquip: TEquipments;
  I: Integer;
begin
  FreeAndNil(FEquipments);
  FEquipments := TEquipments.Create;
  FSelectedEquipmentIndex := -1;

  if (FSelectedActionTypeIndex < 0) or
     (FSelectedActionTypeIndex >= FActionTypes.Count) then
    Exit;

  SelActionType := FActionTypes[FSelectedActionTypeIndex];
  if not Assigned(SelActionType.EquipmentType) then
    Exit;

  AllEquip := FEquipmentModel.GetEquipmentsByType(SelActionType.EquipmentType.Id);
  for I := 0 to AllEquip.Count - 1 do
    FEquipments.Add(AllEquip[I]);
end;


procedure TActionDialogVM.LoadForNew(AllowedLevels: TItemLevels);
begin
  BeginNew;
  FAllowedLevels := AllowedLevels;
  FTitle := '';
  FDescription := '';
  FProperties := '';

  if TItemLevel.Proc in AllowedLevels then
    FLevel := TItemLevel.Proc
  else if TItemLevel.Action in AllowedLevels then
    FLevel := TItemLevel.Action;

  FilterItemTypes;
  DoChanged;
end;

procedure TActionDialogVM.Prefill(AItem: TItem);
var
  I: Integer;
begin
  if FIsEditMode or (AItem = nil) then
    Exit;
  FTitle := AItem.Title;
  for I := 0 to High(FItemTypes) do
    if FItemTypes[I] = AItem.Type_ then
    begin
      FSelectedItemTypeIndex := I;
      FilterActionTypes;
      Break;
    end;
  if Assigned(AItem.ActionType) then
    for I := 0 to FActionTypes.Count - 1 do
      if FActionTypes[I].Id = AItem.ActionType.Id then
      begin
        SetActionTypeIndex(I);
        Break;
      end;
  if Assigned(AItem.Equipment) then
    for I := 0 to FEquipments.Count - 1 do
      if FEquipments[I].Id = AItem.Equipment.Id then
      begin
        FSelectedEquipmentIndex := I;
        Break;
      end;
  DoChanged;
end;

procedure TActionDialogVM.LoadForEdit(Item: TItem; AllowedLevels: TItemLevels);
var
  I: Integer;
begin
  BeginEdit(Item);
  FAllowedLevels := AllowedLevels;
  FLevel := Item.Level;
  FTitle := Item.Title;
  FDescription := Item.Description;
  FProperties := Item.Properties;

  FilterItemTypes;

  FSelectedItemTypeIndex := -1;
  for I := 0 to High(FItemTypes) do
    if FItemTypes[I] = Item.Type_ then
    begin
      FSelectedItemTypeIndex := I;
      Break;
    end;

  FilterActionTypes;

  FSelectedActionTypeIndex := -1;
  if Assigned(Item.ActionType) then
    for I := 0 to FActionTypes.Count - 1 do
      if FActionTypes[I].Id = Item.ActionType.Id then
      begin
        FSelectedActionTypeIndex := I;
        Break;
      end;

  FilterEquipments;

  FSelectedEquipmentIndex := -1;
  if Assigned(Item.Equipment) then
    for I := 0 to FEquipments.Count - 1 do
      if FEquipments[I].Id = Item.Equipment.Id then
      begin
        FSelectedEquipmentIndex := I;
        Break;
      end;

  DoChanged;
end;


procedure TActionDialogVM.SetLevel(Value: TItemLevel);
begin
  FLevel := Value;
  FilterItemTypes;
  DoChanged;
end;

procedure TActionDialogVM.SetItemTypeIndex(Index: Integer);
begin
  FSelectedItemTypeIndex := Index;
  FilterActionTypes;
  DoChanged;
end;

procedure TActionDialogVM.SetActionTypeIndex(Index: Integer);
var
  SelAT: TActionType;
  I: Integer;
begin
  FSelectedActionTypeIndex := Index;
  FilterEquipments;

  FSelectedEquipmentIndex := -1;
  if (FSelectedActionTypeIndex >= 0) and (FSelectedActionTypeIndex < FActionTypes.Count) then
  begin
    SelAT := FActionTypes[FSelectedActionTypeIndex];
    if Assigned(SelAT.Equipment) then
      for I := 0 to FEquipments.Count - 1 do
        if FEquipments[I].Id = SelAT.Equipment.Id then
        begin
          FSelectedEquipmentIndex := I;
          Break;
        end;

    if (FSelectedEquipmentIndex < 0) and (FEquipments.Count > 0) then
      FSelectedEquipmentIndex := 0;

    if FTitle = '' then
      FTitle := SelAT.Title;
  end;

  DoChanged;
end;

procedure TActionDialogVM.SetEquipmentIndex(Index: Integer);
begin
  FSelectedEquipmentIndex := Index;
end;


procedure TActionDialogVM.AddActionType(const ATitle: string; AKind: TActionKind);
var
  SelItemType: TItemType;
  I: Integer;
begin
  if FSelectedItemTypeIndex < 0 then Exit;
  SelItemType := FItemTypes[FSelectedItemTypeIndex];

  FActionTypeModel.AddType(ATitle, AKind, SelItemType, nil);

  FilterActionTypes;

  for I := 0 to FActionTypes.Count - 1 do
    if FActionTypes[I].Title = ATitle then
    begin
      FSelectedActionTypeIndex := I;
      FilterEquipments;
      Break;
    end;

  DoChanged;
end;

procedure TActionDialogVM.AddEquipment(const AModel, AManufacturer, ALocation: string);
var
  SelActionType: TActionType;
  I: Integer;
begin
  if FSelectedActionTypeIndex < 0 then Exit;
  SelActionType := FActionTypes[FSelectedActionTypeIndex];
  if not Assigned(SelActionType.EquipmentType) then Exit;

  FEquipmentModel.AddEquipment(SelActionType.EquipmentType, AModel, AManufacturer, ALocation);

  var AllEquip := FEquipmentModel.GetEquipmentsByType(SelActionType.EquipmentType.Id);
  for I := 0 to AllEquip.Count - 1 do
    if AllEquip[I].Model = AModel then
    begin
      FEquipments.Add(AllEquip[I]);
      FSelectedEquipmentIndex := FEquipments.Count - 1;
      Break;
    end;

  DoChanged;
end;


procedure TActionDialogVM.ApplyTo(Item: TItem);
begin
  Item.Level := FLevel;

  if (FSelectedItemTypeIndex >= 0) and (FSelectedItemTypeIndex <= High(FItemTypes)) then
    Item.Type_ := FItemTypes[FSelectedItemTypeIndex];

  Item.Title := FTitle;
  Item.Description := FDescription;

  if (FSelectedActionTypeIndex >= 0) and (FSelectedActionTypeIndex < FActionTypes.Count) then
    Item.ActionType := FActionTypes[FSelectedActionTypeIndex]
  else
    Item.ActionType := nil;

  if (FSelectedEquipmentIndex >= 0) and (FSelectedEquipmentIndex < FEquipments.Count) then
    Item.Equipment := FEquipments[FSelectedEquipmentIndex]
  else
    Item.Equipment := nil;

  Item.Properties := FProperties;

  MoveNewValuesTo(Item);
end;


function TActionDialogVM.GetSelectedItemType: TItemType;
begin
  if (FSelectedItemTypeIndex >= 0) and (FSelectedItemTypeIndex <= High(FItemTypes)) then
    Result := FItemTypes[FSelectedItemTypeIndex]
  else
    Result := TItemType.Other;
end;

function TActionDialogVM.GetSelectedActionType: TActionType;
begin
  if (FSelectedActionTypeIndex >= 0) and (FSelectedActionTypeIndex < FActionTypes.Count) then
    Result := FActionTypes[FSelectedActionTypeIndex]
  else
    Result := nil;
end;


function TActionDialogVM.ShowValues: Boolean;
begin
  Result := True;
end;

function TActionDialogVM.CanSave: Boolean;
begin
  Result := Trim(FTitle) <> '';
end;

function TActionDialogVM.CanAddActionType: Boolean;
begin
  Result := FSelectedItemTypeIndex >= 0;
end;

function TActionDialogVM.CanAddEquipment: Boolean;
begin
  Result := (FSelectedActionTypeIndex >= 0) and
            (FSelectedActionTypeIndex < FActionTypes.Count) and
            Assigned(FActionTypes[FSelectedActionTypeIndex].EquipmentType);
end;

function TActionDialogVM.ShowLevelSelector: Boolean;
begin
  Result := True;
end;

end.
