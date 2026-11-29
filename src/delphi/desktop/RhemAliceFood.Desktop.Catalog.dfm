object CatalogFrame: TCatalogFrame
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
      Caption = 'Cat'#225'logo'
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
      Caption = 'Categorias, unidades e produtos compartilhados pela empresa; disponibilidade por estabelecimento.'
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
    ActivePage = TabCategory
    Align = alClient
    TabOrder = 1
    OnChange = PageControlMainChange
    object TabCategory: TTabSheet
      Caption = 'Categorias'
      object PanelCategoryToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonCategoryNew: TButton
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
        object ButtonCategorySave: TButton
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
        object ButtonCategoryCancel: TButton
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
        object ButtonCategoryRefresh: TButton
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
        object EditCategorySearch: TEdit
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
        object CheckCategoryActiveOnly: TCheckBox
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
      object GroupBoxCategoryEditor: TGroupBox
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
        Caption = 'Dados da categoria'
        Enabled = False
        TabOrder = 1
        object LabelEditCategoryName: TLabel
          Left = 16
          Top = 28
          Width = 300
          Height = 17
          Caption = 'Nome da categoria'
          FocusControl = EditCategoryName
        end
        object EditCategoryName: TEdit
          Left = 16
          Top = 48
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          MaxLength = 80
          TabOrder = 0
        end
        object LabelEditCategoryPosition: TLabel
          Left = 16
          Top = 84
          Width = 300
          Height = 17
          Caption = 'Ordem de exibi'#231#227'o (0 a 9999)'
          FocusControl = EditCategoryPosition
        end
        object EditCategoryPosition: TEdit
          Left = 16
          Top = 104
          Width = 100
          Height = 25
          Tag = 0
          MaxLength = 4
          NumbersOnly = True
          TabOrder = 1
        end
        object CheckCategoryActive: TCheckBox
          Left = 16
          Top = 140
          Width = 360
          Height = 19
          Caption = 'Ativa'
          TabOrder = 2
        end
      end
      object ListViewCategory: TListView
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
        Caption = 'Ordem'
        Width = 70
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
    object TabUnit: TTabSheet
      Caption = 'Unidades'
      object PanelUnitToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonUnitNew: TButton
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
        object ButtonUnitSave: TButton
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
        object ButtonUnitCancel: TButton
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
        object ButtonUnitRefresh: TButton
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
        object EditUnitSearch: TEdit
          Tag = 1
          Left = 408
          Top = 16
          Width = 240
          Height = 25
          Hint = 'Digite e pressione Enter para pesquisar'
          TabOrder = 4
          TextHint = 'Pesquisar...'
          OnKeyPress = EditSearchKeyPress
        end
        object CheckUnitActiveOnly: TCheckBox
          Tag = 1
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
      object GroupBoxUnitEditor: TGroupBox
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
        Caption = 'Dados da unidade de medida'
        Enabled = False
        TabOrder = 1
        object LabelEditUnitCode: TLabel
          Left = 16
          Top = 28
          Width = 300
          Height = 17
          Caption = 'C'#243'digo ('#250'nico na empresa)'
          FocusControl = EditUnitCode
        end
        object EditUnitCode: TEdit
          Left = 16
          Top = 48
          Width = 120
          Height = 25
          Tag = 0
          MaxLength = 10
          TabOrder = 0
          TextHint = 'UN, KG, LT'
        end
        object LabelEditUnitDescription: TLabel
          Left = 16
          Top = 84
          Width = 300
          Height = 17
          Caption = 'Descri'#231#227'o'
          FocusControl = EditUnitDescription
        end
        object EditUnitDescription: TEdit
          Left = 16
          Top = 104
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          MaxLength = 60
          TabOrder = 1
        end
        object CheckUnitActive: TCheckBox
          Left = 16
          Top = 140
          Width = 360
          Height = 19
          Caption = 'Ativa'
          TabOrder = 2
        end
      end
      object ListViewUnit: TListView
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
        Caption = 'C'#243'digo'
        Width = 100
      end
      item
        Caption = 'Descri'#231#227'o'
        Width = 300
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
    object TabProduct: TTabSheet
      Caption = 'Produtos'
      object PanelProductToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonProductNew: TButton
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
        object ButtonProductSave: TButton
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
        object ButtonProductCancel: TButton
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
        object ButtonProductRefresh: TButton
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
        object EditProductSearch: TEdit
          Tag = 2
          Left = 408
          Top = 16
          Width = 240
          Height = 25
          Hint = 'Digite e pressione Enter para pesquisar'
          TabOrder = 4
          TextHint = 'Pesquisar...'
          OnKeyPress = EditSearchKeyPress
        end
        object CheckProductActiveOnly: TCheckBox
          Tag = 2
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
      object GroupBoxProductEditor: TGroupBox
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
        Caption = 'Dados do produto'
        Enabled = False
        TabOrder = 1
        object LabelEditProductCode: TLabel
          Left = 16
          Top = 28
          Width = 300
          Height = 17
          Caption = 'C'#243'digo ('#250'nico na empresa, sem diferenciar mai'#250'sculas)'
          FocusControl = EditProductCode
        end
        object EditProductCode: TEdit
          Left = 16
          Top = 48
          Width = 200
          Height = 25
          Tag = 0
          MaxLength = 30
          TabOrder = 0
        end
        object LabelEditProductDescription: TLabel
          Left = 16
          Top = 84
          Width = 300
          Height = 17
          Caption = 'Descri'#231#227'o'
          FocusControl = EditProductDescription
        end
        object EditProductDescription: TEdit
          Left = 16
          Top = 104
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          MaxLength = 160
          TabOrder = 1
        end
        object LabelComboProductCategory: TLabel
          Left = 16
          Top = 140
          Width = 300
          Height = 17
          Caption = 'Categoria (obrigat'#243'ria)'
          FocusControl = ComboProductCategory
        end
        object ComboProductCategory: TComboBox
          Left = 16
          Top = 160
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          Style = csDropDownList
          TabOrder = 2
        end
        object LabelComboProductUnit: TLabel
          Left = 16
          Top = 196
          Width = 300
          Height = 17
          Caption = 'Unidade de medida (obrigat'#243'ria)'
          FocusControl = ComboProductUnit
        end
        object ComboProductUnit: TComboBox
          Left = 16
          Top = 216
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          Style = csDropDownList
          TabOrder = 3
        end
        object CheckProductActive: TCheckBox
          Left = 16
          Top = 252
          Width = 360
          Height = 19
          Caption = 'Ativo'
          TabOrder = 4
        end
        object GroupBoxImages: TGroupBox
          Left = 16
          Top = 282
          Width = 360
          Height = 230
          Anchors = [akLeft, akTop, akRight]
          Caption = 'Imagem do produto (PNG/JPEG at'#233' 512 KB)'
          TabOrder = 9
          object ImageProduct: TImage
            Left = 10
            Top = 22
            Width = 160
            Height = 160
            Center = True
            Proportional = True
            Stretch = True
          end
          object LabelImageInfo: TLabel
            Left = 180
            Top = 22
            Width = 170
            Height = 120
            AutoSize = False
            Caption = 'Sem imagem.'
            WordWrap = True
          end
          object ButtonImageAdd: TButton
            Left = 10
            Top = 190
            Width = 150
            Height = 30
            Hint = 'Enviar uma imagem para o produto selecionado'
            Caption = 'Adicionar imagem'
            TabOrder = 0
            OnClick = ButtonImageAddClick
          end
          object ButtonImageRemove: TButton
            Left = 170
            Top = 190
            Width = 150
            Height = 30
            Hint = 'Remover a imagem exibida'
            Caption = 'Remover imagem'
            TabOrder = 1
            OnClick = ButtonImageRemoveClick
          end
        end
      end
      object ListViewProduct: TListView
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
        Caption = 'C'#243'digo'
        Width = 80
      end
      item
        Caption = 'Descri'#231#227'o'
        Width = 200
      end
      item
        Caption = 'Categoria'
        Width = 120
      end
      item
        Caption = 'Unidade'
        Width = 60
      end
      item
        Caption = 'Situa'#231#227'o'
        Width = 75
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
    object TabAvailability: TTabSheet
      Caption = 'Disponibilidade na filial'
      object PanelAvailabilityToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonAvailabilityNew: TButton
          Tag = 3
          Left = 12
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Criar um novo registro (Ctrl+N)'
          Caption = 'Novo'
          TabOrder = 0
          OnClick = ButtonNewClick
        end
        object ButtonAvailabilitySave: TButton
          Tag = 3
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
        object ButtonAvailabilityCancel: TButton
          Tag = 3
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
        object ButtonAvailabilityRefresh: TButton
          Tag = 3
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
      object GroupBoxAvailabilityEditor: TGroupBox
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
        Caption = 'Disponibilidade no estabelecimento'
        Enabled = False
        TabOrder = 1
        object LabelComboAvailabilityProduct: TLabel
          Left = 16
          Top = 28
          Width = 300
          Height = 17
          Caption = 'Produto'
          FocusControl = ComboAvailabilityProduct
        end
        object ComboAvailabilityProduct: TComboBox
          Left = 16
          Top = 48
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          Style = csDropDownList
          TabOrder = 0
        end
        object CheckAvailabilityAvailable: TCheckBox
          Left = 16
          Top = 84
          Width = 360
          Height = 19
          Caption = 'Dispon'#237'vel neste estabelecimento'
          TabOrder = 1
          Hint = 'Sem registro, o produto '#233' considerado dispon'#237'vel'
        end
        object CheckAvailabilityActive: TCheckBox
          Left = 16
          Top = 114
          Width = 360
          Height = 19
          Caption = 'Registro ativo'
          TabOrder = 2
        end
      end
      object ListViewAvailability: TListView
        Tag = 3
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
        Width = 320
      end
      item
        Caption = 'Dispon'#237'vel'
        Width = 90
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
  end
  object OpenDialogImage: TOpenDialog
    Filter = 'Imagens PNG ou JPEG|*.png;*.jpg;*.jpeg'
    Options = [ofHideReadOnly, ofFileMustExist, ofEnableSizing]
    Title = 'Selecionar imagem do produto'
    Left = 920
    Top = 16
  end
end
