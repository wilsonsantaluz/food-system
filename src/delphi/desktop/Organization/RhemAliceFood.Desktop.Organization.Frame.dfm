object OrganizationFrame: TOrganizationFrame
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
      Height = 72
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Organiza'#231#227'o'
      Description = 'Grupos econ'#244'micos, empresas e estabelecimentos vis'#237'veis para o seu usu'#225'rio.'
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
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 8
        Kind = bkPrimary
        IconName = 'plus'
        Caption = 'Novo grupo'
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
      object MetricGroups: TRhemCard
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
        Description = 'Grupos econ'#244'micos'
        TitleStyle = tsMetric
        TabOrder = 0
      end
      object MetricCompanies: TRhemCard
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
        TitleIcon = 'organization'
        Description = 'Empresas'
        TitleStyle = tsMetric
        TabOrder = 1
      end
      object MetricEstablishments: TRhemCard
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
        TitleIcon = 'store'
        Description = 'Estabelecimentos'
        TitleStyle = tsMetric
        TabOrder = 2
      end
      object MetricActiveEstablishments: TRhemCard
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
        TitleIcon = 'check'
        Description = 'Estabelecimentos ativos'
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
          'organization'
          'store'
          'shield')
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
      ActiveCard = CardGroups
      BevelOuter = bvNone
      Caption = 'CardPanelMain'
      TabOrder = 3
      object CardGroups: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Grupos econ'#244'micos'
        CardIndex = 0
        TabOrder = 0
        object GroupsBody: TRhemCard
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
          object GroupEditor: TRhemCard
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
            Title = 'Dados do grupo'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            TabOrder = 1
            object FieldGroupName: TRhemFormField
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
              Caption = 'Nome do grupo'
              Required = True
              TabOrder = 0
              object EditGroupName: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                MaxLength = 120
                TabOrder = 0
                TextHint = 'Grupo Sabor Brasil'
                OnChange = EditorChanged
              end
            end
            object CheckGroupActive: TCheckBox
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
              Caption = 'Grupo ativo'
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -12
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              TabOrder = 1
              OnClick = EditorChanged
            end
            object GroupEditorActions: TRhemCard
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
              object ButtonGroupSave: TRhemButton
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
              object ButtonGroupCancel: TRhemButton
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
          object GroupList: TRhemCard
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
            object GroupToolbar: TRhemCard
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
              object SearchGroup: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar grupos...'
                TabOrder = 0
              end
              object StatusGroup: TRhemTabBar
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
              object ButtonGroupRefresh: TRhemButton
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
              object ButtonGroupExport: TRhemButton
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
              object ButtonGroupColumns: TRhemButton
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
              object ButtonGroupFilter: TRhemButton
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
            object PagerGroup: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridGroup: TRhemDataGrid
              Tag = 0
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 0
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchGroup
              Pagination = PagerGroup
              StatusTabs = StatusGroup
              RowActions = PopupGroupActions
              MultiSelect = False
              EmptyTitle = 'Nenhum grupo encontrado'
              EmptyDescription = 'Grupos re'#250'nem empresas do mesmo dono.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Grupo econ'#244'mico'
                  Width = 280
                  FieldName = 'name'
                end
                item
                  Alignment = taRightJustify
                  Position = 1
                  Text = 'Empresas'
                  Width = 100
                  FieldName = 'company_count'
                  Kind = ckNumber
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
      object CardCompanies: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Empresas'
        CardIndex = 1
        TabOrder = 1
        object CompaniesBody: TRhemCard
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
          object CompanyEditor: TRhemCard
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
            Title = 'Dados da empresa'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            TabOrder = 1
            object FieldCompanyName: TRhemFormField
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
              Caption = 'Nome da empresa'
              Required = True
              TabOrder = 0
              object EditCompanyName: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                MaxLength = 120
                TabOrder = 0
                TextHint = 'Restaurante Sabor da Casa'
                OnChange = EditorChanged
              end
            end
            object FieldCompanyGroup: TRhemFormField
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
              Caption = 'Grupo econ'#244'mico'
              Required = True
              Description = 'Definido na cria'#231#227'o; a empresa n'#227'o muda de grupo.'
              TabOrder = 1
              object ComboCompanyGroup: TComboBox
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
            object CheckCompanyActive: TCheckBox
              Left = 0
              Top = 180
              Width = 300
              Height = 24
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Caption = 'Empresa ativa'
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -12
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              TabOrder = 2
              OnClick = EditorChanged
            end
            object FieldCompanyLogo: TRhemFormField
              Left = 0
              Top = 290
              Width = 300
              Height = 118
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 0
              Caption = 'Logotipo (DANFE NFC-e)'
              TabOrder = 3
              object PickerCompanyLogo: TRhemImagePicker
                Left = 0
                Top = 22
                Width = 300
                Height = 96
                MaxSide = 600
                TabOrder = 0
                OnImageSelected = PickerCompanyLogoImageSelected
                OnRemove = PickerCompanyLogoRemove
                OnValidationError = PickerCompanyLogoValidationError
              end
            end
            object CompanyEditorActions: TRhemCard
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
              object ButtonCompanySave: TRhemButton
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
              object ButtonCompanyCancel: TRhemButton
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
          object CompanyList: TRhemCard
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
            object CompanyToolbar: TRhemCard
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
              object SearchCompany: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar empresas...'
                TabOrder = 0
              end
              object StatusCompany: TRhemTabBar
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
              object ButtonCompanyRefresh: TRhemButton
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
              object ButtonCompanyExport: TRhemButton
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
              object ButtonCompanyColumns: TRhemButton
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
              object ButtonCompanyFilter: TRhemButton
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
            object PagerCompany: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridCompany: TRhemDataGrid
              Tag = 1
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 0
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchCompany
              Pagination = PagerCompany
              StatusTabs = StatusCompany
              RowActions = PopupCompanyActions
              MultiSelect = False
              EmptyTitle = 'Nenhuma empresa encontrada'
              EmptyDescription = 'Cadastre a empresa e seus estabelecimentos.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              OnGetCellText = GridLookupText
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Empresa'
                  Width = 260
                  FieldName = 'name'
                end
                item
                  Position = 1
                  Text = 'Grupo'
                  Width = 200
                  FieldName = 'economic_group_id'
                end
                item
                  Alignment = taRightJustify
                  Position = 2
                  Text = 'Estabelecimentos'
                  Width = 130
                  FieldName = 'establishment_count'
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
      object CardEstablishments: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Estabelecimentos'
        CardIndex = 2
        TabOrder = 2
        object EstablishmentsBody: TRhemCard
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
          object EstablishmentEditor: TRhemCard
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
            Title = 'Dados do estabelecimento'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            TabOrder = 1
            object EstablishmentEditorActions: TRhemCard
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
              object ButtonEstablishmentSave: TRhemButton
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
              object ButtonEstablishmentCancel: TRhemButton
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
            object FieldEstablishmentName: TRhemFormField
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
              Caption = 'Nome do estabelecimento'
              Required = True
              TabOrder = 0
              object EditEstablishmentName: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                MaxLength = 120
                TabOrder = 0
                TextHint = 'Unidade Centro'
                OnChange = EditorChanged
              end
            end
            object FieldEstablishmentCompany: TRhemFormField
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
              Caption = 'Empresa'
              Required = True
              TabOrder = 1
              object ComboEstablishmentCompany: TComboBox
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
            object FieldEstablishmentCnpj: TRhemFormField
              Left = 0
              Top = 160
              Width = 300
              Height = 78
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 12
              Caption = 'CNPJ'
              Description = 'Opcional.'
              TabOrder = 2
              object EditEstablishmentCnpj: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                MaxLength = 18
                TabOrder = 0
                TextHint = '00.000.000/0000-00'
                OnChange = EditorChanged
              end
            end
            object CheckEstablishmentActive: TCheckBox
              Left = 0
              Top = 260
              Width = 300
              Height = 24
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Caption = 'Estabelecimento ativo'
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -12
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              TabOrder = 3
              OnClick = EditorChanged
            end
          end
          object EstablishmentList: TRhemCard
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
            object EstablishmentToolbar: TRhemCard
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
              object SearchEstablishment: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar estabelecimentos...'
                TabOrder = 0
              end
              object StatusEstablishment: TRhemTabBar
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
              object ButtonEstablishmentRefresh: TRhemButton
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
              object ButtonEstablishmentExport: TRhemButton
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
              object ButtonEstablishmentColumns: TRhemButton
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
              object ButtonEstablishmentFilter: TRhemButton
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
            object PagerEstablishment: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridEstablishment: TRhemDataGrid
              Tag = 2
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 0
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchEstablishment
              Pagination = PagerEstablishment
              StatusTabs = StatusEstablishment
              RowActions = PopupEstablishmentActions
              MultiSelect = False
              EmptyTitle = 'Nenhum estabelecimento encontrado'
              EmptyDescription = 'Cada estabelecimento '#233' uma filial.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              OnGetCellText = GridLookupText
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Estabelecimento'
                  Width = 240
                  FieldName = 'name'
                end
                item
                  Position = 1
                  Text = 'Empresa'
                  Width = 220
                  FieldName = 'company_id'
                end
                item
                  Position = 2
                  Text = 'CNPJ'
                  Width = 160
                  FieldName = 'cnpj'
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
      object CardFiscal: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Fiscal (NFC-e)'
        CardIndex = 3
        TabOrder = 3
        object FiscalBody: TRhemCard
          Left = 0
          Top = 0
          Width = 1072
          Height = 470
          Align = alClient
          Padding.Left = 20
          Padding.Top = 16
          Padding.Right = 20
          Padding.Bottom = 16
          Title = 'Par'#226'metros fiscais da filial selecionada'
          Description = 'Emitente da NFC-e. A filial '#233' a escolhida no cabe'#231'alho. Certificado e CSC s'#227'o gravados cifrados.'
          TabOrder = 0
          object FiscalActions: TRhemCard
            Left = 20
            Top = 414
            Width = 1032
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
            TabOrder = 1
            object ButtonFiscalSave: TRhemButton
              Left = 864
              Top = 0
              Width = 160
              Height = 40
              Align = alRight
              AlignWithMargins = True
              Margins.Left = 8
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 0
              Kind = bkPrimary
              IconName = 'save'
              Caption = 'Salvar par'#226'metros'
              Enabled = False
              Hint = 'Gravar os par'#226'metros fiscais na API'
              TabOrder = 2
              OnClick = ButtonFiscalSaveClick
            end
            object ButtonCertificateSend: TRhemButton
              Left = 686
              Top = 0
              Width = 170
              Height = 40
              Align = alRight
              AlignWithMargins = True
              Margins.Left = 8
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 0
              Kind = bkSecondary
              IconName = 'shield'
              Caption = 'Enviar certificado'
              Enabled = False
              Hint = 'Validar e gravar o certificado A1 selecionado'
              TabOrder = 1
              OnClick = ButtonCertificateSendClick
            end
            object ButtonFiscalReload: TRhemButton
              Left = 548
              Top = 0
              Width = 130
              Height = 40
              Align = alRight
              AlignWithMargins = True
              Margins.Left = 8
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 0
              Kind = bkGhost
              IconName = 'refresh'
              Caption = 'Recarregar'
              Enabled = False
              Hint = 'Descartar altera'#231#245'es e ler da API'
              TabOrder = 0
              OnClick = ButtonFiscalReloadClick
            end
          end
          object ScrollFiscal: TScrollBox
            Left = 20
            Top = 76
            Width = 1032
            Height = 338
            Align = alClient
            BorderStyle = bsNone
            VertScrollBar.Tracking = True
            TabOrder = 0
            object LabelCertificate: TLabel
              AlignWithMargins = True
              Left = 0
              Top = 0
              Width = 1015
              Height = 20
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Align = alTop
              AutoSize = False
              Caption = 'Certificado: n'#227'o enviado.'
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -12
              Font.Name = 'Segoe UI'
              Font.Style = [fsBold]
              ParentFont = False
              Layout = tlCenter
            end
            object FlowFiscal: TFlowPanel
              Left = 0
              Top = 28
              Width = 1015
              Height = 600
              Align = alTop
              AutoSize = True
              BevelOuter = bvNone
              ParentBackground = True
              TabOrder = 0
              object FieldLegalName: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Raz'#227'o social'
                Required = True
                TabOrder = 0
                object EditLegalName: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 60
                  TabOrder = 0
                  TextHint = 'Empresa Exemplo Ltda'
                end
              end
              object FieldTradeName: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Nome fantasia'
                TabOrder = 1
                object EditTradeName: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 60
                  TabOrder = 0
                  TextHint = 'Sabor da Casa'
                end
              end
              object FieldStateRegistration: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Inscri'#231#227'o estadual'
                Required = True
                TabOrder = 2
                object EditStateRegistration: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 14
                  TabOrder = 0
                  TextHint = 'Somente n'#250'meros ou ISENTO'
                end
              end
              object FieldMunicipalRegistration: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Inscri'#231#227'o municipal'
                TabOrder = 3
                object EditMunicipalRegistration: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 15
                  TabOrder = 0
                end
              end
              object FieldTaxRegime: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Regime tribut'#225'rio (CRT)'
                Required = True
                TabOrder = 4
                object ComboTaxRegime: TComboBox
                  Left = 0
                  Top = 27
                  Width = 320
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
                    '1 - Simples Nacional'
                    '2 - Simples Nacional (excesso de sublimite)'
                    '3 - Regime normal'
                    '4 - MEI')
                end
              end
              object FieldZipCode: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'CEP'
                Required = True
                TabOrder = 5
                object EditZipCode: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 8
                  TabOrder = 0
                  TextHint = '00000000'
                end
              end
              object FieldStreet: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Logradouro'
                Required = True
                TabOrder = 6
                object EditStreet: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 60
                  TabOrder = 0
                end
              end
              object FieldStreetNumber: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'N'#250'mero'
                Required = True
                TabOrder = 7
                object EditStreetNumber: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 60
                  TabOrder = 0
                end
              end
              object FieldComplement: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Complemento'
                TabOrder = 8
                object EditComplement: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 60
                  TabOrder = 0
                end
              end
              object FieldDistrict: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Bairro'
                Required = True
                TabOrder = 9
                object EditDistrict: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 60
                  TabOrder = 0
                end
              end
              object FieldCity: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Munic'#237'pio'
                Required = True
                TabOrder = 10
                object EditCity: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 60
                  TabOrder = 0
                end
              end
              object FieldCityCode: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'C'#243'digo IBGE do munic'#237'pio'
                Required = True
                TabOrder = 11
                object EditCityCode: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 7
                  TabOrder = 0
                  TextHint = '3550308'
                end
              end
              object FieldState: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'UF'
                Required = True
                TabOrder = 12
                object EditState: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 2
                  TabOrder = 0
                  TextHint = 'SP'
                end
              end
              object FieldPhone: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Telefone'
                TabOrder = 13
                object EditPhone: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 14
                  TabOrder = 0
                end
              end
              object FieldEnvironment: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Ambiente SEFAZ'
                Required = True
                TabOrder = 14
                object ComboEnvironment: TComboBox
                  Left = 0
                  Top = 27
                  Width = 320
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
                    'Homologa'#231#227'o (testes)'
                    'Produ'#231#227'o')
                end
              end
              object FieldNfceSeries: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'S'#233'rie da NFC-e'
                Required = True
                TabOrder = 15
                object EditNfceSeries: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 3
                  TabOrder = 0
                  TextHint = '1'
                end
              end
              object FieldNfceNextNumber: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Pr'#243'ximo n'#250'mero da NFC-e'
                Required = True
                TabOrder = 16
                object EditNfceNextNumber: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 9
                  TabOrder = 0
                  TextHint = '1'
                end
              end
              object FieldCscId: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Identificador do CSC (ID token)'
                TabOrder = 17
                object EditCscId: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 6
                  TabOrder = 0
                  TextHint = '000001'
                end
              end
              object FieldCscToken: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 78
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'CSC (c'#243'digo de seguran'#231'a)'
                Description = 'Em branco mant'#233'm o CSC gravado; nunca '#233' exibido.'
                TabOrder = 18
                object EditCscToken: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 36
                  PasswordChar = '*'
                  TabOrder = 0
                end
              end
              object CheckNfceEnabled: TCheckBox
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 24
                Margins.Left = 0
                Margins.Top = 30
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Emitir NFC-e nesta filial'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                TabOrder = 19
              end
              object FieldCertificateFile: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 58
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Certificado A1 (.pfx)'
                TabOrder = 20
                object EditCertificateFile: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 260
                  ReadOnly = True
                  OnClick = EditCertificateFileClick
                  TabOrder = 0
                  TextHint = 'Selecione o arquivo .pfx'
                end
              end
              object FieldCertificatePassword: TRhemFormField
                AlignWithMargins = True
                Left = 0
                Top = 0
                Width = 320
                Height = 78
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 16
                Margins.Bottom = 12
                Caption = 'Senha do certificado'
                Description = 'Usada s'#243' para validar e gravar cifrada.'
                TabOrder = 21
                object EditCertificatePassword: TEdit
                  Left = 12
                  Top = 31
                  Width = 296
                  Height = 21
                  MaxLength = 64
                  PasswordChar = '*'
                  TabOrder = 0
                end
              end
            end
          end
        end
      end
    end
  end
  object PopupGroupActions: TPopupMenu
    Left = 1000
    Top = 24
    object MenuGroupEdit: TMenuItem
      Tag = 0
      Caption = 'Editar grupo'
      OnClick = MenuEditClick
    end
    object MenuGroupDeactivate: TMenuItem
      Tag = 0
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuGroupActivate: TMenuItem
      Tag = 0
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
  end
  object PopupCompanyActions: TPopupMenu
    Left = 1000
    Top = 88
    object MenuCompanyEdit: TMenuItem
      Tag = 1
      Caption = 'Editar empresa'
      OnClick = MenuEditClick
    end
    object MenuCompanyDeactivate: TMenuItem
      Tag = 1
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuCompanyActivate: TMenuItem
      Tag = 1
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
  end
  object PopupEstablishmentActions: TPopupMenu
    Left = 1000
    Top = 152
    object MenuEstablishmentEdit: TMenuItem
      Tag = 2
      Caption = 'Editar estabelecimento'
      OnClick = MenuEditClick
    end
    object MenuEstablishmentDeactivate: TMenuItem
      Tag = 2
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuEstablishmentActivate: TMenuItem
      Tag = 2
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
  end
  object OpenCertificate: TOpenDialog
    Filter = 'Certificado A1 (*.pfx;*.p12)|*.pfx;*.p12'
    Options = [ofHideReadOnly, ofFileMustExist, ofEnableSizing]
    Title = 'Selecionar certificado A1'
    Left = 1000
    Top = 200
  end
end
