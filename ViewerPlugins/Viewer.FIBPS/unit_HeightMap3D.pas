unit unit_HeightMap3D;

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.OpenGL,
  System.SysUtils, System.Classes, System.Types, System.Math,
  Vcl.Graphics, Vcl.Controls,
  unit_HeightMap3DMesh, unit_ELNThemeHelper;

type
  THeightMap3DControl = class(TCustomControl)
  private
    FDC: HDC;
    FRC: HGLRC;
    FFontBase: GLuint;
    FGLFailed: Boolean;
    FMesh: THeightMap3DMesh;
    FPhysW: Single;
    FPhysH: Single;
    FPixW: Integer;
    FPixH: Integer;
    FZMinLabel: string;
    FZMaxLabel: string;

    FYaw: Single;
    FPitch: Single;
    FDistance: Single;
    FPanX: Single;
    FPanY: Single;
    FZScale: Single;
    FWireframe: Boolean;

    FDragMode: Integer; // 0 = none, 1 = orbit, 2 = pan
    FDragLast: TPoint;

    procedure SetYaw(Value: Single);
    procedure SetPitch(Value: Single);
    procedure SetDistance(Value: Single);
    procedure SetZScale(Value: Single);
    procedure SetWireframe(Value: Boolean);
    procedure InitGL;
    procedure ReleaseGL;
    procedure BuildFontLists;
    procedure RenderScene;
    procedure DrawText3D(X, Y, Z: Single; const Text: string);
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure DblClick; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetSurface(const Heights: TArray<Single>;
      PixW, PixH: Integer; PhysW, PhysH, MinH, MaxH: Single;
      const Palette: array of TColor; const ZMinLabel, ZMaxLabel: string);
    procedure ClearSurface;
    procedure ResetView;
    function CaptureBitmap: TBitmap;

    property Yaw: Single read FYaw write SetYaw;
    property Pitch: Single read FPitch write SetPitch;
    property Distance: Single read FDistance write SetDistance;
    property PanX: Single read FPanX write FPanX;
    property PanY: Single read FPanY write FPanY;
    property ZScale: Single read FZScale write SetZScale;
    property Wireframe: Boolean read FWireframe write SetWireframe;
  end;

implementation

const
  DEFAULT_YAW = -35.0;
  DEFAULT_PITCH = 30.0;
  DEFAULT_DISTANCE = 2.1;
  MIN_PITCH = -85.0;
  MAX_PITCH = 85.0;
  MIN_DISTANCE = 0.6;
  MAX_DISTANCE = 8.0;
  MIN_ZSCALE = 0.1;
  MAX_ZSCALE = 5.0;

constructor THeightMap3DControl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  // OpenGL owns swap buffers; VCL double-buffering causes blank or flickering frames.
  DoubleBuffered := False;
  TabStop := True;
  FYaw := DEFAULT_YAW;
  FPitch := DEFAULT_PITCH;
  FDistance := DEFAULT_DISTANCE;
  FPanX := 0.0;
  FPanY := 0.0;
  FZScale := 1.0;
  FWireframe := False;
end;

destructor THeightMap3DControl.Destroy;
begin
  ReleaseGL;
  inherited Destroy;
end;

procedure THeightMap3DControl.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  // OpenGL requires a private device context across paints.
  Params.WindowClass.style := Params.WindowClass.style or CS_OWNDC;
end;

procedure THeightMap3DControl.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

procedure THeightMap3DControl.CreateWnd;
begin
  inherited CreateWnd;
  InitGL;
end;

procedure THeightMap3DControl.DestroyWnd;
begin
  ReleaseGL;
  inherited DestroyWnd;
end;

procedure THeightMap3DControl.BuildFontLists;
var
  FontHandle, OldFont: HFONT;
  FontH: Integer;
