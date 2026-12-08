unit frame_ItemValues;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, RzPanel, RzButton,
  unit_ItemTypes, unit_Item, unit_ItemValuesVM;

type
  TGoToFileEvent = procedure(Sender: TObject; FileId: Int64) of object;

  TframeItemValues = class(TFrame)
    pnlValueButtons: TRzPanel;
    btnAddValue: TRzButton;
    btnEditValue: TRzButton;
    btnDeleteValue: TRzButton;
    pnlValueSource: TRzPanel;
    lblValueSource: TLabel;
    btnGoToFile: TRzButton;
    lvValues: TListView;
    procedure btnAddValueClick(Sender: TObject);
    procedure btnEditValueClick(Sender: TObject);
    procedure btnDeleteValueClick(Sender: TObject);
    procedure btnGoToFileClick(Sender: TObject);
    procedure lvValuesSelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure lvValuesDblClick(Sender: TObject);
    procedure lvValuesKeyDown(Sender: TObject; var Key: Word;
      Shift: TShiftState);
  private
    FVM: TItemValuesVM;
    FSyncing: Boolean;
    FOnGoToFile: TGoToFileEvent;
    function SelectedValue: TValue;
    procedure UpdateValueSource;
  public
    procedure Bind(AVM: TItemValuesVM);
    procedure Rebuild;
    function SelectValue(AValueId: Integer): Boolean;
    function Count: Integer;
    property OnGoToFile: TGoToFileEvent read FOnGoToFile write FOnGoToFile;
  end;

implementation

uses
  System.UITypes, Vcl.Dialogs,
  unit_DlgConstants, unit_ValueSource, dlg_Value;

{$R *.dfm}

procedure TframeItemValues.Bind(AVM: TItemValuesVM);
begin
  FVM := AVM;
  Rebuild;
end;

function TframeItemValues.Count: Integer;
begin
  Result := lvValues.Items.Count;
end;

function TframeItemValues.SelectedValue: TValue;
begin
  if Assigned(lvValues.Selected) then
    Result := TValue(lvValues.Selected.Data)
  else
    Result := nil;
end;

procedure TframeItemValues.Rebuild;
var
  I, PrevIndex: Integer;
  Row: TListItem;
begin
  if Assigned(lvValues.Selected) then
    PrevIndex := lvValues.Selected.Index
  else
    PrevIndex := -1;
  FSyncing := True;
  lvValues.Items.BeginUpdate;
  try
    lvValues.Items.Clear;
    if Assigned(FVM) and Assigned(FVM.Item) then
      for I := 0 to High(FVM.ValueRows) do
      begin
        Row := lvValues.Items.Add;
        Row.Caption := FVM.ValueRows[I].Quantity;
        Row.SubItems.Add(FVM.ValueRows[I].Value);
        Row.SubItems.Add(FVM.ValueRows[I].Kind);
        Row.SubItems.Add(FVM.ValueRows[I].Note);
        Row.Data := FVM.Item.Values[I];
      end;
    if (PrevIndex >= 0) and (PrevIndex < lvValues.Items.Count) then
      lvValues.ItemIndex := PrevIndex;
  finally
    lvValues.Items.EndUpdate;
    FSyncing := False;
  end;
  UpdateValueSource;
end;

function TframeItemValues.SelectValue(AValueId: Integer): Boolean;
var
  Index: Integer;
begin
  Index := -1;
  if Assigned(FVM) then
    Index := FVM.IndexOfValue(AValueId);
  Result := (Index >= 0) and (Index < lvValues.Items.Count);
  if not Result then Exit;
  lvValues.ItemIndex := Index;
  lvValues.Items[Index].MakeVisible(False);
  UpdateValueSource;
end;

procedure TframeItemValues.UpdateValueSource;
var
  Val: TValue;
  Src: TValueSourceInfo;
  FileText: string;
begin
  Val := SelectedValue;
  btnEditValue.Enabled := Assigned(Val);
  btnDeleteValue.Enabled := Assigned(Val);
  btnGoToFile.Enabled := False;
  if not Assigned(Val) then
  begin
    lblValueSource.Caption := '';
    lblValueSource.Hint := '';
    Exit;
  end;
  Src := ReadSource(Val);
  lblValueSource.Hint := DescribeValueSource(Src, SourceFileName(Src.FileId));
  if Src.Kind = vskReader then
  begin
    FileText := SourceFileName(Src.FileId);
    if FileText = '' then
      FileText := Format('file %d', [Src.FileId]);
    lblValueSource.Caption := Format('Reader %s v%s, "%s", %s',
      [Src.ReaderId, Src.ReaderVersion, Src.KeyName, FileText]);
  end
  else
    lblValueSource.Caption := lblValueSource.Hint;
  btnGoToFile.Enabled := Src.FileId > 0;
end;

procedure TframeItemValues.btnGoToFileClick(Sender: TObject);
var
  Val: TValue;
  Src: TValueSourceInfo;
begin
  Val := SelectedValue;
  if not Assigned(Val) then Exit;
  Src := ReadSource(Val);
  if Src.FileId <= 0 then Exit;
  if MessageDlg('Unsaved changes in this dialog will be discarded. Go to the file?',
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  if Assigned(FOnGoToFile) then
    FOnGoToFile(Self, Src.FileId);
end;

procedure TframeItemValues.lvValuesSelectItem(Sender: TObject; Item: TListItem;
  Selected: Boolean);
begin
  if FSyncing then Exit;
  UpdateValueSource;
end;

procedure TframeItemValues.lvValuesDblClick(Sender: TObject);
begin
  if Assigned(lvValues.Selected) then
    btnEditValueClick(Sender);
end;

procedure TframeItemValues.lvValuesKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key = VK_DELETE) and Assigned(lvValues.Selected) then
  begin
    btnDeleteValueClick(Sender);
    Key := 0;
  end;
end;

procedure TframeItemValues.btnAddValueClick(Sender: TObject);
var
  NewValue: TValue;
begin
  if not Assigned(FVM) then Exit;
  NewValue := TValue.Create;
  try
    if ShowValueDialog(dmNew, NewValue) then
      FVM.AddValue(NewValue.ValueType, NewValue.RecType, NewValue.Value,
        NewValue.Tol, NewValue.Description);
  finally
    NewValue.Free;
  end;
end;

procedure TframeItemValues.btnEditValueClick(Sender: TObject);
var
  Val: TValue;
  Before: TValueFields;
begin
  Val := SelectedValue;
  if not Assigned(Val) or not Assigned(FVM) then Exit;

  Before := TValueFields.Read(Val);
  if ShowValueDialog(dmEdit, Val) then
    FVM.ValueEdited(Val, Before);
end;

procedure TframeItemValues.btnDeleteValueClick(Sender: TObject);
var
  Idx: Integer;
begin
  if not Assigned(lvValues.Selected) or not Assigned(FVM) then Exit;
  Idx := lvValues.Selected.Index;

  if MessageDlg('Delete this value?', mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    FVM.DeleteValue(Idx);
end;

end.
