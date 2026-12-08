object frameItemValues: TframeItemValues
  Left = 0
  Top = 0
  Width = 522
  Height = 258
  TabOrder = 0
  object pnlValueButtons: TRzPanel
    AlignWithMargins = True
    Left = 3
    Top = 3
    Width = 516
    Height = 34
    Align = alTop
    BorderOuter = fsNone
    TabOrder = 0
    object btnAddValue: TRzButton
      Left = 0
      Top = 4
      Width = 75
      Caption = 'Add'
      TabOrder = 0
      OnClick = btnAddValueClick
    end
    object btnEditValue: TRzButton
      Left = 81
      Top = 4
      Width = 75
      Caption = 'Edit'
      Enabled = False
      TabOrder = 1
      OnClick = btnEditValueClick
    end
    object btnDeleteValue: TRzButton
      Left = 162
      Top = 4
      Width = 75
      Caption = 'Delete'
      Enabled = False
      TabOrder = 2
      OnClick = btnDeleteValueClick
    end
  end
  object pnlValueSource: TRzPanel
    AlignWithMargins = True
    Left = 3
    Top = 221
    Width = 516
    Height = 34
    Align = alBottom
    BorderOuter = fsNone
    TabOrder = 1
    object lblValueSource: TLabel
      Left = 4
      Top = 9
      Width = 410
      Height = 15
      AutoSize = False
      EllipsisPosition = epEndEllipsis
      ShowHint = True
    end
    object btnGoToFile: TRzButton
      Left = 424
      Top = 4
      Width = 90
      Caption = 'Go to file'
      Enabled = False
      TabOrder = 0
      OnClick = btnGoToFileClick
    end
  end
  object lvValues: TListView
    AlignWithMargins = True
    Left = 3
    Top = 43
    Width = 516
    Height = 172
    Align = alClient
    Columns = <
      item
        Caption = 'Quantity'
        Width = 100
      end
      item
        Caption = 'Value'
        Width = 110
      end
      item
        Caption = 'Kind'
        Width = 80
      end
      item
        AutoSize = True
        Caption = 'Note'
        Width = 200
      end>
    HideSelection = False
    ReadOnly = True
    RowSelect = True
    TabOrder = 2
    ViewStyle = vsReport
    OnDblClick = lvValuesDblClick
    OnKeyDown = lvValuesKeyDown
    OnSelectItem = lvValuesSelectItem
  end
end
