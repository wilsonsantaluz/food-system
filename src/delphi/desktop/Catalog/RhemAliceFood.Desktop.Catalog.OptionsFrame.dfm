object OptionsFrame: TOptionsFrame
  Width = 1072
  Height = 488
  Font.Height = -12
  Font.Name = 'Segoe UI'
  ParentFont = False
  TabOrder = 0
  object Toolbar: TRhemCard
    Left = 0
    Top = 0
    Width = 1072
    Height = 64
    Align = alTop
    Padding.Left = 0
    Padding.Top = 0
    Padding.Right = 0
    Padding.Bottom = 0
    Variant = cvTransparent
    TabOrder = 0
    object FieldKind: TRhemFormField
      Left = 0
      Top = 0
      Width = 280
      Height = 58
      Align = alLeft
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 0
      Margins.Right = 0
      Margins.Bottom = 8
      Caption = 'Tipo de cadastro'
      TabOrder = 0
      object ComboKind: TComboBox
        Left = 12
        Top = 29
        Width = 256
        Height = 21
        Anchors = [akLeft, akTop, akRight]
        TabOrder = 0
        Style = csDropDownList
        ItemIndex = 0
        Text = 'Perguntas'
        OnChange = KindChange
        Items.Strings = (
        'Perguntas'
        'Escolhas e adicionais'
        'Perguntas por produto')
      end
    end
    object ButtonNew: TRhemButton
      Left = 648
      Top = 18
      Width = 120
      Height = 40
      Align = alRight
      AlignWithMargins = True
      Margins.Left = 12
      Margins.Top = 18
      Margins.Right = 0
      Margins.Bottom = 6
      Kind = bkSecondary
      IconName = 'plus'
      Caption = 'Novo'
      Hint = 'Novo cadastro'
      ShowHint = True
      TabOrder = 1
      OnClick = NewClick
    end
    object ButtonRefresh: TRhemButton
      Left = 780
      Top = 18
      Width = 128
      Height = 40
      Align = alRight
      AlignWithMargins = True
      Margins.Left = 12
      Margins.Top = 18
      Margins.Right = 0
      Margins.Bottom = 6
      Kind = bkGhost
      IconName = 'refresh'
      Caption = 'Atualizar'
      Hint = 'Atualizar cadastro'
      ShowHint = True
      TabOrder = 2
      OnClick = RefreshClick
    end
    object ButtonSave: TRhemButton
      Left = 920
      Top = 18
      Width = 136
      Height = 40
      Align = alRight
      AlignWithMargins = True
      Margins.Left = 12
      Margins.Top = 18
      Margins.Right = 0
      Margins.Bottom = 6
      Kind = bkPrimary
      IconName = 'save'
      Caption = 'Salvar'
      Hint = 'Salvar cadastro'
      ShowHint = True
      TabOrder = 3
      OnClick = SaveClick
    end
  end
  object LabelMessage: TLabel
    Left = 0
    Top = 460
    Width = 1072
    Height = 28
    Align = alBottom
    AutoSize = False
    Layout = tlCenter
    EllipsisPosition = epEndEllipsis
    Caption = 'Selecione a empresa.'
    Font.Height = -11
    Font.Name = 'Segoe UI'
    ParentFont = False
  end
  object ListCard: TRhemCard
    Left = 0
    Top = 64
    Width = 380
    Height = 396
    Align = alLeft
    Padding.Left = 1
    Padding.Top = 0
    Padding.Right = 1
    Padding.Bottom = 1
    TabOrder = 1
    object ListHeader: TRhemCard
      Left = 1
      Top = 0
      Width = 378
      Height = 48
      Align = alTop
      Padding.Left = 16
      Padding.Top = 8
      Padding.Right = 16
      Padding.Bottom = 8
      Title = 'Registros'
      TitleInline = True
      Variant = cvTransparent
      TabOrder = 0
    end
    object GridRecords: TRhemDataGrid
      Left = 1
      Top = 48
      Width = 378
      Height = 348
      Align = alClient
      Header.AutoSizeIndex = 0
      Header.Height = 42
      Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
      MultiSelect = False
      EmptyTitle = 'Nenhum registro'
      EmptyDescription = 'Clique em Novo para cadastrar.'
      TabOrder = 1
      OnSelectionChanged = SelectRecord
      Header.Columns = <
        item
          Position = 0
          Text = 'Descri'#231''#227'o'
          Width = 260
          FieldName = 'display_name'
          SecondaryField = 'display_detail'
          Kind = ckTwoLine
        end
        item
          Position = 1
          Text = 'Situa'#231''#227'o'
          Width = 100
          FieldName = 'active'
          Kind = ckStatus
        end>
    end
  end
  object EditorShell: TRhemCard
    Left = 396
    Top = 64
    Width = 676
    Height = 396
    Align = alClient
    AlignWithMargins = True
    Margins.Left = 16
    Margins.Top = 0
    Margins.Right = 0
    Margins.Bottom = 0
    Padding.Left = 16
    Padding.Top = 12
    Padding.Right = 16
    Padding.Bottom = 12
    Title = 'Dados da pergunta'
    TitleIcon = 'tag'
    TabOrder = 2
    object Editor: TScrollBox
      Left = 16
      Top = 46
      Width = 644
      Height = 338
      Align = alClient
      BorderStyle = bsNone
      ParentBackground = False
      StyleElements = [seFont, seBorder]
      TabOrder = 0
      object FieldQuestion: TRhemFormField
        Left = 0
        Top = 0
        Width = 620
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'Pergunta'
        TabOrder = 0
        Required = True
        object EditQuestion: TEdit
          Left = 12
          Top = 29
          Width = 596
          Height = 21
          Anchors = [akLeft, akTop, akRight]
          TabOrder = 0
          MaxLength = 160
        end
      end
      object AnswersRow: TGridPanel
        Left = 0
        Top = 66
        Width = 620
        Height = 66
        Align = alTop
        BevelOuter = bvNone
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        TabOrder = 1
        ColumnCollection = <
          item
            Value = 50.000000000000000000
          end
          item
            Value = 50.000000000000000000
          end>
        ControlCollection = <
          item
            Column = 0
            Control = FieldMinAnswers
            Row = 0
          end
          item
            Column = 1
            Control = FieldMaxAnswers
            Row = 0
          end>
        RowCollection = <
          item
            Value = 100.000000000000000000
          end>
        object FieldMinAnswers: TRhemFormField
          Left = 0
          Top = 0
          Width = 310
          Height = 58
          Align = alClient
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 8
          Caption = 'M'#237'nimo de respostas'
          TabOrder = 0
          object EditMinAnswers: TEdit
            Left = 12
            Top = 29
            Width = 286
            Height = 21
            Anchors = [akLeft, akTop, akRight]
            TabOrder = 0
            MaxLength = 3
            NumbersOnly = True
          end
        end
        object FieldMaxAnswers: TRhemFormField
          Left = 0
          Top = 0
          Width = 310
          Height = 58
          Align = alClient
          AlignWithMargins = True
          Margins.Left = 8
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 8
          Caption = 'M'#225'ximo de respostas'
          TabOrder = 1
          object EditMaxAnswers: TEdit
            Left = 12
            Top = 29
            Width = 286
            Height = 21
            Anchors = [akLeft, akTop, akRight]
            TabOrder = 0
            MaxLength = 3
            NumbersOnly = True
          end
        end
      end
      object QuantitiesRow: TGridPanel
        Left = 0
        Top = 132
        Width = 620
        Height = 66
        Align = alTop
        BevelOuter = bvNone
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        TabOrder = 2
        ColumnCollection = <
          item
            Value = 50.000000000000000000
          end
          item
            Value = 50.000000000000000000
          end>
        ControlCollection = <
          item
            Column = 0
            Control = FieldMinQuantity
            Row = 0
          end
          item
            Column = 1
            Control = FieldMaxQuantity
            Row = 0
          end>
        RowCollection = <
          item
            Value = 100.000000000000000000
          end>
        object FieldMinQuantity: TRhemFormField
          Left = 0
          Top = 0
          Width = 310
          Height = 58
          Align = alClient
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 8
          Caption = 'Quantidade m'#237'nima'
          TabOrder = 0
          object EditMinQuantity: TEdit
            Left = 12
            Top = 29
            Width = 286
            Height = 21
            Anchors = [akLeft, akTop, akRight]
            TabOrder = 0
            MaxLength = 4
            NumbersOnly = True
          end
        end
        object FieldMaxQuantity: TRhemFormField
          Left = 0
          Top = 0
          Width = 310
          Height = 58
          Align = alClient
          AlignWithMargins = True
          Margins.Left = 8
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 8
          Caption = 'Quantidade m'#225'xima'
          TabOrder = 1
          object EditMaxQuantity: TEdit
            Left = 12
            Top = 29
            Width = 286
            Height = 21
            Anchors = [akLeft, akTop, akRight]
            TabOrder = 0
            MaxLength = 4
            NumbersOnly = True
          end
        end
      end
      object FieldPricing: TRhemFormField
        Left = 0
        Top = 198
        Width = 620
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'C'#225'lculo do pre'#231'o'
        TabOrder = 3
        object ComboPricing: TComboBox
          Left = 12
          Top = 29
          Width = 596
          Height = 21
          Anchors = [akLeft, akTop, akRight]
          TabOrder = 0
          Style = csDropDownList
          Items.Strings = (
          'Pre'#231'o adicional'
          'M'#233'dia dos sabores')
        end
      end
      object FieldGroup: TRhemFormField
        Left = 0
        Top = 264
        Width = 620
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'Pergunta cadastrada'
        TabOrder = 4
        Required = True
        object ComboGroup: TComboBox
          Left = 12
          Top = 29
          Width = 596
          Height = 21
          Anchors = [akLeft, akTop, akRight]
          TabOrder = 0
          Style = csDropDownList
        end
      end
      object FieldProduct: TRhemFormField
        Left = 0
        Top = 330
        Width = 620
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'Produto (opcional)'
        TabOrder = 5
        object ComboProduct: TComboBox
          Left = 12
          Top = 29
          Width = 596
          Height = 21
          Anchors = [akLeft, akTop, akRight]
          TabOrder = 0
          Style = csDropDownList
        end
      end
      object FieldAdditional: TRhemFormField
        Left = 0
        Top = 396
        Width = 620
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'Adicional por unidade (R$)'
        TabOrder = 6
        object EditAdditional: TEdit
          Left = 12
          Top = 29
          Width = 596
          Height = 21
          Anchors = [akLeft, akTop, akRight]
          TabOrder = 0
          MaxLength = 15
        end
      end
      object FieldPosition: TRhemFormField
        Left = 0
        Top = 462
        Width = 620
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'Ordem de exibi'#231''#227'o'
        TabOrder = 7
        object EditPosition: TEdit
          Left = 12
          Top = 29
          Width = 596
          Height = 21
          Anchors = [akLeft, akTop, akRight]
          TabOrder = 0
          MaxLength = 4
          NumbersOnly = True
        end
      end
      object CheckIncluded: TCheckBox
        Left = 0
        Top = 528
        Width = 620
        Height = 26
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 6
        Caption = 'Escolha inclusa, sem valor adicional'
        TabOrder = 8
      end
      object CheckActive: TCheckBox
        Left = 0
        Top = 560
        Width = 620
        Height = 26
        Align = alTop
        Caption = 'Registro ativo'
        TabOrder = 9
      end
    end
  end
end