begin
  if (FDC = 0) or (FRC = 0) then
    Exit;
  if FFontBase <> 0 then
  begin
    glDeleteLists(FFontBase, 256);
    FFontBase := 0;
  end;
  FontH := -MulDiv(9, CurrentPPI, 72);
  FontHandle := CreateFontW(FontH, 0, 0, 0, FW_NORMAL, 0, 0, 0,
    DEFAULT_CHARSET, OUT_TT_PRECIS, CLIP_DEFAULT_PRECIS,
    ANTIALIASED_QUALITY, Winapi.Windows.FF_DONTCARE or Winapi.Windows.DEFAULT_PITCH, 'Segoe UI');
  if FontHandle = 0 then
    Exit;
  try
    OldFont := SelectObject(FDC, FontHandle);
    try
      FFontBase := glGenLists(256);
      if FFontBase <> 0 then
        wglUseFontBitmapsW(FDC, 0, 256, FFontBase);
    finally
      SelectObject(FDC, OldFont);
    end;
  finally
    DeleteObject(FontHandle);
  end;
end;

procedure THeightMap3DControl.InitGL;
var
  PFD: TPixelFormatDescriptor;
  PF: Integer;
begin
  ReleaseGL;
  FGLFailed := False;
  if not HandleAllocated then
    Exit;

  FDC := GetDC(Handle);
  if FDC = 0 then
  begin
    FGLFailed := True;
    Exit;
  end;

  FillChar(PFD, SizeOf(PFD), 0);
  PFD.nSize := SizeOf(PFD);
  PFD.nVersion := 1;
  PFD.dwFlags := PFD_DRAW_TO_WINDOW or PFD_SUPPORT_OPENGL or PFD_DOUBLEBUFFER;
  PFD.iPixelType := PFD_TYPE_RGBA;
  PFD.cColorBits := 24;
  PFD.cDepthBits := 24;
  PFD.iLayerType := PFD_MAIN_PLANE;

  PF := ChoosePixelFormat(FDC, @PFD);
  if (PF = 0) or not SetPixelFormat(FDC, PF, @PFD) then
  begin
    ReleaseDC(Handle, FDC);
    FDC := 0;
    FGLFailed := True;
    Exit;
  end;

  FRC := wglCreateContext(FDC);
  if FRC = 0 then
  begin
    ReleaseDC(Handle, FDC);
    FDC := 0;
    FGLFailed := True;
    Exit;
  end;

  if wglMakeCurrent(FDC, FRC) then
  begin
    try
      BuildFontLists;
    finally
      wglMakeCurrent(0, 0);
    end;
  end;
end;

procedure THeightMap3DControl.ReleaseGL;
begin
  if FRC <> 0 then
  begin
    if (FDC <> 0) and (FFontBase <> 0) and wglMakeCurrent(FDC, FRC) then
    begin
      glDeleteLists(FFontBase, 256);
      FFontBase := 0;
    end;
    wglMakeCurrent(0, 0);
    wglDeleteContext(FRC);
    FRC := 0;
  end;
  FFontBase := 0;
  if FDC <> 0 then
  begin
    if HandleAllocated then
      ReleaseDC(Handle, FDC);
    FDC := 0;
  end;
end;

procedure THeightMap3DControl.SetYaw(Value: Single);
begin
  FYaw := Value;
  Invalidate;
end;

procedure THeightMap3DControl.SetPitch(Value: Single);
begin
  FPitch := EnsureRange(Value, MIN_PITCH, MAX_PITCH);
  Invalidate;
end;

procedure THeightMap3DControl.SetDistance(Value: Single);
begin
  FDistance := EnsureRange(Value, MIN_DISTANCE, MAX_DISTANCE);
  Invalidate;
end;

procedure THeightMap3DControl.SetZScale(Value: Single);
begin
  FZScale := EnsureRange(Value, MIN_ZSCALE, MAX_ZSCALE);
  Invalidate;
end;

procedure THeightMap3DControl.SetWireframe(Value: Boolean);
begin
  FWireframe := Value;
  Invalidate;
end;

procedure THeightMap3DControl.SetSurface(const Heights: TArray<Single>;
  PixW, PixH: Integer; PhysW, PhysH, MinH, MaxH: Single;
  const Palette: array of TColor; const ZMinLabel, ZMaxLabel: string);
begin
  FPixW := PixW;
  FPixH := PixH;
  FPhysW := PhysW;
  FPhysH := PhysH;
  FZMinLabel := ZMinLabel;
  FZMaxLabel := ZMaxLabel;
  FMesh := BuildHeightMap3DMesh(Heights, PixW, PixH, PhysW, PhysH, MinH, MaxH, Palette);
  Invalidate;
