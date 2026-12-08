unit dlg_GoToItem;


interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants,
  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls,
  unit_ElnLinkHandler;

type
  TdlgGoToItem = class(TForm)
    lblPrompt: TLabel;
    cbInput: TComboBox;
    lblError: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormShow(Sender: TObject);
    procedure btnOKClick(Sender: TObject);
  private
    FTarget: TGoToTarget;
    procedure ApplyTarget;
    procedure ShowError(const Msg: string);
    procedure ClearError;
    function ReadHistory: string;
    procedure WriteHistory(const Value: string);
    procedure LoadHistory;
    procedure SaveHistoryEntry(const Entry: string);
  public
    class procedure Execute(ATarget: TGoToTarget = gtItem);
  end;

implementation

{$R *.dfm}

uses
  unit_ELNPluginCore,
  unit_NotebookSettings;

const
  HISTORY_MAX = 10;

class procedure TdlgGoToItem.Execute(ATarget: TGoToTarget);
var
  Dialog: TdlgGoToItem;
begin
  Dialog := TdlgGoToItem.Create(Application);
  try
    Dialog.FTarget := ATarget;
    Dialog.ApplyTarget;
    Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

procedure TdlgGoToItem.ApplyTarget;
begin
  if FTarget = gtValue then
  begin
    Caption := 'Go to value...';
    lblPrompt.Caption := 'Enter a value ID or eln:// URL:';
  end;
end;

procedure TdlgGoToItem.FormShow(Sender: TObject);
begin
  ClearError;
  LoadHistory;
  cbInput.SetFocus;
  cbInput.SelectAll;
end;

procedure TdlgGoToItem.btnOKClick(Sender: TObject);
var
  RawInput, Url: string;
begin
  ClearError;

  RawInput := Trim(cbInput.Text);
  if RawInput = '' then
  begin
    if FTarget = gtValue then
      ShowError('Enter a value ID or eln:// URL.')
    else
      ShowError('Enter an item ID or eln:// URL.');
    Exit;
  end;

  Url := BuildGoToUrl(FTarget, RawInput);

  if (ElnLinkHandler = nil) or (not ElnLinkHandler.HandleLink(Url)) then
  begin
    if FTarget = gtValue then
      ShowError('Value not found.')
    else
      ShowError('Item not found.');
    cbInput.SetFocus;
    cbInput.SelectAll;
    Exit;
  end;

  SaveHistoryEntry(RawInput);
  ModalResult := mrOk;
end;

procedure TdlgGoToItem.ShowError(const Msg: string);
begin
  lblError.Caption := Msg;
end;

procedure TdlgGoToItem.ClearError;
begin
  lblError.Caption := ' ';
end;

function TdlgGoToItem.ReadHistory: string;
var
  Settings: TNotebookSettings;
begin
  Settings := TNotebookSettings.Create;
  try
    if FTarget = gtValue then
      Result := Settings.GoToValueHistory
    else
      Result := Settings.GoToItemHistory;
  finally
    Settings.Free;
  end;
end;

procedure TdlgGoToItem.WriteHistory(const Value: string);
var
  Settings: TNotebookSettings;
begin
  Settings := TNotebookSettings.Create;
  try
    if FTarget = gtValue then
      Settings.GoToValueHistory := Value
    else
      Settings.GoToItemHistory := Value;
  finally
    Settings.Free;
  end;
end;

procedure TdlgGoToItem.LoadHistory;
var
  HistText: string;
  List: TStringList;
begin
  cbInput.Items.Clear;
  cbInput.Text := '';

  HistText := ReadHistory;
  if HistText = '' then Exit;

  List := TStringList.Create;
  try
    List.Text := HistText;
    cbInput.Items.AddStrings(List);
  finally
    List.Free;
  end;
end;

procedure TdlgGoToItem.SaveHistoryEntry(const Entry: string);
var
  List: TStringList;
  ExistingIdx: Integer;
begin
  if Entry = '' then Exit;

  List := TStringList.Create;
  try
    List.Text := ReadHistory;

    ExistingIdx := -1;
    for var I := 0 to List.Count - 1 do
      if SameText(List[I], Entry) then
      begin
        ExistingIdx := I;
        Break;
      end;
    if ExistingIdx >= 0 then
      List.Delete(ExistingIdx);

    List.Insert(0, Entry);

    while List.Count > HISTORY_MAX do
      List.Delete(List.Count - 1);

    WriteHistory(List.Text);
  finally
    List.Free;
  end;
end;

end.
