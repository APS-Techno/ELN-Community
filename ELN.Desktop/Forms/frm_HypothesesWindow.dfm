object frmHypothesesWindow: TfrmHypothesesWindow
  Left = 0
  Top = 0
  Caption = 'Hypotheses'
  ClientHeight = 640
  ClientWidth = 980
  Color = clBtnFace
  Constraints.MinHeight = 480
  Constraints.MinWidth = 760
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCreate = FormCreate
  OnHide = FormHide
  TextHeight = 15
  inline View: TframeHypotheses
    Left = 0
    Top = 0
    Width = 980
    Height = 640
    Align = alClient
    TabOrder = 0
  end
end
