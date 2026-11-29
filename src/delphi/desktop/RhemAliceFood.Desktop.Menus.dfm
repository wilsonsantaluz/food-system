object MenusFrame: TMenusFrame
  Left = 0
  Top = 0
  Width = 1000
  Height = 813
  TabOrder = 0
  object PanelHeader: TPanel
    Left = 0
    Top = 0
    Width = 1000
    Height = 96
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 0
    object LabelTitle: TLabel
      Left = 24
      Top = 12
      Width = 600
      Height = 37
      AutoSize = False
      Caption = 'Card'#225'pios e pre'#231'os'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -27
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object LabelDescription: TLabel
      Left = 24
      Top = 54
      Width = 952
      Height = 36
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      Caption = 'Card'#225'pios por estabelecimento e canal, itens e pre'#231'os com vig'#234'ncia (hor'#225'rio local, gravado em UTC).'
      WordWrap = True
    end
  end
  object PanelFooter: TPanel
    Left = 0
    Top = 781
    Width = 1000
    Height = 32
    Align = alBottom
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 2
    object LabelMessage: TLabel
      AlignWithMargins = True
      Left = 16
      Top = 3
      Width = 968
      Height = 26
      Margins.Left = 16
      Margins.Right = 16
      Align = alClient
      AutoSize = False
      Caption = 'Entre na tela Acesso para consultar os cadastros.'
      Layout = tlCenter
    end
  end
  object PageControlMain: TPageControl
    AlignWithMargins = True
    Left = 16
    Top = 96
    Width = 968
    Height = 685
    Margins.Left = 16
    Margins.Top = 0
    Margins.Right = 16
    Margins.Bottom = 0
    ActivePage = TabMenu
    Align = alClient
    TabOrder = 1
    OnChange = PageControlMainChange
    object TabMenu: TTabSheet
      Caption = 'Card'#225'pios'
      object PanelMenuToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonMenuNew: TButton
          Tag = 0
          Left = 12
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Criar um novo registro (Ctrl+N)'
          Caption = 'Novo'
          TabOrder = 0
          OnClick = ButtonNewClick
        end
        object ButtonMenuSave: TButton
          Tag = 0
          Left = 108
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Gravar as altera'#231#245'es na API'
          Caption = 'Salvar'
          Enabled = False
          TabOrder = 1
          OnClick = ButtonSaveClick
        end
        object ButtonMenuCancel: TButton
          Tag = 0
          Left = 204
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Descartar as altera'#231#245'es do editor'
          Caption = 'Cancelar'
          Enabled = False
          TabOrder = 2
          OnClick = ButtonCancelClick
        end
        object ButtonMenuRefresh: TButton
          Tag = 0
          Left = 300
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Recarregar a lista da API'
          Caption = 'Atualizar'
          TabOrder = 3
          OnClick = ButtonRefreshClick
        end
        object EditMenuSearch: TEdit
          Tag = 0
          Left = 408
          Top = 16
          Width = 240
          Height = 25
          Hint = 'Digite e pressione Enter para pesquisar'
          TabOrder = 4
          TextHint = 'Pesquisar...'
          OnKeyPress = EditSearchKeyPress
        end
        object CheckMenuActiveOnly: TCheckBox
          Tag = 0
          Left = 664
          Top = 19
          Width = 140
          Height = 19
          Hint = 'Ocultar registros inativos'
          Caption = 'Somente ativos'
          TabOrder = 5
          OnClick = ButtonRefreshClick
        end
      end
      object GroupBoxMenuEditor: TGroupBox
        AlignWithMargins = True
        Left = 584
        Top = 64
        Width = 400
        Height = 560
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alRight
        Caption = 'Dados do card'#225'pio'
        Enabled = False
        TabOrder = 1
        object LabelEditMenuName: TLabel
          Left = 16
          Top = 28
          Width = 300
          Height = 17
          Caption = 'Nome do card'#225'pio'
          FocusControl = EditMenuName
        end
        object EditMenuName: TEdit
          Left = 16
          Top = 48
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          MaxLength = 80
          TabOrder = 0
        end
        object LabelComboMenuChannel: TLabel
          Left = 16
          Top = 84
          Width = 300
          Height = 17
          Caption = 'Canal'
          FocusControl = ComboMenuChannel
        end
        object ComboMenuChannel: TComboBox
          Left = 16
          Top = 104
          Width = 200
          Height = 25
          Style = csDropDownList
          TabOrder = 1
          Items.Strings = (
            'Sal'#227'o'
            'Delivery')
        end
        object CheckMenuActive: TCheckBox
          Left = 16
          Top = 140
          Width = 360
          Height = 19
          Caption = 'Ativo'
          TabOrder = 2
        end
      end
      object ListViewMenu: TListView
        Tag = 0
        AlignWithMargins = True
        Left = 8
        Top = 64
        Width = 560
        Height = 560
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alClient
        Columns = <
      item
        Caption = 'Nome'
        Width = 320
      end
      item
        Caption = 'Canal'
        Width = 100
      end
      item
        Caption = 'Situa'#231#227'o'
        Width = 90
      end>
        GridLines = True
        HideSelection = False
        ReadOnly = True
        RowSelect = True
        TabOrder = 2
        ViewStyle = vsReport
        OnSelectItem = ListViewSelectItem
      end
    end
    object TabItem: TTabSheet
      Caption = 'Itens do card'#225'pio'
      object PanelItemToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonItemNew: TButton
          Tag = 1
          Left = 12
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Criar um novo registro (Ctrl+N)'
          Caption = 'Novo'
          TabOrder = 0
          OnClick = ButtonNewClick
        end
        object ButtonItemSave: TButton
          Tag = 1
          Left = 108
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Gravar as altera'#231#245'es na API'
          Caption = 'Salvar'
          Enabled = False
          TabOrder = 1
          OnClick = ButtonSaveClick
        end
        object ButtonItemCancel: TButton
          Tag = 1
          Left = 204
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Descartar as altera'#231#245'es do editor'
          Caption = 'Cancelar'
          Enabled = False
          TabOrder = 2
          OnClick = ButtonCancelClick
        end
        object ButtonItemRefresh: TButton
          Tag = 1
          Left = 300
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Recarregar a lista da API'
          Caption = 'Atualizar'
          TabOrder = 3
          OnClick = ButtonRefreshClick
        end
      end
      object GroupBoxItemEditor: TGroupBox
        AlignWithMargins = True
        Left = 584
        Top = 64
        Width = 400
        Height = 560
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alRight
        Caption = 'Item do card'#225'pio'
        Enabled = False
        TabOrder = 1
        object LabelComboItemMenu: TLabel
          Left = 16
          Top = 28
          Width = 300
          Height = 17
          Caption = 'Card'#225'pio'
          FocusControl = ComboItemMenu
        end
        object ComboItemMenu: TComboBox
          Left = 16
          Top = 48
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          Style = csDropDownList
          TabOrder = 0
        end
        object LabelComboItemProduct: TLabel
          Left = 16
          Top = 84
          Width = 300
          Height = 17
          Caption = 'Produto'
          FocusControl = ComboItemProduct
        end
        object ComboItemProduct: TComboBox
          Left = 16
          Top = 104
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          Style = csDropDownList
          TabOrder = 1
        end
        object LabelEditItemPosition: TLabel
          Left = 16
          Top = 140
          Width = 300
          Height = 17
          Caption = 'Ordem no card'#225'pio'
          FocusControl = EditItemPosition
        end
        object EditItemPosition: TEdit
          Left = 16
          Top = 160
          Width = 100
          Height = 25
          Tag = 0
          MaxLength = 4
          NumbersOnly = True
          TabOrder = 2
        end
        object CheckItemAvailable: TCheckBox
          Left = 16
          Top = 196
          Width = 360
          Height = 19
          Caption = 'Dispon'#237'vel no card'#225'pio'
          TabOrder = 3
        end
        object CheckItemActive: TCheckBox
          Left = 16
          Top = 226
          Width = 360
          Height = 19
          Caption = 'Ativo'
          TabOrder = 4
        end
      end
      object ListViewItem: TListView
        Tag = 1
        AlignWithMargins = True
        Left = 8
        Top = 64
        Width = 560
        Height = 560
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alClient
        Columns = <
      item
        Caption = 'Card'#225'pio'
        Width = 140
      end
      item
        Caption = 'Produto'
        Width = 170
      end
      item
        Caption = 'Ordem'
        Width = 50
      end
      item
        Caption = 'Dispon'#237'vel'
        Width = 80
      end
      item
        Caption = 'Situa'#231#227'o'
        Width = 80
      end>
        GridLines = True
        HideSelection = False
        ReadOnly = True
        RowSelect = True
        TabOrder = 2
        ViewStyle = vsReport
        OnSelectItem = ListViewSelectItem
      end
    end
    object TabPrice: TTabSheet
      Caption = 'Pre'#231'os'
      object PanelPriceToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonPriceNew: TButton
          Tag = 2
          Left = 12
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Criar um novo registro (Ctrl+N)'
          Caption = 'Novo'
          TabOrder = 0
          OnClick = ButtonNewClick
        end
        object ButtonPriceSave: TButton
          Tag = 2
          Left = 108
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Gravar as altera'#231#245'es na API'
          Caption = 'Salvar'
          Enabled = False
          TabOrder = 1
          OnClick = ButtonSaveClick
        end
        object ButtonPriceCancel: TButton
          Tag = 2
          Left = 204
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Descartar as altera'#231#245'es do editor'
          Caption = 'Cancelar'
          Enabled = False
          TabOrder = 2
          OnClick = ButtonCancelClick
        end
        object ButtonPriceRefresh: TButton
          Tag = 2
          Left = 300
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Recarregar a lista da API'
          Caption = 'Atualizar'
          TabOrder = 3
          OnClick = ButtonRefreshClick
        end
      end
      object GroupBoxPriceEditor: TGroupBox
        AlignWithMargins = True
        Left = 584
        Top = 64
        Width = 400
        Height = 560
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alRight
        Caption = 'Pre'#231'o com vig'#234'ncia'
        Enabled = False
        TabOrder = 1
        object LabelComboPriceProduct: TLabel
          Left = 16
          Top = 28
          Width = 300
          Height = 17
          Caption = 'Produto'
          FocusControl = ComboPriceProduct
        end
        object ComboPriceProduct: TComboBox
          Left = 16
          Top = 48
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          Style = csDropDownList
          TabOrder = 0
        end
        object LabelComboPriceChannel: TLabel
          Left = 16
          Top = 84
          Width = 300
          Height = 17
          Caption = 'Canal'
          FocusControl = ComboPriceChannel
        end
        object ComboPriceChannel: TComboBox
          Left = 16
          Top = 104
          Width = 200
          Height = 25
          Style = csDropDownList
          TabOrder = 1
          Items.Strings = (
            'Sal'#227'o'
            'Delivery')
        end
        object LabelDateTimePriceFrom: TLabel
          Left = 16
          Top = 140
          Width = 300
          Height = 17
          Caption = 'In'#237'cio da vig'#234'ncia'
        end
        object DateTimePriceFromDate: TDateTimePicker
          Left = 16
          Top = 160
          Width = 160
          Height = 25
          Date = 46023.000000000000000000
          Time = 46023.000000000000000000
          TabOrder = 2
          Hint = 'Data (hor'#225'rio local do computador)'
        end
        object DateTimePriceFromTime: TDateTimePicker
          Left = 184
          Top = 160
          Width = 120
          Height = 25
          Date = 46023.000000000000000000
          Time = 46023.000000000000000000
          Kind = dtkTime
          TabOrder = 3
          Hint = 'Hora (hor'#225'rio local do computador)'
        end
        object CheckPriceHasEnd: TCheckBox
          Left = 16
          Top = 196
          Width = 360
          Height = 19
          Caption = 'Possui fim de vig'#234'ncia'
          TabOrder = 4
          Hint = 'Sem fim: vale at'#233' ser encerrado por outro pre'#231'o'
          OnClick = CheckPriceHasEndClick
        end
        object LabelDateTimePriceUntil: TLabel
          Left = 16
          Top = 226
          Width = 300
          Height = 17
          Caption = 'Fim da vig'#234'ncia (exclusivo)'
        end
        object DateTimePriceUntilDate: TDateTimePicker
          Left = 16
          Top = 246
          Width = 160
          Height = 25
          Date = 46023.000000000000000000
          Time = 46023.000000000000000000
          TabOrder = 5
          Hint = 'Data (hor'#225'rio local do computador)'
        end
        object DateTimePriceUntilTime: TDateTimePicker
          Left = 184
          Top = 246
          Width = 120
          Height = 25
          Date = 46023.000000000000000000
          Time = 46023.000000000000000000
          Kind = dtkTime
          TabOrder = 6
          Hint = 'Hora (hor'#225'rio local do computador)'
        end
        object LabelEditPriceAmount: TLabel
          Left = 16
          Top = 282
          Width = 300
          Height = 17
          Caption = 'Valor em reais'
          FocusControl = EditPriceAmount
        end
        object EditPriceAmount: TEdit
          Left = 16
          Top = 302
          Width = 160
          Height = 25
          Tag = 0
          MaxLength = 15
          TabOrder = 7
          TextHint = '12,50'
        end
        object CheckPriceActive: TCheckBox
          Left = 16
          Top = 338
          Width = 360
          Height = 19
          Caption = 'Ativo'
          TabOrder = 8
        end
      end
      object ListViewPrice: TListView
        Tag = 2
        AlignWithMargins = True
        Left = 8
        Top = 64
        Width = 560
        Height = 560
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alClient
        Columns = <
      item
        Caption = 'Produto'
        Width = 130
      end
      item
        Caption = 'Canal'
        Width = 60
      end
      item
        Caption = 'In'#237'cio'
        Width = 115
      end
      item
        Caption = 'Fim'
        Width = 115
      end
      item
        Caption = 'Valor (R$)'
        Width = 70
      end
      item
        Caption = 'Situa'#231#227'o'
        Width = 50
      end>
        GridLines = True
        HideSelection = False
        ReadOnly = True
        RowSelect = True
        TabOrder = 2
        ViewStyle = vsReport
        OnSelectItem = ListViewSelectItem
      end
    end
    object TabPreview: TTabSheet
      Caption = 'Pr'#233'via do card'#225'pio'
      object PanelPreviewToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object LabelPreviewChannel: TLabel
          Left = 12
          Top = 20
          Width = 40
          Height = 17
          Caption = 'Canal'
        end
        object ComboPreviewChannel: TComboBox
          Left = 60
          Top = 16
          Width = 140
          Height = 25
          Style = csDropDownList
          ItemIndex = 0
          TabOrder = 0
          Text = 'Sal'#227'o'
          Items.Strings = (
            'Sal'#227'o'
            'Delivery')
        end
        object LabelPreviewAt: TLabel
          Left = 216
          Top = 20
          Width = 60
          Height = 17
          Caption = 'Momento'
        end
        object DateTimePreviewDate: TDateTimePicker
          Left = 284
          Top = 16
          Width = 140
          Height = 25
          Date = 46023.000000000000000000
          Time = 46023.000000000000000000
          TabOrder = 1
        end
        object DateTimePreviewTime: TDateTimePicker
          Left = 432
          Top = 16
          Width = 110
          Height = 25
          Date = 46023.000000000000000000
          Time = 46023.000000000000000000
          Kind = dtkTime
          TabOrder = 2
        end
        object ButtonPreview: TButton
          Left = 556
          Top = 10
          Width = 140
          Height = 36
          Hint = 'Consultar o card'#225'pio resolvido pela API (itens dispon'#237'veis e pre'#231'o vigente)'
          Caption = 'Consultar'
          TabOrder = 3
          OnClick = ButtonPreviewClick
        end
      end
      object ListViewPreview: TListView
        AlignWithMargins = True
        Left = 8
        Top = 64
        Width = 976
        Height = 560
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alClient
        Columns = <
      item
        Caption = 'Card'#225'pio'
        Width = 150
      end
      item
        Caption = 'C'#243'digo'
        Width = 90
      end
      item
        Caption = 'Descri'#231#227'o'
        Width = 260
      end
      item
        Caption = 'Categoria'
        Width = 150
      end
      item
        Caption = 'Unidade'
        Width = 70
      end
      item
        Caption = 'Pre'#231'o (R$)'
        Width = 110
      end>
        GridLines = True
        ReadOnly = True
        RowSelect = True
        TabOrder = 1
        ViewStyle = vsReport
      end
    end
  end
end
