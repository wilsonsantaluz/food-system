object RecordFormFrame: TRecordFormFrame
  Left = 0
  Top = 0
  Width = 1000
  Height = 813
  TabOrder = 0
  object PanelHeader: TPanel
    Left = 0
    Top = 0
    Width = 1000
    Height = 106
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 0
    object LabelTitle: TLabel
      Left = 24
      Top = 14
      Width = 400
      Height = 37
      Caption = 'Formul'#225'rio-base'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -27
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object LabelDescription: TLabel
      Left = 24
      Top = 56
      Width = 952
      Height = 44
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      Caption = 'PR'#201'VIA VISUAL - Campos ilustrativos, sem regras de obrigatoriedade, valida'#231#227'o ou persist'#234'ncia.'
      WordWrap = True
    end
  end
  object PanelToolbar: TPanel
    Left = 0
    Top = 106
    Width = 1000
    Height = 68
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 1
    object ButtonClearPreview: TButton
      Left = 24
      Top = 12
      Width = 180
      Height = 44
      Hint = 'Apaga o texto digitado nos campos ilustrativos'
      Caption = 'Limpar pr'#233'via'
      TabOrder = 0
      OnClick = ButtonClearPreviewClick
    end
    object ButtonSave: TButton
      Left = 216
      Top = 12
      Width = 220
      Height = 44
      Hint = 'Grava'#231#227'o indispon'#237'vel nesta pr'#233'via'
      Caption = 'Salvar indispon'#237'vel'
      Enabled = False
      TabOrder = 1
    end
  end
  object GroupBoxFields: TGroupBox
    AlignWithMargins = True
    Left = 24
    Top = 182
    Width = 952
    Height = 290
    Margins.Left = 24
    Margins.Top = 8
    Margins.Right = 24
    Margins.Bottom = 8
    Align = alTop
    Caption = 'Dados ilustrativos'
    TabOrder = 2
    object LabelDescriptionField: TLabel
      Left = 20
      Top = 32
      Width = 140
      Height = 17
      Caption = 'Descri'#231#227'o ilustrativa'
      FocusControl = EditDescription
    end
    object LabelReference: TLabel
      Left = 20
      Top = 116
      Width = 140
      Height = 17
      Caption = 'Refer'#234'ncia ilustrativa'
      FocusControl = EditReference
    end
    object LabelNote: TLabel
      Left = 20
      Top = 200
      Width = 140
      Height = 17
      Caption = 'Observa'#231#227'o ilustrativa'
      FocusControl = EditNote
    end
    object EditDescription: TEdit
      Left = 20
      Top = 56
      Width = 460
      Height = 25
      TabOrder = 0
    end
    object EditReference: TEdit
      Left = 20
      Top = 140
      Width = 460
      Height = 25
      TabOrder = 1
    end
    object EditNote: TEdit
      Left = 20
      Top = 224
      Width = 460
      Height = 25
      TabOrder = 2
    end
  end
end
