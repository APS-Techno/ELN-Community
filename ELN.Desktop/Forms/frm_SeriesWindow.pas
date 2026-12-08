unit frm_SeriesWindow;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  frame_Series;

type
  TfrmSeriesWindow = class(TForm)
    View: TframeSeries;
    procedure FormCreate(Sender: TObject);
    procedure FormHide(Sender: TObject);
  protected
    procedure CreateParams(var Params: TCreateParams); override;
  public
    procedure Open(AProjectId, ASeriesId: Integer);
    /// <summary>Before logout frees Model: hides the window and frees the
    /// view's VM.</summary>
    procedure ResetSession;
  end;

implementation

{$R *.dfm}

uses
  unit_DialogHelper;

const
  GEOMETRY_SECTION = 'SeriesWindow';

procedure TfrmSeriesWindow.FormCreate(Sender: TObject);
begin
  RestoreFormGeometry(Self, GEOMETRY_SECTION);
end;

procedure TfrmSeriesWindow.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.ExStyle := Params.ExStyle or WS_EX_APPWINDOW;
  Params.WndParent := GetDesktopWindow;
end;

procedure TfrmSeriesWindow.FormHide(Sender: TObject);
begin
  SaveFormGeometry(Self, GEOMETRY_SECTION);
end;

procedure TfrmSeriesWindow.Open(AProjectId, ASeriesId: Integer);
begin
  View.OpenProject(AProjectId, ASeriesId);
  Caption := View.lblProject.Caption;
  if WindowState = wsMinimized then
    WindowState := wsNormal;
  Show;
  BringToFront;
end;

procedure TfrmSeriesWindow.ResetSession;
begin
  Hide;
  View.ResetSession;
  Caption := View.lblProject.Caption;
end;

end.
