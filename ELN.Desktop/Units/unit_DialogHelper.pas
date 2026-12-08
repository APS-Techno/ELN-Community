unit unit_DialogHelper;

interface

uses
  System.SysUtils,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.Dialogs;


type
  TDialogProc = reference to procedure(Dialog: TForm);

function ExecuteDialog(
  DialogClass: TFormClass;
  SetupProc: TDialogProc;
  ExtractProc: TDialogProc = nil): Boolean;
procedure RestoreFormGeometry(AForm: TForm; const ASection: string);
procedure SaveFormGeometry(AForm: TForm; const ASection: string);

implementation

uses
  System.Types,
  unit_NotebookSettings;

function ExecuteDialog(
  DialogClass: TFormClass;
  SetupProc: TDialogProc;
  ExtractProc: TDialogProc): Boolean;
var
  Dialog: TForm;
begin
  Result := False;
  Dialog := DialogClass.Create(Application.MainForm);
  try
    if Assigned(SetupProc) then
      SetupProc(Dialog);

    if Dialog.ShowModal = mrOk then
    begin
      if Assigned(ExtractProc) then
        ExtractProc(Dialog);
      Result := True;
    end;
  finally
    Dialog.Free;
  end;
end;

procedure RestoreFormGeometry(AForm: TForm; const ASection: string);
var
  Settings: TNotebookSettings;
  L, T, W, H: Integer;
begin
  Settings := TNotebookSettings.Create;
  try
    W := Settings.LoadUIValue(ASection, 'Width', 0);
    H := Settings.LoadUIValue(ASection, 'Height', 0);
    L := Settings.LoadUIValue(ASection, 'Left', 0);
    T := Settings.LoadUIValue(ASection, 'Top', 0);
  finally
    Settings.Free;
  end;
  if (W <= 0) or (H <= 0) or (W < AForm.Constraints.MinWidth) or
    (H < AForm.Constraints.MinHeight) then
    Exit;
  if Screen.MonitorFromPoint(Point(L + W div 2, T + 10), mdNull) = nil then
    Exit;
  AForm.Position := poDesigned;
  AForm.SetBounds(L, T, W, H);
end;

procedure SaveFormGeometry(AForm: TForm; const ASection: string);
var
  Settings: TNotebookSettings;
begin
  if AForm.WindowState <> wsNormal then
    Exit;
  Settings := TNotebookSettings.Create;
  try
    Settings.SaveUIValue(ASection, 'Left', AForm.Left);
    Settings.SaveUIValue(ASection, 'Top', AForm.Top);
    Settings.SaveUIValue(ASection, 'Width', AForm.Width);
    Settings.SaveUIValue(ASection, 'Height', AForm.Height);
  finally
    Settings.Free;
  end;
end;

end.
