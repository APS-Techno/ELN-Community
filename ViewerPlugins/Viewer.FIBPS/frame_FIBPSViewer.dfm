object frameFIBPSViewer: TframeFIBPSViewer
  Left = 0
  Top = 0
  Width = 1024
  Height = 768
  TabOrder = 0
  PixelsPerInch = 96
  object pnlToolbar: TPanel
    Left = 0
    Top = 0
    Width = 1024
    Height = 36
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object btnProfile: TRzBitBtn
      Left = 4
      Top = 4
      Width = 75
      Height = 28
      Caption = 'Profile'
      AllowAllUp = True
      GroupIndex = 1
      TabOrder = 0
      OnClick = btnProfileClick
    end
    object btnDistance: TRzBitBtn
      Left = 82
      Top = 4
      Width = 75
      Height = 28
      Caption = 'Distance'
      AllowAllUp = True
      GroupIndex = 1
      TabOrder = 1
      OnClick = btnDistanceClick
    end
    object btnRoughness: TRzBitBtn
      Left = 160
      Top = 4
      Width = 80
      Height = 28
      Caption = 'Roughness'
      AllowAllUp = True
      GroupIndex = 1
      TabOrder = 2
      OnClick = btnRoughnessClick
    end
    object btnFlatten: TRzBitBtn
      Left = 260
      Top = 4
      Width = 80
      Height = 28
      Caption = 'Flatten'
      AllowAllUp = True
      GroupIndex = 2
      TabOrder = 3
      OnClick = btnFlattenClick
    end
    object btnStepHeight: TRzBitBtn
      Left = 348
      Top = 4
      Width = 85
      Height = 28
      Caption = 'Step Height'
      AllowAllUp = True
      GroupIndex = 1
      TabOrder = 4
      OnClick = btnStepHeightClick
    end
    object btnWearTrack: TRzBitBtn
      Left = 436
      Top = 4
      Width = 85
      Height = 28
      Caption = 'Wear Track'
      AllowAllUp = True
      GroupIndex = 1
      TabOrder = 5
      OnClick = btnWearTrackClick
    end
    object btn3D: TRzBitBtn
      Left = 533
      Top = 4
      Width = 64
      Height = 28
      Caption = '3D'
      AllowAllUp = True
      GroupIndex = 3
      TabOrder = 6
      OnClick = btn3DClick
    end
    object btnRecover: TRzBitBtn
      Left = 600
      Top = 4
      Width = 76
      Height = 28
      Caption = 'Recover'
      AllowAllUp = True
      GroupIndex = 5
      TabOrder = 7
      OnClick = btnRecoverClick
    end
    object btnCopyData: TRzBitBtn
      Left = 692
      Top = 4
      Width = 100
      Height = 28
      Caption = 'Copy Data'
      Enabled = False
      TabOrder = 8
      OnClick = btnCopyDataClick
    end
    object btnCopyImage: TRzBitBtn
      Left = 795
      Top = 4
      Width = 100
      Height = 28
      Caption = 'Copy Image'
      TabOrder = 9
      OnClick = btnCopyImageClick
    end
    object btnSave: TRzBitBtn
      Left = 898
      Top = 4
      Width = 100
      Height = 28
      Caption = 'Save'
      TabOrder = 10
      OnClick = btnSaveClick
    end
  end
  object Status: TRzStatusBar
    Left = 0
    Top = 749
    Width = 1024
    Height = 19
    BorderInner = fsNone
    BorderOuter = fsNone
    BorderSides = [sdLeft, sdTop, sdRight, sdBottom]
    BorderWidth = 0
    Color = 15987699
    TabOrder = 1
  end
  object pnlInfo: TRzPanel
    Left = 0
    Top = 725
    Width = 1024
    Height = 24
    Align = alBottom
    Alignment = taLeftJustify
    BorderOuter = fsFlat
    Caption = ''
    TabOrder = 2
  end
  object ChartProfile: TChart
    Left = 0
    Top = 541
    Width = 1024
    Height = 180
    Cursor = crCross
    Foot.Visible = False
    Legend.Visible = False
    MarginBottom = 2
    MarginLeft = 6
    MarginRight = 2
    MarginTop = 2
    MarginUnits = muPixels
    PrintProportional = False
    SubFoot.Visible = False
    SubTitle.Visible = False
    Title.Visible = False
    BottomAxis.LabelsFormat.Font.Height = -11
    BottomAxis.MinorTicks.Visible = False
    BottomAxis.TickInnerLength = 4
    BottomAxis.TickLength = 0
    BottomAxis.Ticks.Width = 2
    BottomAxis.TicksInner.Width = 2
    BottomAxis.Title.Caption = 'Position (um)'
    BottomAxis.Title.Font.Height = -12
    LeftAxis.LabelsFormat.Font.Height = -11
    LeftAxis.MinorTicks.Visible = False
    LeftAxis.TickInnerLength = 4
    LeftAxis.TickLength = 0
    LeftAxis.Ticks.Width = 2
    LeftAxis.TicksInner.Width = 2
    LeftAxis.Title.Caption = 'Height (um)'
    LeftAxis.Title.Font.Height = -12
    View3D = False
    Align = alBottom
    BevelOuter = bvLowered
    Color = clWhite
    TabOrder = 3
    Visible = False
    DefaultCanvas = 'TGDIPlusCanvas'
    PrintMargins = (
      5
      5
      5
      5)
    ColorPaletteIndex = 13
    object serProfileH: TFastLineSeries
      Title = 'Horizontal'
      LinePen.Color = clNavy
      LinePen.Width = 2
      XValues.Name = 'X'
      XValues.Order = loNone
      YValues.Name = 'Y'
      YValues.Order = loNone
    end
    object serProfileV: TFastLineSeries
      Title = 'Vertical'
      LinePen.Color = clMaroon
      LinePen.Width = 2
      LinePen.Style = psDash
      XValues.Name = 'X'
      XValues.Order = loNone
      YValues.Name = 'Y'
      YValues.Order = loNone
    end
    object serWearUpper: TFastLineSeries
      Title = 'Mean + SD'
      LinePen.Color = 8421631
      XValues.Name = 'X'
      XValues.Order = loNone
      YValues.Name = 'Y'
      YValues.Order = loNone
    end
    object serWearLower: TFastLineSeries
      Title = 'Mean - SD'
      LinePen.Color = 8421631
      XValues.Name = 'X'
      XValues.Order = loNone
      YValues.Name = 'Y'
      YValues.Order = loNone
    end
    object serWearMean: TFastLineSeries
      Title = 'Mean'
      LinePen.Color = clRed
      LinePen.Width = 2
      XValues.Name = 'X'
      XValues.Order = loNone
      YValues.Name = 'Y'
      YValues.Order = loNone
    end
  end
  object SplitterProfile: TSplitter
    Left = 0
    Top = 538
    Width = 1024
    Height = 3
    Cursor = crVSplit
    Align = alBottom
    Visible = False
  end
  object pnlCenter: TPanel
    Left = 0
    Top = 36
    Width = 1024
    Height = 502
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 4
    object pbLegend: TPaintBox
      Left = 964
      Top = 0
      Width = 60
      Height = 502
      Align = alRight
      OnPaint = pbLegendPaint
    end
    object ScrollBox: TScrollBox
      Left = 0
      Top = 0
      Width = 964
      Height = 502
      Align = alClient
      TabOrder = 0
      OnMouseWheel = ScrollBoxMouseWheel
      OnResize = ScrollBoxResize
      object Image: TImage
        Left = 0
        Top = 0
        Width = 400
        Height = 400
        OnMouseDown = ImageMouseDown
        OnMouseMove = ImageMouseMove
        OnMouseUp = ImageMouseUp
        OnDblClick = ImageDblClick
      end
    end
    object pnl3DBar: TPanel
      Left = 0
      Top = 0
      Width = 964
      Height = 32
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 1
      object lblSmooth: TLabel
        Left = 8
        Top = 8
        Width = 45
        Height = 15
        Caption = 'Smooth:'
      end
      object lblSmoothVal: TLabel
        Left = 186
        Top = 8
        Width = 28
        Height = 15
        Caption = 'Off'
      end
      object tbSmooth: TTrackBar
        Left = 60
        Top = 4
        Width = 120
        Height = 24
        Max = 10
        Min = 0
        Frequency = 1
        Position = 0
        TickStyle = tsNone
        TabOrder = 0
        OnChange = tbSmoothChange
      end
      object pnl3DControls: TPanel
        Left = 224
        Top = 0
        Width = 440
        Height = 32
        BevelOuter = bvNone
        TabOrder = 1
        Visible = False
        object lblZScale: TLabel
          Left = 8
          Top = 8
          Width = 41
          Height = 15
          Caption = 'Z Scale:'
        end
        object lblZScaleVal: TLabel
          Left = 208
          Top = 8
          Width = 40
          Height = 15
          Caption = '1.0x'
        end
        object tbZScale: TTrackBar
          Left = 62
          Top = 4
          Width = 140
          Height = 24
          Max = 50
          Min = 1
          Frequency = 5
          Position = 10
          TickStyle = tsNone
          TabOrder = 0
          OnChange = tbZScaleChange
        end
        object btnWireframe: TRzBitBtn
          Left = 256
          Top = 2
          Width = 84
          Height = 26
          Caption = 'Wireframe'
          AllowAllUp = True
          GroupIndex = 4
          TabOrder = 1
          OnClick = btnWireframeClick
        end
        object btnReset3D: TRzBitBtn
          Left = 346
          Top = 2
          Width = 84
          Height = 26
          Caption = 'Reset View'
          TabOrder = 2
          OnClick = btnReset3DClick
        end
      end
    end
    object pnl3DHost: TPanel
      Left = 0
      Top = 32
      Width = 964
      Height = 470
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 2
      Visible = False
    end
  end
  object dlgSave: TSaveDialog
    DefaultExt = '.png'
    Filter = 'PNG Image|*.png|Text Data|*.txt|Wear Profile|*.txt'
    Left = 64
    Top = 80
  end
end