end;

procedure THeightMap3DControl.ClearSurface;
begin
  FPixW := 0;
  FPixH := 0;
  FPhysW := 0;
  FPhysH := 0;
  FZMinLabel := '';
  FZMaxLabel := '';
  FMesh.Clear;
  Invalidate;
end;

procedure THeightMap3DControl.ResetView;
begin
  FYaw := DEFAULT_YAW;
  FPitch := DEFAULT_PITCH;
  FDistance := DEFAULT_DISTANCE;
  FPanX := 0.0;
  FPanY := 0.0;
  Invalidate;
end;

procedure THeightMap3DControl.DrawText3D(X, Y, Z: Single; const Text: string);
var
  SafeText: UnicodeString;
  I: Integer;
begin
  if (FFontBase = 0) or (Text = '') then
    Exit;
  SetLength(SafeText, Length(Text));
  for I := 1 to Length(Text) do
    if Ord(Text[I]) <= 255 then
      SafeText[I] := Text[I]
    else
      SafeText[I] := '?';
  glRasterPos3f(X, Y, Z);
  glListBase(FFontBase);
  glCallLists(Length(SafeText), GL_UNSIGNED_SHORT, PWideChar(SafeText));
end;

procedure THeightMap3DControl.RenderScene;
const
  LightPos: array[0..3] of GLfloat = (0.4, 0.6, 1.0, 0.0);
  LightAmb: array[0..3] of GLfloat = (0.38, 0.38, 0.38, 1.0);
  LightDiff: array[0..3] of GLfloat = (0.68, 0.68, 0.68, 1.0);
  LightSpec: array[0..3] of GLfloat = (0.15, 0.15, 0.15, 1.0);
  MatSpec: array[0..3] of GLfloat = (0.20, 0.20, 0.20, 1.0);
var
  W, H: Integer;
  Aspect, NearZ, FarZ, TopY, RightX: Double;
  BgColor, TxtColor: TColor;
  BgR, BgG, BgB, LineR, LineG, LineB, TxtR, TxtG, TxtB: Single;
  HX, HY, HZ: Single;
  XLabel, YLabel: string;
