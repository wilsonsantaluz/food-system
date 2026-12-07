object FloorFrame: TFloorFrame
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
      Title = 'Sal'#227'o e mesas'
      Description = 'Ambientes e mesas do estabelecimento selecionado (cadastro f'#237'sico, sem estados de atendimento).'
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
        Caption = 'Novo ambiente'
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
      object MetricRooms: TRhemCard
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
        TitleIcon = 'layers'
        Description = 'Ambientes cadastrados'
        TitleStyle = tsMetric
        TabOrder = 0
      end
      object MetricActiveRooms: TRhemCard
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
        Description = 'Ambientes ativos'
        TitleStyle = tsMetric
        TabOrder = 1
      end
      object MetricTables: TRhemCard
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
        TitleIcon = 'seat'
        Description = 'Mesas cadastradas'
        TitleStyle = tsMetric
        TabOrder = 2
      end
      object MetricSeats: TRhemCard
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
        TitleIcon = 'users'
        Description = 'Lugares em mesas ativas'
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
          'layers'
          'seat'
          'map'
          'tablet')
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
      ActiveCard = CardRooms
      BevelOuter = bvNone
      Caption = 'CardPanelMain'
      TabOrder = 3
      object CardRooms: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Ambientes'
        CardIndex = 0
        TabOrder = 0
        object RoomsBody: TRhemCard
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
          object RoomEditor: TRhemCard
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
            Title = 'Dados do ambiente'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            TabOrder = 1
            object FieldRoomName: TRhemFormField
              Left = 20
              Top = 64
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 12
              Caption = 'Nome do ambiente'
              Required = True
              TabOrder = 0
              object EditRoomName: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                MaxLength = 80
                TabOrder = 0
                TextHint = 'Sal'#227'o, Varanda, Mezanino'
                OnChange = EditorChanged
              end
            end
            object FieldRoomPosition: TRhemFormField
              Left = 20
              Top = 134
              Width = 300
              Height = 78
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 12
              Caption = 'Ordem de exibi'#231#227'o'
              Description = 'Menor n'#250'mero aparece primeiro no mapa e nas listas.'
              TabOrder = 1
              object EditRoomPosition: TEdit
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
            object CheckRoomActive: TCheckBox
              Left = 20
              Top = 224
              Width = 300
              Height = 24
              Align = alTop
              Caption = 'Ambiente ativo'
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -12
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              TabOrder = 2
              OnClick = EditorChanged
            end
            object RoomEditorActions: TRhemCard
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
              object ButtonRoomSave: TRhemButton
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
              object ButtonRoomCancel: TRhemButton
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
          object RoomList: TRhemCard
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
            object RoomToolbar: TRhemCard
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
              object SearchRoom: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar ambientes...'
                TabOrder = 0
              end
              object StatusRoom: TRhemTabBar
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
              object ButtonRoomRefresh: TRhemButton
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
              object ButtonRoomExport: TRhemButton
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
              object ButtonRoomColumns: TRhemButton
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
              object ButtonRoomFilter: TRhemButton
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
            object PagerRoom: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridRoom: TRhemDataGrid
              Tag = 0
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 0
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchRoom
              Pagination = PagerRoom
              StatusTabs = StatusRoom
              RowActions = PopupRoomActions
              MultiSelect = False
              EmptyTitle = 'Nenhum ambiente encontrado'
              EmptyDescription = 'Cadastre o primeiro ambiente (sal'#227'o, varanda, mezanino...).'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Ambiente'
                  Width = 300
                  FieldName = 'name'
                end
                item
                  Alignment = taRightJustify
                  Position = 1
                  Text = 'Mesas'
                  Width = 100
                  FieldName = 'table_count'
                  Kind = ckNumber
                end
                item
                  Alignment = taRightJustify
                  Position = 2
                  Text = 'Ordem'
                  Width = 100
                  FieldName = 'position'
                  Kind = ckNumber
                end
                item
                  Position = 3
                  Text = 'Situa'#231#227'o'
                  Width = 130
                  FieldName = 'active'
                  Kind = ckStatus
                end
                item
                  Position = 4
                  Width = 56
                  Kind = ckActions
                end>
            end
          end
        end
      end
      object CardTables: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Mesas'
        CardIndex = 1
        TabOrder = 1
        object TablesBody: TRhemCard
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
          object TableEditor: TRhemCard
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
            Title = 'Dados da mesa'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            TabOrder = 1
            object TableEditorActions: TRhemCard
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
              object ButtonTableSave: TRhemButton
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
              object ButtonTableCancel: TRhemButton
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
            object FieldTableRoom: TRhemFormField
              Left = 20
              Top = 64
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Caption = 'Ambiente'
              Required = True
              TabOrder = 0
              object ComboTableRoom: TComboBox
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
            object FieldTableIdentification: TRhemFormField
              Left = 20
              Top = 134
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Caption = 'Identifica'#231#227'o'
              Required = True
              TabOrder = 1
              object EditTableIdentification: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                MaxLength = 20
                TabOrder = 0
                TextHint = 'M01'
                OnChange = EditorChanged
              end
            end
            object TableCodeCard: TRhemCard
              Left = 20
              Top = 204
              Width = 300
              Height = 62
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Padding.Left = 0
              Padding.Top = 0
              Padding.Right = 0
              Padding.Bottom = 0
              Variant = cvTransparent
              TabOrder = 2
              object LabelTableCodeCaption: TLabel
                Left = 0
                Top = 0
                Width = 140
                Height = 17
                Caption = 'C'#243'digo da mesa (igual '#224' identifica'#231#227'o)'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
              end
              object LabelTableCode: TLabel
                Left = 0
                Top = 22
                Width = 300
                Height = 28
                Caption = #8212
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -16
                Font.Name = 'Segoe UI'
                Font.Style = [fsBold]
                ParentFont = False
              end
            end
            object TableNumbersRow: TRhemCard
              Left = 20
              Top = 300
              Width = 300
              Height = 78
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Padding.Left = 0
              Padding.Top = 0
              Padding.Right = 0
              Padding.Bottom = 0
              Variant = cvTransparent
              TabOrder = 2
              object FieldTableCapacity: TRhemFormField
                Left = 0
                Top = 0
                Width = 140
                Height = 58
                Align = alLeft
                Caption = 'Lugares'
                TabOrder = 0
                object EditTableCapacity: TEdit
                  Left = 12
                  Top = 31
                  Width = 116
                  Height = 21
                  MaxLength = 3
                  NumbersOnly = True
                  TabOrder = 0
                  OnChange = EditorChanged
                end
              end
              object FieldTablePosition: TRhemFormField
                Left = 152
                Top = 0
                Width = 148
                Height = 58
                Align = alClient
                AlignWithMargins = True
                Margins.Left = 12
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                Caption = 'Ordem'
                TabOrder = 1
                object EditTablePosition: TEdit
                  Left = 12
                  Top = 31
                  Width = 124
                  Height = 21
                  MaxLength = 4
                  NumbersOnly = True
                  TabOrder = 0
                  OnChange = EditorChanged
                end
              end
            end
            object CheckTableActive: TCheckBox
              Left = 20
              Top = 384
              Width = 300
              Height = 24
              Align = alTop
              Caption = 'Mesa ativa'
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
          object TableList: TRhemCard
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
            object TableToolbar: TRhemCard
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
              object SearchTable: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar mesas...'
                TabOrder = 0
              end
              object StatusTable: TRhemTabBar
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
              object ButtonTableRefresh: TRhemButton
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
              object ButtonTableExport: TRhemButton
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
              object ButtonTableColumns: TRhemButton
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
              object ButtonTableFilter: TRhemButton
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
            object PagerTable: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridTable: TRhemDataGrid
              Tag = 1
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 2
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchTable
              Pagination = PagerTable
              StatusTabs = StatusTable
              RowActions = PopupTableActions
              MultiSelect = True
              EmptyTitle = 'Nenhuma mesa encontrada'
              EmptyDescription = 'Cadastre as mesas de cada ambiente.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              OnGetCellText = GridTableGetCellText
              Header.Columns = <
                item
                  Position = 0
                  Width = 48
                  Kind = ckSelect
                end
                item
                  Position = 1
                  Text = 'Mesa'
                  Width = 100
                  FieldName = 'identification'
                end
                item
                  Position = 2
                  Text = 'Ambiente'
                  Width = 220
                  FieldName = 'room_id'
                end
                item
                  Alignment = taRightJustify
                  Position = 3
                  Text = 'Lugares'
                  Width = 84
                  FieldName = 'capacity'
                  Kind = ckNumber
                end
                item
                  Alignment = taRightJustify
                  Position = 4
                  Text = 'Ordem'
                  Width = 76
                  FieldName = 'position'
                  Kind = ckNumber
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
      object CardMap: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Mapa do sal'#227'o'
        CardIndex = 2
        TabOrder = 2
        object MapBody: TRhemCard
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
          object MapToolbar: TRhemCard
            Left = 0
            Top = 16
            Width = 1072
            Height = 60
            Align = alTop
            Padding.Left = 0
            Padding.Top = 4
            Padding.Right = 0
            Padding.Bottom = 12
            Title = 'Mapa do sal'#227'o'
            TitleIcon = 'map'
            TitleInline = True
            Description = 'Organiza'#231#227'o f'#237'sica cadastrada. N'#227'o mostra ocupa'#231#227'o: o atendimento ainda n'#227'o existe.'
            Variant = cvTransparent
            TabOrder = 0
            object ButtonMapRefresh: TRhemButton
              Left = 952
              Top = 4
              Width = 120
              Height = 36
              Align = alRight
              IconName = 'refresh'
              Caption = 'Atualizar'
              Hint = 'Recarregar ambientes e mesas da API'
              ShowHint = True
              TabOrder = 0
              OnClick = ButtonMapRefreshClick
            end
          end
          object ScrollBoxMap: TScrollBox
            Left = 0
            Top = 76
            Width = 1072
            Height = 394
            VertScrollBar.Tracking = True
            Align = alClient
            BorderStyle = bsNone
            StyleElements = [seBorder]
            TabOrder = 1
          end
        end
      end
      object CardTerminals: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Terminais'
        CardIndex = 3
        TabOrder = 3
        object TerminalsBody: TRhemCard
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
          object TerminalEditor: TRhemCard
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
            Title = 'Dados do terminal'
            Description = 'Tablet da filial. Sem mesa fixa, o gar'#231'om inicia o atendimento.'
            Enabled = False
            TabOrder = 1
            object FieldTerminalName: TRhemFormField
              Left = 20
              Top = 64
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 12
              Caption = 'Nome do terminal'
              Required = True
              TabOrder = 0
              object EditTerminalName: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                MaxLength = 60
                TabOrder = 0
                TextHint = 'Tablet mesa 01'
              end
            end
            object FieldTerminalTable: TRhemFormField
              Left = 20
              Top = 134
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 12
              Caption = 'Mesa fixa (opcional)'
              Description = 'Sem mesa, o gar'#231'om escolhe no tablet.'
              TabOrder = 1
              object ComboTerminalTable: TComboBox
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
              end
            end
            object CheckTerminalActive: TCheckBox
              Left = 20
              Top = 204
              Width = 300
              Height = 24
              Align = alTop
              Caption = 'Terminal ativo'
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -12
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              TabOrder = 2
            end
            object TerminalEditorActions: TRhemCard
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
              object ButtonTerminalSave: TRhemButton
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
              object ButtonTerminalCancel: TRhemButton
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
          object TerminalList: TRhemCard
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
            object TerminalToolbar: TRhemCard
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
              object SearchTerminal: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar terminal, apelido ou aparelho...'
                TabOrder = 0
              end
              object StatusTerminal: TRhemTabBar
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
              object ButtonTerminalRefresh: TRhemButton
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
                Hint = 'Recarregar a lista da API (pareamento e '#250'ltima comunica'#231#227'o)'
                ShowHint = True
                OnClick = ButtonRefreshClick
              end
              object ButtonTerminalExport: TRhemButton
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
              object ButtonTerminalColumns: TRhemButton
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
              object ButtonTerminalFilter: TRhemButton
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
                Hint = 'Filtrar por ambiente, mesa ou pareamento'
                ShowHint = True
                OnClick = ButtonFilterClick
              end
              object ButtonTerminalNetwork: TRhemButton
                Tag = 3
                Left = 180
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                Kind = bkGhost
                IconName = 'tablet'
                IconOnly = True
                Caption = 'Configurar dispositivos'
                Hint = 'QR Code inicial (HTTP /setup), Wi-Fi e impress'#227'o digital da CA; diagn'#243'stico do servidor'
                ShowHint = True
                OnClick = ButtonTerminalNetworkClick
              end
              object ButtonTerminalPanel: TRhemButton
                Tag = 3
                Left = 224
                Top = 14
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                Kind = bkGhost
                IconName = 'orders'
                IconOnly = True
                Caption = 'Painel p'#250'blico'
                Hint = 'Configurar a TV, os canais e o endere'#231'o do painel p'#250'blico'
                ShowHint = True
                OnClick = ButtonTerminalPanelClick
              end
            end
            object PairingCard: TRhemCard
              Left = 1
              Top = 293
              Width = 714
              Height = 84
              Align = alBottom
              AlignWithMargins = True
              Margins.Left = 16
              Margins.Top = 8
              Margins.Right = 16
              Margins.Bottom = 8
              Padding.Left = 16
              Padding.Top = 8
              Padding.Right = 16
              Padding.Bottom = 8
              Hint = 'Pareamento do terminal selecionado'
              Variant = cvSubtle
              TabOrder = 2
              object LabelPairingCode: TLabel
                Left = 16
                Top = 40
                Width = 140
                Height = 68
                Align = alLeft
                AutoSize = False
                Caption = #8212
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -21
                Font.Name = 'Segoe UI'
                Font.Style = [fsBold]
                ParentFont = False
                Layout = tlCenter
              end
              object PairingActions: TRhemCard
                Left = 444
                Top = 40
                Width = 238
                Height = 68
                Align = alRight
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
                TabOrder = 0
                object ButtonTerminalCode: TRhemButton
                  Tag = 3
                  Left = 108
                  Top = 12
                  Width = 130
                  Height = 36
                  Align = alRight
                  Kind = bkPrimary
                  IconName = 'key'
                  Caption = 'Gerar c'#243'digo'
                  Enabled = False
                  Hint = 'Gerar o c'#243'digo de pareamento (uso '#250'nico, 10 minutos)'
                  ShowHint = True
                  TabOrder = 1
                  OnClick = ButtonTerminalCodeClick
                end
                object ButtonTerminalRevoke: TRhemButton
                  Tag = 3
                  Left = 0
                  Top = 12
                  Width = 100
                  Height = 36
                  Align = alRight
                  AlignWithMargins = True
                  Margins.Left = 0
                  Margins.Top = 0
                  Margins.Right = 8
                  Margins.Bottom = 0
                  Kind = bkDangerGhost
                  IconName = 'ban'
                  Caption = 'Revogar'
                  Enabled = False
                  Hint = 'Revogar a credencial do aparelho: o tablet volta ao pareamento'
                  ShowHint = True
                  TabOrder = 0
                  OnClick = ButtonTerminalRevokeClick
                end
              end
              object LabelPairingInfo: TLabel
                Left = 196
                Top = 40
                Width = 202
                Height = 60
                Align = alClient
                AutoSize = False
                Caption = 'Selecione um terminal salvo.'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                Layout = tlCenter
                WordWrap = True
              end
            end
            object PagerTerminal: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridTerminal: TRhemDataGrid
              Tag = 3
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 1
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchTerminal
              Pagination = PagerTerminal
              StatusTabs = StatusTerminal
              RowActions = PopupTerminalActions
              MultiSelect = True
              EmptyTitle = 'Nenhum terminal cadastrado'
              EmptyDescription = 'Cadastre um tablet para cada mesa com autoatendimento.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              OnGetCellText = GridTerminalGetCellText
              Header.Columns = <
                item
                  Position = 0
                  Width = 48
                  Kind = ckSelect
                end
                item
                  Position = 1
                  Text = 'Terminal'
                  Width = 150
                  FieldName = 'name'
                end
                item
                  Position = 2
                  Text = 'Plataforma'
                  Width = 90
                  FieldName = 'device_platform'
                end
                item
                  Position = 3
                  Text = 'Modelo'
                  Width = 130
                  FieldName = 'device_model'
                end
                item
                  Position = 4
                  Text = 'Pareamento'
                  Width = 110
                  FieldName = 'status'
                end
                item
                  Position = 5
                  Text = #218'ltimo acesso'
                  Width = 140
                  FieldName = 'last_seen_at'
                end
                item
                  Position = 6
                  Text = 'Chamado'
                  Width = 170
                  FieldName = 'service_call'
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
    end
  end
  object PopupRoomActions: TPopupMenu
    Left = 1000
    Top = 24
    Images = MenuImages
    object MenuRoomEdit: TMenuItem
      Tag = 0
      Caption = 'Editar ambiente'
      ImageName = 'edit'
      OnClick = MenuEditClick
    end
    object MenuRoomDeactivate: TMenuItem
      Tag = 0
      Caption = 'Inativar selecionados'
      ImageName = 'ban'
      OnClick = MenuDeactivateClick
    end
    object MenuRoomActivate: TMenuItem
      Tag = 0
      Caption = 'Ativar selecionados'
      ImageName = 'check'
      OnClick = MenuActivateClick
    end
    object MenuRoomDelete: TMenuItem
      Tag = 0
      Caption = 'Excluir definitivamente...'
      ImageName = 'trash'
      OnClick = MenuDeleteClick
    end
  end
  object PopupTableActions: TPopupMenu
    Left = 1000
    Top = 88
    Images = MenuImages
    object MenuTableEdit: TMenuItem
      Tag = 1
      Caption = 'Editar mesa'
      ImageName = 'edit'
      OnClick = MenuEditClick
    end
    object MenuTableDeactivate: TMenuItem
      Tag = 1
      Caption = 'Inativar selecionados'
      ImageName = 'ban'
      OnClick = MenuDeactivateClick
    end
    object MenuTableActivate: TMenuItem
      Tag = 1
      Caption = 'Ativar selecionados'
      ImageName = 'check'
      OnClick = MenuActivateClick
    end
    object MenuTableDelete: TMenuItem
      Tag = 1
      Caption = 'Excluir definitivamente...'
      ImageName = 'trash'
      OnClick = MenuDeleteClick
    end
  end
  object MenuImages: TVirtualImageList
    Left = 1120
    Top = 152
    Width = 16
    Height = 16
    AutoFill = True
  end
  object PopupTerminalActions: TPopupMenu
    Left = 1000
    Top = 152
    Images = MenuImages
    object MenuTerminalEdit: TMenuItem
      Tag = 3
      Caption = 'Editar terminal'
      ImageName = 'edit'
      Hint = 'Editar nome e situa'#231#227'o do terminal'
      OnClick = MenuEditClick
    end
    object MenuTerminalCode: TMenuItem
      Tag = 3
      Caption = 'Parear / gerar c'#243'digo'
      ImageName = 'key'
      Hint = 'Gerar c'#243'digo de uso '#250'nico para vincular o aparelho'
      OnClick = ButtonTerminalCodeClick
    end
    object MenuTerminalRevoke: TMenuItem
      Tag = 3
      Caption = 'Revogar credencial'
      ImageName = 'ban'
      Hint = 'Desvincular o aparelho; o tablet volta ao pareamento'
      OnClick = ButtonTerminalRevokeClick
    end
    object MenuTerminalDeactivate: TMenuItem
      Tag = 3
      Caption = 'Inativar selecionados'
      Hint = 'Desativar os terminais selecionados sem apagar o hist'#243'rico'
      ImageName = 'ban'
      OnClick = MenuDeactivateClick
    end
    object MenuTerminalActivate: TMenuItem
      Tag = 3
      Caption = 'Ativar selecionados'
      Hint = 'Reativar os terminais selecionados'
      ImageName = 'check'
      OnClick = MenuActivateClick
    end
    object MenuTerminalDelete: TMenuItem
      Tag = 3
      Caption = 'Excluir definitivamente...'
      Hint = 'Excluir somente terminais sem atendimento ou hist'#243'rico'
      ImageName = 'trash'
      OnClick = MenuTerminalDeleteClick
    end
    object MenuTerminalPanel: TMenuItem
      Tag = 3
      Caption = 'Configurar painel p'#250'blico'
      ImageName = 'orders'
      Hint = 'Nome, canais, tema, TV de exibi'#231#227'o e endere'#231'o do painel'
      OnClick = ButtonTerminalPanelClick
    end
  end
end
