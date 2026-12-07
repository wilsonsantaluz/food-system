object CatalogFrame: TCatalogFrame
  Left = 0
  Top = 0
  Width = 1120
  Height = 760
  TabOrder = 0
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 1120
    Height = 760
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 8
    Variant = cvPage
    TabOrder = 0
    object HeaderCard: TRhemCard
      Left = 24
      Top = 16
      Width = 1072
      Height = 64
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Cat'#225'logo'
      Description = 'Produtos, categorias e unidades compartilhados pela empresa; disponibilidade por estabelecimento.'
      Variant = cvTransparent
      TitleStyle = tsPage
      TitleInline = True
      TabOrder = 0
      object ButtonHeaderNew: TRhemButton
        Left = 900
        Top = 10
        Width = 172
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 10
        Margins.Right = 0
        Margins.Bottom = 10
        Kind = bkPrimary
        IconName = 'plus'
        Caption = 'Novo produto'
        Hint = 'Criar um novo registro na aba atual'
        TabOrder = 0
        OnClick = ButtonHeaderNewClick
      end
    end
    object MetricsRow: TRhemCard
      Left = 24
      Top = 80
      Width = 1072
      Height = 92
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 16
      Variant = cvTransparent
      TabOrder = 1
      object MetricProducts: TRhemCard
        Left = 0
        Top = 0
        Width = 232
        Height = 76
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 16
        Margins.Bottom = 0
        Title = #8212
        TitleIcon = 'catalog'
        Description = 'Produtos cadastrados'
        TitleStyle = tsMetric
        TabOrder = 0
      end
      object MetricActiveProducts: TRhemCard
        Left = 248
        Top = 0
        Width = 232
        Height = 76
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 16
        Margins.Bottom = 0
        Title = #8212
        TitleIcon = 'check'
        Description = 'Produtos ativos'
        TitleStyle = tsMetric
        TabOrder = 1
      end
      object MetricImages: TRhemCard
        Left = 496
        Top = 0
        Width = 232
        Height = 76
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 16
        Margins.Bottom = 0
        Title = #8212
        TitleIcon = 'image'
        Description = 'Produtos com imagem'
        TitleStyle = tsMetric
        TabOrder = 2
      end
      object MetricCategories: TRhemCard
        Left = 744
        Top = 0
        Width = 232
        Height = 76
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 16
        Margins.Bottom = 0
        Title = #8212
        TitleIcon = 'tag'
        Description = 'Categorias'
        TitleStyle = tsMetric
        TabOrder = 3
      end
    end
    object TabsMain: TRhemTabBar
      Left = 24
      Top = 192
      Width = 1072
      Height = 44
      Align = alTop
      TabIcons.Strings = (
          'catalog'
          'tag'
          'ruler'
          'store'
          'tag')
      CardPanel = CardPanelMain
      TabOrder = 2
      OnChange = TabsMainChange
    end
    object FooterBar: TRhemCard
      Left = 24
      Top = 724
      Width = 1072
      Height = 28
      Align = alBottom
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      TabOrder = 4
      object LabelMessage: TLabel
        Left = 0
        Top = 0
        Width = 1072
        Height = 28
        Align = alClient
        AutoSize = False
        Caption = 'Entre no sistema para consultar os cadastros.'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -11
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        EllipsisPosition = epEndEllipsis
        Layout = tlCenter
      end
    end
    object CardPanelMain: TCardPanel
      Left = 24
      Top = 236
      Width = 1072
      Height = 488
      Align = alClient
      ActiveCard = CardProducts
      BevelOuter = bvNone
      Caption = 'CardPanelMain'
      TabOrder = 3
      object CardProducts: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Produtos'
        CardIndex = 0
        TabOrder = 0
        object ProductsBody: TRhemCard
          Left = 0
          Top = 0
          Width = 1072
          Height = 470
          Align = alClient
          Padding.Left = 0
          Padding.Top = 16
          Padding.Right = 0
          Padding.Bottom = 0
          Variant = cvPage
          TabOrder = 0
          object ProductEditor: TRhemCard
            Left = 732
            Top = 16
            Width = 560
            Height = 454
            Align = alRight
            AlignWithMargins = True
            Margins.Left = 16
            Margins.Top = 0
            Margins.Right = 0
            Margins.Bottom = 0
            Padding.Left = 20
            Padding.Top = 20
            Padding.Right = 20
            Padding.Bottom = 16
            Title = 'Dados do produto'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            Visible = False
            TabOrder = 1
            object ProductImageColumn: TRhemCard
              Left = 346
              Top = 64
              Width = 194
              Height = 330
              Align = alRight
              AlignWithMargins = True
              Margins.Left = 16
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 0
              Padding.Left = 0
              Padding.Top = 0
              Padding.Right = 0
              Padding.Bottom = 0
              Variant = cvTransparent
              TabOrder = 1
              object LabelProductImage: TLabel
                Left = 0
                Top = 0
                Width = 214
                Height = 22
                Align = alTop
                AutoSize = False
                Caption = 'Imagem do produto'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = [fsBold]
                ParentFont = False
              end
              object PickerProduct: TRhemImagePicker
                Left = 0
                Top = 22
                Width = 214
                Height = 308
                Align = alClient
                TabOrder = 0
                OnImageSelected = PickerProductImageSelected
                OnRemove = PickerProductRemove
                OnValidationError = PickerProductValidationError
              end
            end
            object ProductFieldsColumn: TRhemCard
              Left = 20
              Top = 64
              Width = 330
              Height = 330
              Align = alClient
              Padding.Left = 0
              Padding.Top = 0
              Padding.Right = 0
              Padding.Bottom = 0
              Variant = cvTransparent
              TabOrder = 0
              object FieldProductDescription: TRhemFormField
                Left = 0
                Top = 0
                Width = 300
                Height = 58
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 12
                Caption = 'Descri'#231#227'o do produto'
                Required = True
                TabOrder = 0
                object EditProductDescription: TEdit
                  Left = 12
                  Top = 31
                  Width = 276
                  Height = 21
                  MaxLength = 120
                  TabOrder = 0
                  TextHint = 'Picanha na brasa'
                  OnChange = EditorChanged
                end
              end
              object ProductCodeRow: TRhemCard
                Left = 20
                Top = 80
                Width = 300
                Height = 58
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 12
                Padding.Left = 0
                Padding.Top = 0
                Padding.Right = 0
                Padding.Bottom = 0
                Variant = cvTransparent
                TabOrder = 1
                object FieldProductCode: TRhemFormField
                  Left = 0
                  Top = 0
                  Width = 150
                  Height = 58
                  Align = alLeft
                  Caption = 'C'#243'digo interno'
                  Required = True
                  TabOrder = 0
                  object EditProductCode: TEdit
                    Left = 12
                    Top = 31
                    Width = 126
                    Height = 21
                    MaxLength = 30
                    TabOrder = 0
                    TextHint = 'PRD-00032'
                    OnChange = EditorChanged
                  end
                end
                object FieldProductUnit: TRhemFormField
                  Left = 0
                  Top = 0
                  Width = 300
                  Height = 58
                  Align = alClient
                  Caption = 'Unidade de medida'
                  Required = True
                  TabOrder = 1
                  AlignWithMargins = True
                  Margins.Left = 12
                  Margins.Top = 0
                  Margins.Right = 0
                  Margins.Bottom = 0
                  object ComboProductUnit: TComboBox
                    Left = 0
                    Top = 27
                    Width = 300
                    Height = 25
                    Style = csDropDownList
                    Font.Charset = DEFAULT_CHARSET
                    Font.Color = clWindowText
                    Font.Height = -12
                    Font.Name = 'Segoe UI'
                    Font.Style = []
                    ParentFont = False
                    TabOrder = 0
                    OnChange = EditorChanged
                  end
                end
              end
              object FieldProductCategory: TRhemFormField
                Left = 0
                Top = 160
                Width = 300
                Height = 58
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 12
                Caption = 'Categoria'
                Required = True
                TabOrder = 2
                object ComboProductCategory: TComboBox
                  Left = 0
                  Top = 27
                  Width = 300
                  Height = 25
                  Style = csDropDownList
                  Font.Charset = DEFAULT_CHARSET
                  Font.Color = clWindowText
                  Font.Height = -12
                  Font.Name = 'Segoe UI'
                  Font.Style = []
                  ParentFont = False
                  TabOrder = 0
                  OnChange = EditorChanged
                end
              end
              object CheckProductActive: TCheckBox
                Left = 0
                Top = 240
                Width = 300
                Height = 24
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 8
                Caption = 'Produto ativo'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                TabOrder = 3
                OnClick = EditorChanged
              end
              object CheckProductPreparation: TCheckBox
                Left = 0
                Top = 272
                Width = 300
                Height = 24
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 8
                Caption = 'Exige preparo (produ'#231#227'o no setor)'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                TabOrder = 4
                OnClick = EditorChanged
              end
            end
            object ProductEditorActions: TRhemCard
              Left = 20
              Top = 400
              Width = 300
              Height = 40
              Align = alBottom
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 8
              Margins.Right = 0
              Margins.Bottom = 0
              Padding.Left = 12
              Padding.Top = 4
              Padding.Right = 12
              Padding.Bottom = 4
              Variant = cvSubtle
              TabOrder = 90
              object ButtonProductSave: TRhemButton
                Tag = 0
                Left = 180
                Top = 0
                Width = 120
                Height = 40
                Align = alRight
                Kind = bkPrimary
                IconName = 'save'
                Caption = 'Salvar'
                Enabled = False
                Hint = 'Gravar as altera'#231#245'es na API (Ctrl+S)'
                TabOrder = 1
                OnClick = ButtonSaveClick
              end
              object ButtonProductCancel: TRhemButton
                Tag = 0
                Left = 56
                Top = 0
                Width = 116
                Height = 40
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Kind = bkSecondary
                IconName = 'x'
                Caption = 'Cancelar'
                Enabled = False
                Hint = 'Descartar as altera'#231#245'es do editor'
                TabOrder = 0
                OnClick = ButtonCancelClick
              end
            end
          end
          object ProductList: TRhemCard
            Left = 0
            Top = 16
            Width = 716
            Height = 454
            Align = alClient
            Padding.Left = 1
            Padding.Top = 0
            Padding.Right = 1
            Padding.Bottom = 1
            TabOrder = 0
            object ProductToolbar: TRhemCard
              Left = 1
              Top = 0
              Width = 714
              Height = 64
              Align = alTop
              Padding.Left = 16
              Padding.Top = 14
              Padding.Right = 16
              Padding.Bottom = 14
              Variant = cvTransparent
              TabOrder = 0
              object SearchProduct: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar produtos...'
                TabOrder = 0
              end
              object StatusProduct: TRhemTabBar
                Left = 0
                Top = 14
                Width = 214
                Height = 36
                Align = alLeft
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Tabs.Strings = (
                    'Todos'
                    'Ativos'
                    'Inativos')
                Style = tsSegmented
                TabOrder = 1
              end
              object ButtonProductRefresh: TRhemButton
                Tag = 0
                Left = 490
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'refresh'
                IconOnly = True
                Caption = 'Atualizar'
                Hint = 'Recarregar a lista da API'
                ShowHint = True
                OnClick = ButtonRefreshClick
              end
              object ButtonProductExport: TRhemButton
                Tag = 0
                Left = 446
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'download'
                IconOnly = True
                Caption = 'Exportar CSV'
                Hint = 'Exportar a lista filtrada em CSV'
                ShowHint = True
                OnClick = ButtonExportClick
              end
              object ButtonProductColumns: TRhemButton
                Tag = 0
                Left = 402
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'columns'
                IconOnly = True
                Caption = 'Configurar colunas'
                Hint = 'Mostrar ou ocultar colunas'
                ShowHint = True
                OnClick = ButtonColumnsClick
              end
              object ButtonProductFilter: TRhemButton
                Tag = 0
                Left = 358
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'filter'
                IconOnly = True
                Caption = 'Filtrar por coluna'
                Hint = 'Filtrar por coluna'
                ShowHint = True
                OnClick = ButtonFilterClick
              end
            end
            object PagerProduct: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridProduct: TRhemDataGrid
              Tag = 0
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 2
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchProduct
              Pagination = PagerProduct
              StatusTabs = StatusProduct
              RowActions = PopupProductActions
              MultiSelect = True
              EmptyTitle = 'Nenhum produto encontrado'
              EmptyDescription = 'Cadastre produtos com foto para usar nos card'#225'pios.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              OnGetCellText = GridLookupText
              OnGetCellImage = GridProductImage
              Header.Columns = <
                item
                  Position = 0
                  Width = 44
                  Kind = ckSelect
                end
                item
                  Position = 1
                  Width = 60
                  Kind = ckImage
                end
                item
                  Position = 2
                  Text = 'Produto'
                  Width = 260
                  FieldName = 'description'
                  Kind = ckTwoLine
                  SecondaryField = 'code'
                  MinWidth = 190
                end
                item
                  Position = 3
                  Text = 'Categoria'
                  Width = 150
                  FieldName = 'category_id'
                end
                item
                  Position = 4
                  Text = 'Unidade'
                  Width = 120
                  FieldName = 'unit_id'
                end
                item
                  Position = 5
                  Text = 'Preparo'
                  Width = 90
                  FieldName = 'requires_preparation'
                end
                item
                  Position = 6
                  Text = 'Situa'#231#227'o'
                  Width = 110
                  FieldName = 'active'
                  Kind = ckStatus
                end
                item
                  Position = 7
                  Width = 52
                  Kind = ckActions
                end>
            end
          end
        end
      end
      object CardCategories: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Categorias'
        CardIndex = 1
        TabOrder = 1
        object CategoriesBody: TRhemCard
          Left = 0
          Top = 0
          Width = 1072
          Height = 470
          Align = alClient
          Padding.Left = 0
          Padding.Top = 16
          Padding.Right = 0
          Padding.Bottom = 0
          Variant = cvPage
          TabOrder = 0
          object CategoryEditor: TRhemCard
            Left = 732
            Top = 16
            Width = 340
            Height = 454
            Align = alRight
            AlignWithMargins = True
            Margins.Left = 16
            Margins.Top = 0
            Margins.Right = 0
            Margins.Bottom = 0
            Padding.Left = 20
            Padding.Top = 20
            Padding.Right = 20
            Padding.Bottom = 16
            Title = 'Dados da categoria'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            TabOrder = 1
            object FieldCategoryName: TRhemFormField
              Left = 0
              Top = 0
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 12
              Caption = 'Nome da categoria'
              Required = True
              TabOrder = 0
              object EditCategoryName: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                MaxLength = 80
                TabOrder = 0
                TextHint = 'Bebidas, Sobremesas...'
                OnChange = EditorChanged
              end
            end
            object FieldCategoryPosition: TRhemFormField
              Left = 0
              Top = 80
              Width = 300
              Height = 78
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 12
              Caption = 'Ordem de exibi'#231#227'o'
              Description = 'Ordem das categorias no card'#225'pio.'
              TabOrder = 1
              object EditCategoryPosition: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                MaxLength = 4
                NumbersOnly = True
                TabOrder = 0
                OnChange = EditorChanged
              end
            end
            object CheckCategoryActive: TCheckBox
              Left = 0
              Top = 170
              Width = 300
              Height = 24
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Caption = 'Categoria ativa'
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -12
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              TabOrder = 2
              OnClick = EditorChanged
            end
            object CategoryEditorActions: TRhemCard
              Left = 20
              Top = 400
              Width = 300
              Height = 40
              Align = alBottom
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 8
              Margins.Right = 0
              Margins.Bottom = 0
              Padding.Left = 12
              Padding.Top = 4
              Padding.Right = 12
              Padding.Bottom = 4
              Variant = cvSubtle
              TabOrder = 90
              object ButtonCategorySave: TRhemButton
                Tag = 1
                Left = 180
                Top = 0
                Width = 120
                Height = 40
                Align = alRight
                Kind = bkPrimary
                IconName = 'save'
                Caption = 'Salvar'
                Enabled = False
                Hint = 'Gravar as altera'#231#245'es na API (Ctrl+S)'
                TabOrder = 1
                OnClick = ButtonSaveClick
              end
              object ButtonCategoryCancel: TRhemButton
                Tag = 1
                Left = 56
                Top = 0
                Width = 116
                Height = 40
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Kind = bkSecondary
                IconName = 'x'
                Caption = 'Cancelar'
                Enabled = False
                Hint = 'Descartar as altera'#231#245'es do editor'
                TabOrder = 0
                OnClick = ButtonCancelClick
              end
            end
          end
          object CategoryList: TRhemCard
            Left = 0
            Top = 16
            Width = 716
            Height = 454
            Align = alClient
            Padding.Left = 1
            Padding.Top = 0
            Padding.Right = 1
            Padding.Bottom = 1
            TabOrder = 0
            object CategoryToolbar: TRhemCard
              Left = 1
              Top = 0
              Width = 714
              Height = 64
              Align = alTop
              Padding.Left = 16
              Padding.Top = 14
              Padding.Right = 16
              Padding.Bottom = 14
              Variant = cvTransparent
              TabOrder = 0
              object SearchCategory: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar categorias...'
                TabOrder = 0
              end
              object StatusCategory: TRhemTabBar
                Left = 0
                Top = 14
                Width = 214
                Height = 36
                Align = alLeft
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Tabs.Strings = (
                    'Todos'
                    'Ativos'
                    'Inativos')
                Style = tsSegmented
                TabOrder = 1
              end
              object ButtonCategoryRefresh: TRhemButton
                Tag = 1
                Left = 490
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'refresh'
                IconOnly = True
                Caption = 'Atualizar'
                Hint = 'Recarregar a lista da API'
                ShowHint = True
                OnClick = ButtonRefreshClick
              end
              object ButtonCategoryExport: TRhemButton
                Tag = 1
                Left = 446
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'download'
                IconOnly = True
                Caption = 'Exportar CSV'
                Hint = 'Exportar a lista filtrada em CSV'
                ShowHint = True
                OnClick = ButtonExportClick
              end
              object ButtonCategoryColumns: TRhemButton
                Tag = 1
                Left = 402
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'columns'
                IconOnly = True
                Caption = 'Configurar colunas'
                Hint = 'Mostrar ou ocultar colunas'
                ShowHint = True
                OnClick = ButtonColumnsClick
              end
              object ButtonCategoryFilter: TRhemButton
                Tag = 1
                Left = 358
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'filter'
                IconOnly = True
                Caption = 'Filtrar por coluna'
                Hint = 'Filtrar por coluna'
                ShowHint = True
                OnClick = ButtonFilterClick
              end
            end
            object PagerCategory: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridCategory: TRhemDataGrid
              Tag = 1
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 0
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchCategory
              Pagination = PagerCategory
              StatusTabs = StatusCategory
              RowActions = PopupCategoryActions
              MultiSelect = False
              EmptyTitle = 'Nenhuma categoria encontrada'
              EmptyDescription = 'Categorias organizam os produtos no card'#225'pio.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Categoria'
                  Width = 260
                  FieldName = 'name'
                end
                item
                  Alignment = taRightJustify
                  Position = 1
                  Text = 'Produtos'
                  Width = 100
                  FieldName = 'product_count'
                  Kind = ckNumber
                end
                item
                  Alignment = taRightJustify
                  Position = 2
                  Text = 'Ordem'
                  Width = 90
                  FieldName = 'position'
                  Kind = ckNumber
                end
                item
                  Position = 3
                  Text = 'Situa'#231#227'o'
                  Width = 110
                  FieldName = 'active'
                  Kind = ckStatus
                end
                item
                  Position = 4
                  Width = 52
                  Kind = ckActions
                end>
            end
          end
        end
      end
      object CardUnits: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Unidades de medida'
        CardIndex = 2
        TabOrder = 2
        object UnitsBody: TRhemCard
          Left = 0
          Top = 0
          Width = 1072
          Height = 470
          Align = alClient
          Padding.Left = 0
          Padding.Top = 16
          Padding.Right = 0
          Padding.Bottom = 0
          Variant = cvPage
          TabOrder = 0
          object UnitEditor: TRhemCard
            Left = 732
            Top = 16
            Width = 340
            Height = 454
            Align = alRight
            AlignWithMargins = True
            Margins.Left = 16
            Margins.Top = 0
            Margins.Right = 0
            Margins.Bottom = 0
            Padding.Left = 20
            Padding.Top = 20
            Padding.Right = 20
            Padding.Bottom = 16
            Title = 'Dados da unidade'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            TabOrder = 1
            object FieldUnitCode: TRhemFormField
              Left = 0
              Top = 0
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 12
              Caption = 'C'#243'digo'
              Required = True
              TabOrder = 0
              object EditUnitCode: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                MaxLength = 10
                TabOrder = 0
                TextHint = 'UN, KG, POR'
                OnChange = EditorChanged
              end
            end
            object FieldUnitDescription: TRhemFormField
              Left = 0
              Top = 80
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 12
              Caption = 'Descri'#231#227'o'
              Required = True
              TabOrder = 1
              object EditUnitDescription: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                MaxLength = 60
                TabOrder = 0
                TextHint = 'Unidade, Quilograma...'
                OnChange = EditorChanged
              end
            end
            object CheckUnitActive: TCheckBox
              Left = 0
              Top = 170
              Width = 300
              Height = 24
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Caption = 'Unidade ativa'
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -12
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              TabOrder = 2
              OnClick = EditorChanged
            end
            object UnitEditorActions: TRhemCard
              Left = 20
              Top = 400
              Width = 300
              Height = 40
              Align = alBottom
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 8
              Margins.Right = 0
              Margins.Bottom = 0
              Padding.Left = 12
              Padding.Top = 4
              Padding.Right = 12
              Padding.Bottom = 4
              Variant = cvSubtle
              TabOrder = 90
              object ButtonUnitSave: TRhemButton
                Tag = 2
                Left = 180
                Top = 0
                Width = 120
                Height = 40
                Align = alRight
                Kind = bkPrimary
                IconName = 'save'
                Caption = 'Salvar'
                Enabled = False
                Hint = 'Gravar as altera'#231#245'es na API (Ctrl+S)'
                TabOrder = 1
                OnClick = ButtonSaveClick
              end
              object ButtonUnitCancel: TRhemButton
                Tag = 2
                Left = 56
                Top = 0
                Width = 116
                Height = 40
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Kind = bkSecondary
                IconName = 'x'
                Caption = 'Cancelar'
                Enabled = False
                Hint = 'Descartar as altera'#231#245'es do editor'
                TabOrder = 0
                OnClick = ButtonCancelClick
              end
            end
          end
          object UnitList: TRhemCard
            Left = 0
            Top = 16
            Width = 716
            Height = 454
            Align = alClient
            Padding.Left = 1
            Padding.Top = 0
            Padding.Right = 1
            Padding.Bottom = 1
            TabOrder = 0
            object UnitToolbar: TRhemCard
              Left = 1
              Top = 0
              Width = 714
              Height = 64
              Align = alTop
              Padding.Left = 16
              Padding.Top = 14
              Padding.Right = 16
              Padding.Bottom = 14
              Variant = cvTransparent
              TabOrder = 0
              object SearchUnit: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar unidades...'
                TabOrder = 0
              end
              object StatusUnit: TRhemTabBar
                Left = 0
                Top = 14
                Width = 214
                Height = 36
                Align = alLeft
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Tabs.Strings = (
                    'Todos'
                    'Ativos'
                    'Inativos')
                Style = tsSegmented
                TabOrder = 1
              end
              object ButtonUnitRefresh: TRhemButton
                Tag = 2
                Left = 490
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'refresh'
                IconOnly = True
                Caption = 'Atualizar'
                Hint = 'Recarregar a lista da API'
                ShowHint = True
                OnClick = ButtonRefreshClick
              end
              object ButtonUnitExport: TRhemButton
                Tag = 2
                Left = 446
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'download'
                IconOnly = True
                Caption = 'Exportar CSV'
                Hint = 'Exportar a lista filtrada em CSV'
                ShowHint = True
                OnClick = ButtonExportClick
              end
              object ButtonUnitColumns: TRhemButton
                Tag = 2
                Left = 402
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'columns'
                IconOnly = True
                Caption = 'Configurar colunas'
                Hint = 'Mostrar ou ocultar colunas'
                ShowHint = True
                OnClick = ButtonColumnsClick
              end
              object ButtonUnitFilter: TRhemButton
                Tag = 2
                Left = 358
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'filter'
                IconOnly = True
                Caption = 'Filtrar por coluna'
                Hint = 'Filtrar por coluna'
                ShowHint = True
                OnClick = ButtonFilterClick
              end
            end
            object PagerUnit: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridUnit: TRhemDataGrid
              Tag = 2
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 1
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchUnit
              Pagination = PagerUnit
              StatusTabs = StatusUnit
              RowActions = PopupUnitActions
              MultiSelect = False
              EmptyTitle = 'Nenhuma unidade encontrada'
              EmptyDescription = 'Cadastre as unidades usadas nos produtos.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              Header.Columns = <
                item
                  Position = 0
                  Text = 'C'#243'digo'
                  Width = 120
                  FieldName = 'code'
                end
                item
                  Position = 1
                  Text = 'Descri'#231#227'o'
                  Width = 260
                  FieldName = 'description'
                end
                item
                  Position = 2
                  Text = 'Situa'#231#227'o'
                  Width = 110
                  FieldName = 'active'
                  Kind = ckStatus
                end
                item
                  Position = 3
                  Width = 52
                  Kind = ckActions
                end>
            end
          end
        end
      end
      object CardAvailability: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Disponibilidade'
        CardIndex = 3
        TabOrder = 3
        object AvailabilityBody: TRhemCard
          Left = 0
          Top = 0
          Width = 1072
          Height = 470
          Align = alClient
          Padding.Left = 0
          Padding.Top = 16
          Padding.Right = 0
          Padding.Bottom = 0
          Variant = cvPage
          TabOrder = 0
          object AvailabilityEditor: TRhemCard
            Left = 732
            Top = 16
            Width = 340
            Height = 454
            Align = alRight
            AlignWithMargins = True
            Margins.Left = 16
            Margins.Top = 0
            Margins.Right = 0
            Margins.Bottom = 0
            Padding.Left = 20
            Padding.Top = 20
            Padding.Right = 20
            Padding.Bottom = 16
            Title = 'Disponibilidade no estabelecimento'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            TabOrder = 1
            object FieldAvailabilityProduct: TRhemFormField
              Left = 0
              Top = 0
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 12
              Caption = 'Produto'
              Required = True
              TabOrder = 0
              object ComboAvailabilityProduct: TComboBox
                Left = 0
                Top = 27
                Width = 300
                Height = 25
                Style = csDropDownList
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                TabOrder = 0
                OnChange = EditorChanged
              end
            end
            object CheckAvailabilityAvailable: TCheckBox
              Left = 0
              Top = 80
              Width = 300
              Height = 24
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Caption = 'Dispon'#237'vel para venda neste estabelecimento'
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -12
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              TabOrder = 1
              OnClick = EditorChanged
            end
            object CheckAvailabilityActive: TCheckBox
              Left = 0
              Top = 120
              Width = 300
              Height = 24
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Caption = 'Registro ativo'
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -12
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              TabOrder = 2
              OnClick = EditorChanged
            end
            object AvailabilityEditorActions: TRhemCard
              Left = 20
              Top = 400
              Width = 300
              Height = 40
              Align = alBottom
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 8
              Margins.Right = 0
              Margins.Bottom = 0
              Padding.Left = 12
              Padding.Top = 4
              Padding.Right = 12
              Padding.Bottom = 4
              Variant = cvSubtle
              TabOrder = 90
              object ButtonAvailabilitySave: TRhemButton
                Tag = 3
                Left = 180
                Top = 0
                Width = 120
                Height = 40
                Align = alRight
                Kind = bkPrimary
                IconName = 'save'
                Caption = 'Salvar'
                Enabled = False
                Hint = 'Gravar as altera'#231#245'es na API (Ctrl+S)'
                TabOrder = 1
                OnClick = ButtonSaveClick
              end
              object ButtonAvailabilityCancel: TRhemButton
                Tag = 3
                Left = 56
                Top = 0
                Width = 116
                Height = 40
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Kind = bkSecondary
                IconName = 'x'
                Caption = 'Cancelar'
                Enabled = False
                Hint = 'Descartar as altera'#231#245'es do editor'
                TabOrder = 0
                OnClick = ButtonCancelClick
              end
            end
          end
          object AvailabilityList: TRhemCard
            Left = 0
            Top = 16
            Width = 716
            Height = 454
            Align = alClient
            Padding.Left = 1
            Padding.Top = 0
            Padding.Right = 1
            Padding.Bottom = 1
            TabOrder = 0
            object AvailabilityToolbar: TRhemCard
              Left = 1
              Top = 0
              Width = 714
              Height = 64
              Align = alTop
              Padding.Left = 16
              Padding.Top = 14
              Padding.Right = 16
              Padding.Bottom = 14
              Variant = cvTransparent
              TabOrder = 0
              object SearchAvailability: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar...'
                TabOrder = 0
              end
              object StatusAvailability: TRhemTabBar
                Left = 0
                Top = 14
                Width = 214
                Height = 36
                Align = alLeft
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Tabs.Strings = (
                    'Todos'
                    'Ativos'
                    'Inativos')
                Style = tsSegmented
                TabOrder = 1
              end
              object ButtonAvailabilityRefresh: TRhemButton
                Tag = 3
                Left = 490
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'refresh'
                IconOnly = True
                Caption = 'Atualizar'
                Hint = 'Recarregar a lista da API'
                ShowHint = True
                OnClick = ButtonRefreshClick
              end
              object ButtonAvailabilityExport: TRhemButton
                Tag = 3
                Left = 446
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'download'
                IconOnly = True
                Caption = 'Exportar CSV'
                Hint = 'Exportar a lista filtrada em CSV'
                ShowHint = True
                OnClick = ButtonExportClick
              end
              object ButtonAvailabilityColumns: TRhemButton
                Tag = 3
                Left = 402
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'columns'
                IconOnly = True
                Caption = 'Configurar colunas'
                Hint = 'Mostrar ou ocultar colunas'
                ShowHint = True
                OnClick = ButtonColumnsClick
              end
              object ButtonAvailabilityFilter: TRhemButton
                Tag = 3
                Left = 358
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'filter'
                IconOnly = True
                Caption = 'Filtrar por coluna'
                Hint = 'Filtrar por coluna'
                ShowHint = True
                OnClick = ButtonFilterClick
              end
            end
            object PagerAvailability: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridAvailability: TRhemDataGrid
              Tag = 3
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 0
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchAvailability
              Pagination = PagerAvailability
              StatusTabs = StatusAvailability
              RowActions = PopupAvailabilityActions
              MultiSelect = False
              EmptyTitle = 'Nenhuma regra de disponibilidade'
              EmptyDescription = 'Sem regra, o produto segue dispon'#237'vel conforme o cadastro.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              OnGetCellText = GridLookupText
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Produto'
                  Width = 280
                  FieldName = 'product_id'
                end
                item
                  Position = 1
                  Text = 'Disponibilidade'
                  Width = 150
                  FieldName = 'available'
                  Kind = ckStatus
                  TrueText = 'Dispon'#237'vel'
                  FalseText = 'Indispon'#237'vel'
                  PillStyle = True
                end
                item
                  Position = 2
                  Text = 'Situa'#231#227'o'
                  Width = 110
                  FieldName = 'active'
                  Kind = ckStatus
                end
                item
                  Position = 3
                  Width = 52
                  Kind = ckActions
                end>
            end
          end
        end
      end
      object CardOptions: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 488
        Caption = 'Complementos'
        CardIndex = 4
        TabOrder = 4
        inline OptionsEditor: TOptionsFrame
          Left = 0
          Top = 0
          Width = 1072
          Height = 488
          Align = alClient
          TabOrder = 0
        end
      end
    end
  end
  object PopupProductActions: TPopupMenu
    Left = 1000
    Top = 24
    object MenuProductEdit: TMenuItem
      Tag = 0
      Caption = 'Editar produto'
      OnClick = MenuEditClick
    end
    object MenuProductDeactivate: TMenuItem
      Tag = 0
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuProductActivate: TMenuItem
      Tag = 0
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
    object MenuProductDelete: TMenuItem
      Tag = 0
      Caption = 'Excluir definitivamente...'
      OnClick = MenuDeleteClick
    end
  end
  object PopupCategoryActions: TPopupMenu
    Left = 1000
    Top = 88
    object MenuCategoryEdit: TMenuItem
      Tag = 1
      Caption = 'Editar categoria'
      OnClick = MenuEditClick
    end
    object MenuCategoryDeactivate: TMenuItem
      Tag = 1
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuCategoryActivate: TMenuItem
      Tag = 1
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
    object MenuCategoryDelete: TMenuItem
      Tag = 1
      Caption = 'Excluir definitivamente...'
      OnClick = MenuDeleteClick
    end
  end
  object PopupUnitActions: TPopupMenu
    Left = 1000
    Top = 152
    object MenuUnitEdit: TMenuItem
      Tag = 2
      Caption = 'Editar unidade'
      OnClick = MenuEditClick
    end
    object MenuUnitDeactivate: TMenuItem
      Tag = 2
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuUnitActivate: TMenuItem
      Tag = 2
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
    object MenuUnitDelete: TMenuItem
      Tag = 2
      Caption = 'Excluir definitivamente...'
      OnClick = MenuDeleteClick
    end
  end
  object PopupAvailabilityActions: TPopupMenu
    Left = 1000
    Top = 216
    object MenuAvailabilityEdit: TMenuItem
      Tag = 3
      Caption = 'Editar disponibilidade'
      OnClick = MenuEditClick
    end
    object MenuAvailabilityDeactivate: TMenuItem
      Tag = 3
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuAvailabilityActivate: TMenuItem
      Tag = 3
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
    object MenuAvailabilityDelete: TMenuItem
      Tag = 3
      Caption = 'Excluir definitivamente...'
      OnClick = MenuDeleteClick
    end
  end
end
