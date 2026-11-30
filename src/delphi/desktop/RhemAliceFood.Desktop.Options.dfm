object OptionsFrame: TOptionsFrame
  Width = 1072
  Height = 488
  TabOrder = 0
  object Toolbar: TPanel
    Align = alTop
    Height = 44
    BevelOuter = bvNone
    ParentBackground = False
    StyleElements = [seFont, seBorder]
    TabOrder = 0
    object ComboKind: TComboBox
      Left = 8
      Top = 10
      Width = 250
      Style = csDropDownList
      ItemIndex = 0
      Text = 'Perguntas'
      TabOrder = 0
      OnChange = KindChange
      Items.Strings = (
        'Perguntas'
        'Escolhas e adicionais'
        'Perguntas por produto')
    end
    object ButtonNew: TButton
      Left = 270
      Top = 8
      Width = 85
      Height = 30
      Caption = 'Novo'
      TabOrder = 1
      OnClick = NewClick
    end
    object ButtonSave: TButton
      Left = 360
      Top = 8
      Width = 85
      Height = 30
      Caption = 'Salvar'
      TabOrder = 2
      OnClick = SaveClick
    end
    object ButtonRefresh: TButton
      Left = 450
      Top = 8
      Width = 85
      Height = 30
      Caption = 'Atualizar'
      TabOrder = 3
      OnClick = RefreshClick
    end
  end
  object LabelMessage: TLabel
    Align = alBottom
    Height = 30
    AutoSize = False
    Layout = tlCenter
    Caption = 'Selecione a empresa.'
  end
  object ListRecords: TListBox
    Align = alLeft
    Width = 290
    ItemHeight = 24
    TabOrder = 1
    OnClick = SelectRecord
  end
  object Editor: TScrollBox
    Left = 290
    Top = 44
    Width = 782
    Height = 414
    Align = alClient
    BorderStyle = bsNone
    ParentBackground = False
    StyleElements = [seFont, seBorder]
    TabOrder = 2
    object LabelQuestion: TLabel
      Left = 12
      Top = 8
      Caption = 'Pergunta'
    end
    object EditQuestion: TEdit
      Left = 12
      Top = 27
      Width = 530
      TabOrder = 0
      Anchors = [akLeft, akTop, akRight]
    end
    object LabelMinAnswers: TLabel
      Left = 12
      Top = 66
      Caption = 'Minimo de respostas'
    end
    object EditMinAnswers: TEdit
      Left = 12
      Top = 85
      Width = 130
      TabOrder = 1
    end
    object LabelMaxAnswers: TLabel
      Left = 170
      Top = 66
      Caption = 'Maximo de respostas'
    end
    object EditMaxAnswers: TEdit
      Left = 170
      Top = 85
      Width = 130
      TabOrder = 2
    end
    object LabelMinQuantity: TLabel
      Left = 12
      Top = 122
      Caption = 'Quantidade minima'
    end
    object EditMinQuantity: TEdit
      Left = 12
      Top = 141
      Width = 130
      TabOrder = 3
    end
    object LabelMaxQuantity: TLabel
      Left = 170
      Top = 122
      Caption = 'Quantidade maxima'
    end
    object EditMaxQuantity: TEdit
      Left = 170
      Top = 141
      Width = 130
      TabOrder = 4
    end
    object LabelPricing: TLabel
      Left = 330
      Top = 66
      Caption = 'Calculo do preco'
    end
    object ComboPricing: TComboBox
      Left = 330
      Top = 85
      Width = 210
      TabOrder = 5
      Style = csDropDownList
      Items.Strings = (
        'Preco adicional'
        'Media dos sabores')
    end
    object LabelGroup: TLabel
      Left = 12
      Top = 66
      Caption = 'Pergunta cadastrada'
    end
    object ComboGroup: TComboBox
      Left = 12
      Top = 85
      Width = 530
      TabOrder = 6
      Anchors = [akLeft, akTop, akRight]
      Style = csDropDownList
    end
    object LabelProduct: TLabel
      Left = 12
      Top = 122
      Caption = 'Produto (opcional na escolha)'
    end
    object ComboProduct: TComboBox
      Left = 12
      Top = 141
      Width = 530
      TabOrder = 7
      Anchors = [akLeft, akTop, akRight]
      Style = csDropDownList
    end
    object LabelAdditional: TLabel
      Left = 12
      Top = 178
      Caption = 'Adicional por unidade (R$)'
    end
    object EditAdditional: TEdit
      Left = 12
      Top = 197
      Width = 210
      TabOrder = 8
    end
    object LabelPosition: TLabel
      Left = 330
      Top = 178
      Caption = 'Ordem'
    end
    object EditPosition: TEdit
      Left = 330
      Top = 197
      Width = 100
      TabOrder = 9
    end
    object CheckIncluded: TCheckBox
      Left = 240
      Top = 198
      Width = 90
      Caption = 'Incluso'
      TabOrder = 10
    end
    object CheckActive: TCheckBox
      Left = 12
      Top = 258
      Width = 130
      Caption = 'Registro ativo'
      TabOrder = 11
    end
  end
end
