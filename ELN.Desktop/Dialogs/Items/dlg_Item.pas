
unit dlg_Item;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, RzRadGrp,
  RzEdit, RzLabel, RzButton, Vcl.ExtCtrls, RzPanel, Vcl.ValEdit, Vcl.ComCtrls,
  unit_DlgConstants, unit_ItemTypes, unit_Item, unit_ItemValuesVM, Vcl.Mask, Vcl.Grids,
  frame_ItemValues;

type
  TdlgItem = class(TForm)
    RzPanel2: TRzPanel;
    btnSave: TRzBitBtn;
    btnCancel: TRzBitBtn;
    RzPanel1: TRzPanel;
    RzLabel1: TRzLabel;
    RzLabel2: TRzLabel;
    rgItemType: TRzRadioGroup;
    edTitle: TRzEdit;
    edComment: TRzEdit;
    pcDetails: TPageControl;
    tsValues: TTabSheet;
    frmValues: TframeItemValues;
    tsProperties: TTabSheet;
    pnlPropButtons: TRzPanel;
    btnAddProp: TRzButton;
    btnRemoveProp: TRzButton;
    vleProps: TValueListEditor;
    procedure btnAddPropClick(Sender: TObject);
    procedure btnRemovePropClick(Sender: TObject);
    procedure PropertiesChanged(Sender: TObject; ACol, ARow: Integer;
      const Value: string);
  private
    FValuesVM: TItemValuesVM;
    FNavigateFileId: Int64;
    procedure PopulateItemTypes;
    procedure ValuesChanged(Sender: TObject);
    procedure ValuesGoToFile(Sender: TObject; FileId: Int64);
    procedure UpdateTabCaptions;
  public
    destructor Destroy; override;
  end;

  function ShowItemDialog(const Mode: TDlgMode; var Item: TItem): boolean; overload;
  function ShowItemDialog(const Mode: TDlgMode; var Item: TItem;
    AValueId: Integer; out NavigateFileId: Int64): boolean; overload;

implementation

uses
  System.Rtti,
  System.JSON,
  unit_DataModel,
  unit_DialogHelper;

{$R *.dfm}

function ShowItemDialog(const Mode: TDlgMode; var Item: TItem): boolean;
var
  Ignored: Int64;
begin
  Result := ShowItemDialog(Mode, Item, 0, Ignored);
end;

function ShowItemDialog(const Mode: TDlgMode; var Item: TItem;
  AValueId: Integer; out NavigateFileId: Int64): boolean;
var
  ItemRef: TItem;
  Nav: Int64;
