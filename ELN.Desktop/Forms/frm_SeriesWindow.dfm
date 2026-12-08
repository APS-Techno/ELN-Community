object frmSeriesWindow: TfrmSeriesWindow
  Left = 0
  Top = 0
  Caption = 'Series'
  ClientHeight = 640
  ClientWidth = 1060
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
  inline View: TframeSeries
    Left = 0
    Top = 0
    Width = 1060
    Height = 640
    Align = alClient
    TabOrder = 0
  end
end