begin
  W := ClientWidth;
  H := ClientHeight;
  if (W <= 0) or (H <= 0) then
    Exit;

  if IsDarkTheme then
    BgColor := $222222
  else
    BgColor := $F4F4F4;
  TxtColor := ThemeTextColor;

  BgR := GetRValue(BgColor) / 255.0;
  BgG := GetGValue(BgColor) / 255.0;
  BgB := GetBValue(BgColor) / 255.0;
  TxtR := GetRValue(TxtColor) / 255.0;
  TxtG := GetGValue(TxtColor) / 255.0;
  TxtB := GetBValue(TxtColor) / 255.0;
  LineR := BgR + 0.35 * (TxtR - BgR);
  LineG := BgG + 0.35 * (TxtG - BgG);
  LineB := BgB + 0.35 * (TxtB - BgB);

  glViewport(0, 0, W, H);
  glClearColor(BgR, BgG, BgB, 1.0);
  glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT);

  glMatrixMode(GL_PROJECTION);
  glLoadIdentity;
  Aspect := W / H;
  NearZ := 0.05;
  FarZ := 50.0;
  TopY := NearZ * Tan(DegToRad(20.0));
  RightX := TopY * Aspect;
  glFrustum(-RightX, RightX, -TopY, TopY, NearZ, FarZ);

  glMatrixMode(GL_MODELVIEW);
  glLoadIdentity;

  glEnable(GL_DEPTH_TEST);
  glShadeModel(GL_SMOOTH);
  // Keep vertex normals unit-length when glScalef scales Z.
  glEnable(GL_NORMALIZE);
  glEnable(GL_COLOR_MATERIAL);
  glColorMaterial(GL_FRONT_AND_BACK, GL_AMBIENT_AND_DIFFUSE);
  glLightModeli(GL_LIGHT_MODEL_TWO_SIDE, GL_TRUE);
  glLightfv(GL_LIGHT0, GL_POSITION, @LightPos[0]);
  glLightfv(GL_LIGHT0, GL_AMBIENT, @LightAmb[0]);
  glLightfv(GL_LIGHT0, GL_DIFFUSE, @LightDiff[0]);
  glLightfv(GL_LIGHT0, GL_SPECULAR, @LightSpec[0]);
  glEnable(GL_LIGHT0);
  glMaterialfv(GL_FRONT_AND_BACK, GL_SPECULAR, @MatSpec[0]);
  glMaterialf(GL_FRONT_AND_BACK, GL_SHININESS, 24.0);

  glTranslatef(FPanX, FPanY, -FDistance);
  glRotatef(-(90.0 - FPitch), 1.0, 0.0, 0.0);
  glRotatef(FYaw, 0.0, 0.0, 1.0);

  if Length(FMesh.Indices) > 0 then
  begin
    glPushMatrix;
    glScalef(1.0, 1.0, FZScale);

    if FWireframe then
    begin
      glDisable(GL_LIGHTING);
      glPolygonMode(GL_FRONT_AND_BACK, GL_LINE);
    end
    else
    begin
      glEnable(GL_LIGHTING);
      glPolygonMode(GL_FRONT_AND_BACK, GL_FILL);
    end;

    glEnableClientState(GL_VERTEX_ARRAY);
    glEnableClientState(GL_NORMAL_ARRAY);
    glEnableClientState(GL_COLOR_ARRAY);
    glVertexPointer(3, GL_FLOAT, 0, @FMesh.Vertices[0]);
    glNormalPointer(GL_FLOAT, 0, @FMesh.Normals[0]);
    glColorPointer(3, GL_UNSIGNED_BYTE, 0, @FMesh.Colors[0]);
    glDrawElements(GL_TRIANGLES, Length(FMesh.Indices), GL_UNSIGNED_INT, @FMesh.Indices[0]);
    glDisableClientState(GL_COLOR_ARRAY);
    glDisableClientState(GL_NORMAL_ARRAY);
    glDisableClientState(GL_VERTEX_ARRAY);

    glPolygonMode(GL_FRONT_AND_BACK, GL_FILL);
    glPopMatrix;
  end;

  if (FMesh.HalfX > 0) and (FMesh.HalfY > 0) then
  begin
    HX := FMesh.HalfX;
    HY := FMesh.HalfY;
    HZ := FMesh.HalfZ * FZScale;

    glDisable(GL_LIGHTING);
    glColor3f(LineR, LineG, LineB);
    glBegin(GL_LINES);
      glVertex3f(-HX, -HY, -HZ); glVertex3f( HX, -HY, -HZ);
      glVertex3f( HX, -HY, -HZ); glVertex3f( HX,  HY, -HZ);
      glVertex3f( HX,  HY, -HZ); glVertex3f(-HX,  HY, -HZ);
      glVertex3f(-HX,  HY, -HZ); glVertex3f(-HX, -HY, -HZ);

      glVertex3f(-HX, -HY,  HZ); glVertex3f( HX, -HY,  HZ);
      glVertex3f( HX, -HY,  HZ); glVertex3f( HX,  HY,  HZ);
      glVertex3f( HX,  HY,  HZ); glVertex3f(-HX,  HY,  HZ);
      glVertex3f(-HX,  HY,  HZ); glVertex3f(-HX, -HY,  HZ);

      glVertex3f(-HX, -HY, -HZ); glVertex3f(-HX, -HY,  HZ);
      glVertex3f( HX, -HY, -HZ); glVertex3f( HX, -HY,  HZ);
      glVertex3f( HX,  HY, -HZ); glVertex3f( HX,  HY,  HZ);
      glVertex3f(-HX,  HY, -HZ); glVertex3f(-HX,  HY,  HZ);
    glEnd;

    glDisable(GL_DEPTH_TEST);
    glColor3f(TxtR, TxtG, TxtB);
    if FPhysW > 0 then
      XLabel := 'X: ' + FormatAxisSpanUm(FPhysW)
    else
      XLabel := Format('X: %d px', [FPixW]);
    if FPhysH > 0 then
      YLabel := 'Y: ' + FormatAxisSpanUm(FPhysH)
    else
      YLabel := Format('Y: %d px', [FPixH]);

    DrawText3D(0.0, -HY - 0.06, -HZ, XLabel);
    DrawText3D(HX + 0.04, 0.0, -HZ, YLabel);
    if FZMinLabel <> '' then
      DrawText3D(-HX - 0.04, -HY - 0.04, -HZ, FZMinLabel);
    if FZMaxLabel <> '' then
      DrawText3D(-HX - 0.04, -HY - 0.04, HZ, FZMaxLabel);
    glEnable(GL_DEPTH_TEST);
  end;
