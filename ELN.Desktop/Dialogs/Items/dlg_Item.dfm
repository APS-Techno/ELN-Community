object dlgItem: TdlgItem
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Item'
  ClientHeight = 470
  ClientWidth = 560
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  TextHeight = 15
  object RzPanel2: TRzPanel
    AlignWithMargins = True
    Left = 3
    Top = 426
    Width = 554
    Height = 41
    Align = alBottom
    BorderOuter = fsFlatRounded
    TabOrder = 0
    Color = clBtnFace
    object btnSave: TRzBitBtn
      Left = 473
      Top = 8
      ModalResult = 1
      Caption = 'Save'
      TabOrder = 0
    end
    object btnCancel: TRzBitBtn
      Left = 8
      Top = 8
      ModalResult = 2
      Caption = 'Cancel'
      TabOrder = 1
    end
  end
  object RzPanel1: TRzPanel
    AlignWithMargins = True
    Left = 3
    Top = 3
    Width = 554
    Height = 417
    Align = alClient
    BorderOuter = fsFlatRounded
    TabOrder = 1
    Color = clBtnFace
    object RzLabel1: TRzLabel
      Left = 8
      Top = 55
      Width = 24
      Height = 17
      Caption = 'Title'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
    object RzLabel2: TRzLabel
      Left = 8
      Top = 98
      Width = 66
      Height = 17
      Caption = 'Description'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
    object rgItemType: TRzRadioGroup
      Left = 8
      Top = 5
      Width = 538
      Height = 45
      Caption = 'Item type'
      Color = clBtnFace
      Columns = 4
      TabOrder = 0
    end
    object edTitle: TRzEdit
      Left = 8
      Top = 75
      Width = 538
      Height = 23
      Text = ''
      TabOrder = 1
    end
    object edComment: TRzEdit
      Left = 8
      Top = 120
      Width = 538
      Height = 23
      Text = ''
      TabOrder = 2
    end
    object pcDetails: TPageControl
      Left = 8
      Top = 152
      Width = 538
      Height = 256
      ActivePage = tsProperties
      TabOrder = 3
      object tsValues: TTabSheet
        Caption = 'Values (0)'
        inline frmValues: TframeItemValues
          Left = 0
          Top = 0
          Width = 530
          Height = 226
          Align = alClient
          TabOrder = 0
        end
      end
      object tsProperties: TTabSheet
        Caption = 'Properties (0)'
        ImageIndex = 1
        object pnlPropButtons: TRzPanel
          AlignWithMargins = True
          Left = 3
          Top = 3
          Width = 524
          Height = 34
          Align = alTop
          BorderOuter = fsNone
          TabOrder = 0
          object btnAddProp: TRzButton
            Left = 0
            Top = 4
            Width = 75
            Caption = 'Add'
            TabOrder = 0
            OnClick = btnAddPropClick
          end
          object btnRemoveProp: TRzButton
            Left = 81
            Top = 4
            Width = 75
            Caption = 'Remove'
            TabOrder = 1
            OnClick = btnRemovePropClick
          end
        end
        object vleProps: TValueListEditor
          AlignWithMargins = True
          Left = 3
          Top = 43
          Width = 524
          Height = 180
          Align = alClient
          KeyOptions = [keyEdit, keyAdd, keyDelete, keyUnique]
          TabOrder = 1
          OnSetEditText = PropertiesChanged
          ColWidths = (
            150
            368)
        end
      end
    end
  end
end
