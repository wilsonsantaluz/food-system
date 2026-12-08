object MenusFrame: TMenusFrame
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
      Title = 'Card'#225'pios e pre'#231'os'
      Description = 'Card'#225'pios por canal, itens, pre'#231'os com vig'#234'ncia e pr'#233'via do card'#225'pio resolvido pela API.'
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
        Caption = 'Novo card'#225'pio'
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
      object MetricMenus: TRhemCard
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
        TitleIcon = 'menus'
        Description = 'Card'#225'pios ativos'
        TitleStyle = tsMetric
        TabOrder = 0
      end
      object MetricItems: TRhemCard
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
        TitleIcon = 'list'
        Description = 'Itens nos card'#225'pios'
        TitleStyle = tsMetric
        TabOrder = 1
      end
      object MetricPrices: TRhemCard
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
        TitleIcon = 'currency'
        Description = 'Pre'#231'os cadastrados'
        TitleStyle = tsMetric
        TabOrder = 2
      end
      object MetricUnpriced: TRhemCard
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
        TitleIcon = 'alert'
        Description = 'Itens sem pre'#231'o vigente'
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
          'menus'
          'list'
          'currency'
          'bolt'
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
      ActiveCard = CardMenus
      BevelOuter = bvNone
      Caption = 'CardPanelMain'
      TabOrder = 3
      object CardMenus: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Card'#225'pios'
        CardIndex = 0
        TabOrder = 0
        object MenusBody: TRhemCard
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
          object MenuEditor: TRhemCard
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
            Title = 'Dados do card'#225'pio'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            TabOrder = 1
            object FieldMenuName: TRhemFormField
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
              Caption = 'Nome do card'#225'pio'
              Required = True
              TabOrder = 0
              object EditMenuName: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                MaxLength = 80
                TabOrder = 0
                TextHint = 'Card'#225'pio do sal'#227'o'
                OnChange = EditorChanged
              end
            end
            object FieldMenuChannel: TRhemFormField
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
              Caption = 'Canal'
              Required = True
              TabOrder = 1
              object ComboMenuChannel: TComboBox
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
                Items.Strings = (
                    'Sal'#227'o'
                    'Delivery')
                OnChange = EditorChanged
              end
            end
            object CheckMenuActive: TCheckBox
              Left = 0
              Top = 160
              Width = 300
              Height = 24
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Caption = 'Card'#225'pio ativo'
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -12
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              TabOrder = 2
              OnClick = EditorChanged
            end
            object MenuEditorActions: TRhemCard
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
              object ButtonMenuSave: TRhemButton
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
              object ButtonMenuCancel: TRhemButton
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
          object MenuList: TRhemCard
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
            object MenuToolbar: TRhemCard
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
              object SearchMenu: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar card'#225'pios...'
                TabOrder = 0
              end
              object StatusMenu: TRhemTabBar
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
              object ButtonMenuRefresh: TRhemButton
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
              object ButtonMenuExport: TRhemButton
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
              object ButtonMenuColumns: TRhemButton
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
              object ButtonMenuFilter: TRhemButton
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
            object PagerMenu: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridMenu: TRhemDataGrid
              Tag = 0
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 0
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchMenu
              Pagination = PagerMenu
              StatusTabs = StatusMenu
              RowActions = PopupMenuActions
              MultiSelect = False
              EmptyTitle = 'Nenhum card'#225'pio encontrado'
              EmptyDescription = 'Crie card'#225'pios por canal (sal'#227'o ou delivery).'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              OnGetCellText = GridLookupText
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Card'#225'pio'
                  Width = 260
                  FieldName = 'name'
                end
                item
                  Position = 1
                  Text = 'Canal'
                  Width = 120
                  FieldName = 'channel'
                end
                item
                  Alignment = taRightJustify
                  Position = 2
                  Text = 'Itens'
                  Width = 90
                  FieldName = 'item_count'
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
      object CardItems: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Itens'
        CardIndex = 1
        TabOrder = 1
        object ItemsBody: TRhemCard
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
          object ItemEditor: TRhemCard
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
            Title = 'Item do card'#225'pio'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            TabOrder = 1
            object ItemEditorActions: TRhemCard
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
              object ButtonItemSave: TRhemButton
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
              object ButtonItemCancel: TRhemButton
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
            object FieldItemMenu: TRhemFormField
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
              Caption = 'Card'#225'pio'
              Required = True
              TabOrder = 0
              object ComboItemMenu: TComboBox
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
            object FieldItemProduct: TRhemFormField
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
              Caption = 'Produto'
              Required = True
              TabOrder = 1
              object ComboItemProduct: TComboBox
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
            object FieldItemPosition: TRhemFormField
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
              Caption = 'Ordem no card'#225'pio'
              TabOrder = 2
              object EditItemPosition: TEdit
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
            object CheckItemAvailable: TCheckBox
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
              Caption = 'Dispon'#237'vel no card'#225'pio'
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -12
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              TabOrder = 3
              OnClick = EditorChanged
            end
            object CheckItemActive: TCheckBox
              Left = 0
              Top = 280
              Width = 300
              Height = 24
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Caption = 'Item ativo'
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
          object ItemList: TRhemCard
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
            object ItemToolbar: TRhemCard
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
              object SearchItem: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar itens...'
                TabOrder = 0
              end
              object StatusItem: TRhemTabBar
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
              object ButtonItemRefresh: TRhemButton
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
              object ButtonItemExport: TRhemButton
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
              object ButtonItemColumns: TRhemButton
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
              object ButtonItemFilter: TRhemButton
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
            object PagerItem: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridItem: TRhemDataGrid
              Tag = 1
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 0
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchItem
              Pagination = PagerItem
              StatusTabs = StatusItem
              RowActions = PopupItemActions
              MultiSelect = True
              EmptyTitle = 'Nenhum item no card'#225'pio'
              EmptyDescription = 'Adicione produtos ativos aos card'#225'pios.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              OnGetCellText = GridLookupText
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Produto'
                  Width = 260
                  FieldName = 'product_id'
                end
                item
                  Position = 1
                  Text = 'Card'#225'pio'
                  Width = 180
                  FieldName = 'menu_id'
                end
                item
                  Alignment = taRightJustify
                  Position = 2
                  Text = 'Ordem'
                  Width = 80
                  FieldName = 'position'
                  Kind = ckNumber
                end
                item
                  Position = 3
                  Text = 'Disponibilidade'
                  Width = 140
                  FieldName = 'available'
                  Kind = ckStatus
                  TrueText = 'Dispon'#237'vel'
                  FalseText = 'Indispon'#237'vel'
                  PillStyle = True
                end
                item
                  Position = 4
                  Text = 'Situa'#231#227'o'
                  Width = 110
                  FieldName = 'active'
                  Kind = ckStatus
                end
                item
                  Position = 5
                  Width = 52
                  Kind = ckActions
                end>
            end
          end
        end
      end
      object CardPrices: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Pre'#231'os'
        CardIndex = 2
        TabOrder = 2
        object PricesBody: TRhemCard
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
          object PriceEditor: TRhemCard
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
            Title = 'Pre'#231'o com vig'#234'ncia'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            Visible = False
            TabOrder = 1
            object PriceRightColumn: TRhemCard
              Left = 0
              Top = 64
              Width = 250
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
              TabOrder = 0
              object PriceFromRow: TRhemCard
                Left = 20
                Top = 0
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
                TabOrder = 0
                object FieldPriceFromDate: TRhemFormField
                  Left = 0
                  Top = 0
                  Width = 140
                  Height = 58
                  Align = alLeft
                  Caption = 'In'#237'cio da vig'#234'ncia'
                  Required = True
                  TabOrder = 0
                  object DateTimePriceFromDate: TDateTimePicker
                    Left = 0
                    Top = 27
                    Width = 150
                    Height = 25
                    Date = 46000.000000000000000000
                    Time = 46000.000000000000000000
                    Kind = dtkDate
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
                object FieldPriceFromTime: TRhemFormField
                  Left = 0
                  Top = 0
                  Width = 300
                  Height = 58
                  Align = alClient
                  Caption = 'Hora'
                  TabOrder = 1
                  AlignWithMargins = True
                  Margins.Left = 12
                  Margins.Top = 0
                  Margins.Right = 0
                  Margins.Bottom = 0
                  object DateTimePriceFromTime: TDateTimePicker
                    Left = 0
                    Top = 27
                    Width = 150
                    Height = 25
                    Date = 46000.000000000000000000
                    Time = 46000.000000000000000000
                    Kind = dtkTime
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
              object CheckPriceHasEnd: TCheckBox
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
                Caption = 'Possui data de t'#233'rmino'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                TabOrder = 1
                OnClick = CheckPriceHasEndClick
              end
              object PriceUntilRow: TRhemCard
                Left = 20
                Top = 120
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
                TabOrder = 2
                object FieldPriceUntilDate: TRhemFormField
                  Left = 0
                  Top = 0
                  Width = 140
                  Height = 58
                  Align = alLeft
                  Caption = 'Fim da vig'#234'ncia'
                  TabOrder = 0
                  object DateTimePriceUntilDate: TDateTimePicker
                    Left = 0
                    Top = 27
                    Width = 150
                    Height = 25
                    Date = 46000.000000000000000000
                    Time = 46000.000000000000000000
                    Kind = dtkDate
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
                object FieldPriceUntilTime: TRhemFormField
                  Left = 0
                  Top = 0
                  Width = 300
                  Height = 58
                  Align = alClient
                  Caption = 'Hora'
                  TabOrder = 1
                  AlignWithMargins = True
                  Margins.Left = 12
                  Margins.Top = 0
                  Margins.Right = 0
                  Margins.Bottom = 0
                  object DateTimePriceUntilTime: TDateTimePicker
                    Left = 0
                    Top = 27
                    Width = 150
                    Height = 25
                    Date = 46000.000000000000000000
                    Time = 46000.000000000000000000
                    Kind = dtkTime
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
            end
            object PriceLeftColumn: TRhemCard
              Left = 0
              Top = 64
              Width = 260
              Height = 330
              Align = alClient
              Padding.Left = 0
              Padding.Top = 0
              Padding.Right = 0
              Padding.Bottom = 0
              Variant = cvTransparent
              TabOrder = 0
              object FieldPriceProduct: TRhemFormField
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
                object ComboPriceProduct: TComboBox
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
              object PriceValueRow: TRhemCard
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
                object FieldPriceChannel: TRhemFormField
                  Left = 0
                  Top = 0
                  Width = 120
                  Height = 58
                  Align = alLeft
                  Caption = 'Canal'
                  TabOrder = 0
                  object ComboPriceChannel: TComboBox
                    Left = 0
                    Top = 27
                    Width = 120
                    Height = 25
                    Style = csDropDownList
                    Font.Charset = DEFAULT_CHARSET
                    Font.Color = clWindowText
                    Font.Height = -12
                    Font.Name = 'Segoe UI'
                    Font.Style = []
                    ParentFont = False
                    TabOrder = 0
                    Items.Strings = (
                        'Sal'#227'o'
                        'Delivery')
                    OnChange = EditorChanged
                  end
                end
                object FieldPriceAmount: TRhemFormField
                  Left = 0
                  Top = 0
                  Width = 300
                  Height = 58
                  Align = alClient
                  Caption = 'Valor (R$)'
                  Required = True
                  TabOrder = 1
                  AlignWithMargins = True
                  Margins.Left = 12
                  Margins.Top = 0
                  Margins.Right = 0
                  Margins.Bottom = 0
                  object EditPriceAmount: TEdit
                    Left = 12
                    Top = 31
                    Width = 120
                    Height = 21
                    MaxLength = 14
                    TabOrder = 0
                    TextHint = '12,50'
                    OnChange = EditorChanged
                  end
                end
              end
              object CheckPriceActive: TCheckBox
                Left = 0
                Top = 160
                Width = 300
                Height = 24
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 8
                Caption = 'Pre'#231'o ativo'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                TabOrder = 2
                OnClick = EditorChanged
              end
            end
            object PriceEditorActions: TRhemCard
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
              object ButtonPriceSave: TRhemButton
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
              object ButtonPriceCancel: TRhemButton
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
          object PriceList: TRhemCard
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
            object PriceToolbar: TRhemCard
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
              object SearchPrice: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar pre'#231'os...'
                TabOrder = 0
              end
              object StatusPrice: TRhemTabBar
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
              object ButtonPriceRefresh: TRhemButton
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
              object ButtonPriceExport: TRhemButton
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
              object ButtonPriceColumns: TRhemButton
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
              object ButtonPriceFilter: TRhemButton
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
            object PagerPrice: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridPrice: TRhemDataGrid
              Tag = 2
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 0
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchPrice
              Pagination = PagerPrice
              StatusTabs = StatusPrice
              RowActions = PopupPriceActions
              MultiSelect = True
              EmptyTitle = 'Nenhum pre'#231'o cadastrado'
              EmptyDescription = 'Sem pre'#231'o vigente o item aparece no card'#225'pio sem valor.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              OnGetCellText = GridLookupText
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Produto'
                  Width = 240
                  FieldName = 'product_id'
                end
                item
                  Position = 1
                  Text = 'Canal'
                  Width = 100
                  FieldName = 'channel'
                end
                item
                  Alignment = taRightJustify
                  Position = 2
                  Text = 'Valor'
                  Width = 110
                  FieldName = 'amount_cents'
                  Kind = ckMoney
                end
                item
                  Position = 3
                  Text = 'In'#237'cio'
                  Width = 140
                  FieldName = 'valid_from'
                  Kind = ckDateTime
                end
                item
                  Position = 4
                  Text = 'Fim'
                  Width = 140
                  FieldName = 'valid_until'
                  Kind = ckDateTime
                end
                item
                  Position = 5
                  Text = 'Situa'#231#227'o'
                  Width = 110
                  FieldName = 'active'
                  Kind = ckStatus
                end
                item
                  Position = 6
                  Width = 52
                  Kind = ckActions
                end>
            end
          end
        end
      end
      object CardPreview: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Pr'#233'via do card'#225'pio'
        CardIndex = 3
        TabOrder = 3
        object PreviewBody: TRhemCard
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
          object PreviewList: TRhemCard
            Left = 0
            Top = 16
            Width = 1072
            Height = 454
            Align = alClient
            Padding.Left = 1
            Padding.Top = 0
            Padding.Right = 1
            Padding.Bottom = 1
            TabOrder = 0
            object PreviewToolbar: TRhemCard
              Left = 1
              Top = 0
              Width = 1070
              Height = 92
              Align = alTop
              Padding.Left = 16
              Padding.Top = 12
              Padding.Right = 16
              Padding.Bottom = 12
              Variant = cvTransparent
              TabOrder = 0
              object FieldPreviewChannel: TRhemFormField
                Left = 0
                Top = 0
                Width = 140
                Height = 58
                Align = alLeft
                Caption = 'Canal'
                TabOrder = 0
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                object ComboPreviewChannel: TComboBox
                  Left = 0
                  Top = 27
                  Width = 140
                  Height = 25
                  Style = csDropDownList
                  Font.Charset = DEFAULT_CHARSET
                  Font.Color = clWindowText
                  Font.Height = -12
                  Font.Name = 'Segoe UI'
                  Font.Style = []
                  ParentFont = False
                  TabOrder = 0
                  Items.Strings = (
                      'Sal'#227'o'
                      'Delivery')
                end
              end
              object FieldPreviewDate: TRhemFormField
                Left = 0
                Top = 0
                Width = 140
                Height = 58
                Align = alLeft
                Caption = 'Data'
                TabOrder = 1
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                object DateTimePreviewDate: TDateTimePicker
                  Left = 0
                  Top = 27
                  Width = 150
                  Height = 25
                  Date = 46000.000000000000000000
                  Time = 46000.000000000000000000
                  Kind = dtkDate
                  Font.Charset = DEFAULT_CHARSET
                  Font.Color = clWindowText
                  Font.Height = -12
                  Font.Name = 'Segoe UI'
                  Font.Style = []
                  ParentFont = False
                  TabOrder = 0
                end
              end
              object FieldPreviewTime: TRhemFormField
                Left = 0
                Top = 0
                Width = 120
                Height = 58
                Align = alLeft
                Caption = 'Hora'
                TabOrder = 2
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                object DateTimePreviewTime: TDateTimePicker
                  Left = 0
                  Top = 27
                  Width = 150
                  Height = 25
                  Date = 46000.000000000000000000
                  Time = 46000.000000000000000000
                  Kind = dtkTime
                  Font.Charset = DEFAULT_CHARSET
                  Font.Color = clWindowText
                  Font.Height = -12
                  Font.Name = 'Segoe UI'
                  Font.Style = []
                  ParentFont = False
                  TabOrder = 0
                end
              end
              object ButtonPreview: TRhemButton
                Left = 460
                Top = 34
                Width = 150
                Height = 36
                Align = alLeft
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 22
                Margins.Right = 12
                Margins.Bottom = 10
                Kind = bkPrimary
                IconName = 'search'
                Caption = 'Consultar'
                Hint = 'Resolver o card'#225'pio na data e hora informadas pela API'
                TabOrder = 3
                OnClick = ButtonPreviewClick
              end
              object SearchPreview: TRhemSearchBox
                Left = 700
                Top = 34
                Width = 240
                Height = 36
                Align = alClient
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 22
                Margins.Right = 12
                Margins.Bottom = 10
                TextHint = 'Filtrar itens da pr'#233'via...'
                TabOrder = 4
              end
              object ButtonPreviewExport: TRhemButton
                Tag = 3
                Left = 1000
                Top = 34
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 22
                Margins.Right = 0
                Margins.Bottom = 10
                IconName = 'download'
                IconOnly = True
                Caption = 'Exportar CSV'
                Hint = 'Exportar a pr'#233'via em CSV'
                ShowHint = True
                TabOrder = 5
                OnClick = ButtonPreviewExportClick
              end
            end
            object PagerPreview: TRhemPagination
              Left = 1
              Top = 405
              Width = 1070
              Height = 48
              Align = alBottom
            end
            object GridPreview: TRhemDataGrid
              Left = 1
              Top = 92
              Width = 1070
              Height = 313
              Align = alClient
              Header.AutoSizeIndex = 2
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              KeyField = 'code'
              StatusField = ''
              SearchBox = SearchPreview
              Pagination = PagerPreview
              EmptyTitle = 'Consulte o card'#225'pio'
              EmptyDescription = 'Escolha canal, data e hora e clique em Consultar.'
              TabOrder = 1
              OnGetCellText = GridPreviewText
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Card'#225'pio'
                  Width = 170
                  FieldName = 'menu_name'
                end
                item
                  Position = 1
                  Text = 'C'#243'digo'
                  Width = 100
                  FieldName = 'code'
                end
                item
                  Position = 2
                  Text = 'Produto'
                  Width = 260
                  FieldName = 'description'
                end
                item
                  Position = 3
                  Text = 'Categoria'
                  Width = 150
                  FieldName = 'category'
                end
                item
                  Position = 4
                  Text = 'Unidade'
                  Width = 110
                  FieldName = 'unit'
                end
                item
                  Alignment = taRightJustify
                  Position = 5
                  Text = 'Pre'#231'o vigente'
                  Width = 140
                  FieldName = 'amount_cents'
                  Kind = ckMoney
                end>
            end
          end
        end
      end
      object CardZones: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Entrega'
        CardIndex = 4
        TabOrder = 4
        object ZonesBody: TRhemCard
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
          object ZoneEditor: TRhemCard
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
            Title = 'Regi'#227'o de entrega'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            TabOrder = 1
            object ZoneEditorActions: TRhemCard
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
              object ButtonZoneSave: TRhemButton
                Tag = 4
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
              object ButtonZoneCancel: TRhemButton
                Tag = 4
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
            object FieldZoneDescription: TRhemFormField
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
              Caption = 'Nome da regi'#227'o'
              Required = True
              TabOrder = 0
              object EditZoneDescription: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                MaxLength = 80
                TabOrder = 0
                OnChange = EditorChanged
              end
            end
            object FieldZoneFee: TRhemFormField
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
              Caption = 'Taxa de entrega (R$)'
              Required = True
              TabOrder = 1
              object EditZoneFee: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                MaxLength = 10
                TabOrder = 0
                OnChange = EditorChanged
              end
            end
            object FieldZoneMinutes: TRhemFormField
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
              Caption = 'Prazo estimado (minutos)'
              TabOrder = 2
              object EditZoneMinutes: TEdit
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
            object CheckZoneActive: TCheckBox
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
              Caption = 'Regi'#227'o ativa'
              TabOrder = 3
              OnClick = EditorChanged
            end
          end
          object ZoneList: TRhemCard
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
            object ZoneToolbar: TRhemCard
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
              object SearchZone: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar regi'#245'es...'
                TabOrder = 0
              end
              object StatusZone: TRhemTabBar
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
              object ButtonZoneRefresh: TRhemButton
                Tag = 4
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
              object ButtonZoneExport: TRhemButton
                Tag = 4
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
              object ButtonZoneColumns: TRhemButton
                Tag = 4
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
              object ButtonZoneFilter: TRhemButton
                Tag = 4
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
            object PagerZone: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridZone: TRhemDataGrid
              Tag = 4
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 0
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchZone
              Pagination = PagerZone
              StatusTabs = StatusZone
              RowActions = PopupZoneActions
              MultiSelect = True
              EmptyTitle = 'Nenhuma regi'#227'o de entrega'
              EmptyDescription = 'Cadastre ao menos uma para registrar pedidos de entrega.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Regi'#227'o'
                  Width = 260
                  FieldName = 'description'
                end
                item
                  Position = 1
                  Text = 'Taxa'
                  Width = 120
                  FieldName = 'fee_cents'
                  Kind = ckMoney
                end
                item
                  Position = 2
                  Text = 'Prazo (min)'
                  Width = 110
                  FieldName = 'estimated_minutes'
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
    end
  end
  object PopupMenuActions: TPopupMenu
    Left = 1000
    Top = 24
    object MenuMenuEdit: TMenuItem
      Tag = 0
      Caption = 'Editar card'#225'pio'
      OnClick = MenuEditClick
    end
    object MenuMenuDeactivate: TMenuItem
      Tag = 0
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuMenuActivate: TMenuItem
      Tag = 0
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
  end
  object PopupZoneActions: TPopupMenu
    Left = 1000
    Top = 216
    object MenuZoneEdit: TMenuItem
      Tag = 4
      Caption = 'Editar regi'#227'o'
      OnClick = MenuEditClick
    end
    object MenuZoneDeactivate: TMenuItem
      Tag = 4
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuZoneActivate: TMenuItem
      Tag = 4
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
  end
  object PopupItemActions: TPopupMenu
    Left = 1000
    Top = 88
    object MenuItemEdit: TMenuItem
      Tag = 1
      Caption = 'Editar item'
      OnClick = MenuEditClick
    end
    object MenuItemDeactivate: TMenuItem
      Tag = 1
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuItemActivate: TMenuItem
      Tag = 1
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
  end
  object PopupPriceActions: TPopupMenu
    Left = 1000
    Top = 152
    object MenuPriceEdit: TMenuItem
      Tag = 2
      Caption = 'Editar pre'#231'o'
      OnClick = MenuEditClick
    end
    object MenuPriceDeactivate: TMenuItem
      Tag = 2
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuPriceActivate: TMenuItem
      Tag = 2
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
  end
end