end;

procedure THeightMap3DControl.Paint;
var
  Msg: string;
  R: TRect;
begin
  if FGLFailed or (FRC = 0) or (FDC = 0) then
  begin
    Canvas.Brush.Color := ThemePanelColor;
    Canvas.FillRect(ClientRect);
    Canvas.Font.Color := ThemeTextColor;
    Msg := '3D OpenGL preview is unavailable on this display.';
    R := ClientRect;
    DrawText(Canvas.Handle, PChar(Msg), Length(Msg), R,
      DT_CENTER or DT_VCENTER or DT_SINGLELINE);
    Exit;
  end;

  if wglMakeCurrent(FDC, FRC) then
  begin
    try
      RenderScene;
      SwapBuffers(FDC);
    finally
      wglMakeCurrent(0, 0);
    end;
  end;
end;

function THeightMap3DControl.CaptureBitmap: TBitmap;
var
  W, H, RowBytes, Y: Integer;
  Buf: TBytes;
begin
  Result := nil;
  if not HandleAllocated then
    HandleNeeded;
  W := ClientWidth;
  H := ClientHeight;
  if FGLFailed or (FRC = 0) or (FDC = 0) or (W <= 0) or (H <= 0) then
    Exit;

  if not wglMakeCurrent(FDC, FRC) then
    Exit;
  try
    RenderScene;
    RowBytes := W * 3;
    SetLength(Buf, RowBytes * H);
    glReadBuffer(GL_BACK);
    glPixelStorei(GL_PACK_ALIGNMENT, 1);
    glReadPixels(0, 0, W, H, GL_BGR_EXT, GL_UNSIGNED_BYTE, @Buf[0]);
    SwapBuffers(FDC);
  finally
    wglMakeCurrent(0, 0);
  end;

  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf24bit;
    Result.SetSize(W, H);
    for Y := 0 to H - 1 do
      Move(Buf[(H - 1 - Y) * RowBytes], Result.ScanLine[Y]^, RowBytes);
  except
    Result.Free;
    raise;
  end;
end;

procedure THeightMap3DControl.MouseDown(Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  inherited;
  if CanFocus then
    SetFocus;
  FDragLast := Point(X, Y);
  if (Button = mbLeft) and not (ssShift in Shift) then
    FDragMode := 1
  else if (Button = mbRight) or (Button = mbMiddle) or
          ((Button = mbLeft) and (ssShift in Shift)) then
    FDragMode := 2
  else
    FDragMode := 0;
end;

procedure THeightMap3DControl.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  DX, DY: Integer;
begin
  inherited;
  if FDragMode = 0 then
    Exit;
  DX := X - FDragLast.X;
  DY := Y - FDragLast.Y;
  FDragLast := Point(X, Y);

  if FDragMode = 1 then
  begin
    FYaw := FYaw + DX * 0.5;
    FPitch := EnsureRange(FPitch + DY * 0.5, MIN_PITCH, MAX_PITCH);
  end
  else if FDragMode = 2 then
  begin
    FPanX := FPanX + DX * 0.002 * FDistance;
    FPanY := FPanY - DY * 0.002 * FDistance;
  end;
  Invalidate;
end;

procedure THeightMap3DControl.MouseUp(Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
begin
  inherited;
  FDragMode := 0;
end;

function THeightMap3DControl.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
begin
  FDistance := EnsureRange(FDistance * Power(0.88, WheelDelta / 120.0),
    MIN_DISTANCE, MAX_DISTANCE);
  Invalidate;
  Result := True;
end;

procedure THeightMap3DControl.DblClick;
begin
  inherited;
  ResetView;
end;

end.