begin
  ItemRef := Item;
  Nav := 0;

  Result := ExecuteDialog(TdlgItem,
    procedure(Dialog: TForm)
    var
      D: TdlgItem;
      i: Integer;
      JSONObj: TJSONObject;
    begin
      D := TdlgItem(Dialog);
      D.PopulateItemTypes;
      D.FValuesVM := TItemValuesVM.Create(Model.Items, Model.User.Id);
      D.FValuesVM.OnChanged := D.ValuesChanged;
      D.frmValues.OnGoToFile := D.ValuesGoToFile;

      case Mode of
        dmNew: begin
                 D.Caption := 'Add new item';
                 D.rgItemType.ItemIndex := 0;
                 D.edTitle.Text := '';
                 D.edComment.Text := '';
                 D.FValuesVM.BeginNew;
               end;
        dmEdit: begin
                  D.Caption := 'Edit item';

                  for i := 0 to D.rgItemType.Items.Count - 1 do
                    if TItemType(Integer(D.rgItemType.Items.Objects[i])) = ItemRef.Type_ then
                    begin
                      D.rgItemType.ItemIndex := i;
                      Break;
                    end;

                  D.edTitle.Text := ItemRef.Title;
                  D.edComment.Text := ItemRef.Description;

                  if ItemRef.Properties <> '' then
                  begin
                    JSONObj := TJSONObject.ParseJSONValue(ItemRef.Properties) as TJSONObject;
                    if Assigned(JSONObj) then
                    try
                      for i := 0 to JSONObj.Count - 1 do
                        D.vleProps.InsertRow(
                          JSONObj.Pairs[i].JsonString.Value,
                          JSONObj.Pairs[i].JsonValue.Value, True);
                    finally
                      JSONObj.Free;
                    end;
                  end;
                  D.FValuesVM.BeginEdit(ItemRef);
                end;
      end;

      D.frmValues.Bind(D.FValuesVM);
      D.UpdateTabCaptions;
      if AValueId > 0 then
      begin
        D.pcDetails.ActivePage := D.tsValues;
        D.frmValues.SelectValue(AValueId);
      end;
    end,
    procedure(Dialog: TForm)
    var
      D: TdlgItem;
      JSONObj: TJSONObject;
      i: Integer;
      Key: string;
    begin
      D := TdlgItem(Dialog);
      if D.FNavigateFileId > 0 then
      begin
        Nav := D.FNavigateFileId;
        Exit;
      end;
      ItemRef.Level := TItemLevel.Item;
      ItemRef.Type_ := TItemType(Integer(D.rgItemType.Items.Objects[D.rgItemType.ItemIndex]));
      ItemRef.Title := D.edTitle.Text;
      ItemRef.Description := D.edComment.Text;
      ItemRef.ActionType := nil;

      JSONObj := TJSONObject.Create;
      try
        for i := 0 to D.vleProps.Strings.Count - 1 do
        begin
          Key := D.vleProps.Strings.Names[i];
          if Key <> '' then
            JSONObj.AddPair(Key, D.vleProps.Strings.ValueFromIndex[i]);
        end;
        if JSONObj.Count > 0 then
          ItemRef.Properties := JSONObj.ToString
        else
          ItemRef.Properties := '';
      finally
        JSONObj.Free;
      end;
      D.FValuesVM.MoveNewValuesTo(ItemRef);
    end
  );
  Result := Result and (Nav = 0);
  NavigateFileId := Nav;
end;

destructor TdlgItem.Destroy;
begin
  FValuesVM.Free;
  inherited;
end;

procedure TdlgItem.PopulateItemTypes;
var
  ItemType: TItemType;
begin
  rgItemType.Items.Clear;
  for ItemType := Low(TItemType) to High(TItemType) do
    if ItemType in [TItemType.Specimen, TItemType.Model, TItemType.Wiki, TItemType.Other] then
      rgItemType.Items.AddObject(TRttiEnumerationType.GetName(ItemType), TObject(Ord(ItemType)));
end;

procedure TdlgItem.ValuesChanged(Sender: TObject);
begin
  frmValues.Rebuild;
  UpdateTabCaptions;
end;

procedure TdlgItem.ValuesGoToFile(Sender: TObject; FileId: Int64);
begin
  FNavigateFileId := FileId;
  ModalResult := mrOk;
end;

procedure TdlgItem.UpdateTabCaptions;
var
  I, PropCount: Integer;
begin
  tsValues.Caption := Format('Values (%d)', [frmValues.Count]);
  PropCount := 0;
  for I := 0 to vleProps.Strings.Count - 1 do
    if vleProps.Strings.Names[I] <> '' then
      Inc(PropCount);
  tsProperties.Caption := Format('Properties (%d)', [PropCount]);
end;

procedure TdlgItem.PropertiesChanged(Sender: TObject; ACol, ARow: Integer;
  const Value: string);
begin
  UpdateTabCaptions;
end;

procedure TdlgItem.btnAddPropClick(Sender: TObject);
begin
  vleProps.InsertRow('', '', True);
  UpdateTabCaptions;
end;

procedure TdlgItem.btnRemovePropClick(Sender: TObject);
begin
  if (vleProps.Strings.Count > 0) and (vleProps.Row >= 1) then
    vleProps.DeleteRow(vleProps.Row);
  UpdateTabCaptions;
end;

end.
