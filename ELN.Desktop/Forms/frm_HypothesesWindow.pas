unit frm_HypothesesWindow;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  frame_Hypotheses;

type
  TfrmHypothesesWindow = class(TForm)
    View: TframeHypotheses;
    procedure FormCreate(Sender: TObject);
    procedure FormHide(Sender: TObject);
  protected
    procedure CreateParams(var Params: TCreateParams); override;
  public
    procedure Open(AProjectId, AHypothesisId: Integer);
    /// <summary>Before logout frees Model: hides the window and frees the
    /// view's VM.</summary>
    procedure ResetSession;
  end;

implementation

{$R *.dfm}

uses
  unit_DialogHelper;

const
  GEOMETRY_SECTION = 'HypothesesWindow';

procedure TfrmHypothesesWindow.FormCreate(Sender: TObject);
begin
  RestoreFormGeometry(Self, GEOMETRY_SECTION);
end;

procedure TfrmHypothesesWindow.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.ExStyle := Params.ExStyle or WS_EX_APPWINDOW;
  Params.WndParent := GetDesktopWindow;
end;

procedure TfrmHypothesesWindow.FormHide(Sender: TObject);
begin
  SaveFormGeometry(Self, GEOMETRY_SECTION);
end;

procedure TfrmHypothesesWindow.Open(AProjectId, AHypothesisId: Integer);
begin
  View.OpenProject(AProjectId, AHypothesisId);
  Caption := View.lblProject.Caption;
  if WindowState = wsMinimized then
    WindowState := wsNormal;
  Show;
  BringToFront;
end;

procedure TfrmHypothesesWindow.ResetSession;
begin
  Hide;
  View.ResetSession;
  Caption := View.lblProject.Caption;
end;

end.
