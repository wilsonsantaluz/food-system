object UsersFrame: TUsersFrame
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
      Title = 'Usu'#225'rios e perfis'
      Description = 'Usu'#225'rios, perfis de acesso e v'#237'nculos por empresa ou estabelecimento. A API decide o que '#233' permitido.'
      Variant = cvTransparent
      TitleStyle = tsPage
      TitleInline = True
      TabOrder = 0
      object ButtonHeaderInvite: TRhemButton
        Left = 720
        Top = 10
        Width = 160
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 10
        Margins.Right = 0
        Margins.Bottom = 10
        Kind = bkGhost
        IconName = 'users'
        Caption = 'Convidar'
        Hint = 'Convidar um usu'#225'rio para definir a pr'#243'pria senha'
        TabOrder = 1
        OnClick = ButtonHeaderInviteClick
      end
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
        Caption = 'Novo usu'#225'rio'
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
      object MetricUsers: TRhemCard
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
        TitleIcon = 'users'
        Description = 'Usu'#225'rios'
        TitleStyle = tsMetric
        TabOrder = 0
      end
      object MetricActiveUsers: TRhemCard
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
        Description = 'Usu'#225'rios ativos'
        TitleStyle = tsMetric
        TabOrder = 1
      end
      object MetricRoles: TRhemCard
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
        TitleIcon = 'shield'
        Description = 'Perfis'
        TitleStyle = tsMetric
        TabOrder = 2
      end
      object MetricPermissions: TRhemCard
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
        TitleIcon = 'list'
        Description = 'Permiss'#245'es dispon'#237'veis'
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
          'users'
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
      ActiveCard = CardUsers
      BevelOuter = bvNone
      Caption = 'CardPanelMain'
      TabOrder = 3
      object CardUsers: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Usu'#225'rios'
        CardIndex = 0
        TabOrder = 0
        object UsersBody: TRhemCard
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
          object UserEditor: TRhemCard
            Left = 0
            Top = 0
            Width = 1072
            Height = 454
            Align = alClient
            Padding.Left = 20
            Padding.Top = 20
            Padding.Right = 20
            Padding.Bottom = 16
            Title = 'Dados do usu'#225'rio'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            Visible = False
            TabOrder = 1
            object UserBindingsColumn: TRhemCard
              Left = 0
              Top = 64
              Width = 360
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
              object LabelBindings: TLabel
                Left = 0
                Top = 0
                Width = 340
                Height = 24
                Align = alTop
                AutoSize = False
                Caption = 'Perfis vinculados'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = [fsBold]
                ParentFont = False
              end
              object FieldBindingRole: TRhemFormField
                Left = 0
                Top = 24
                Width = 340
                Height = 58
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 12
                Caption = 'Perfil'
                TabOrder = 0
                object ComboBindingRole: TComboBox
                  Left = 0
                  Top = 27
                  Width = 340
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
              object FieldBindingEstablishment: TRhemFormField
                Left = 0
                Top = 94
                Width = 340
                Height = 78
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 12
                Caption = 'Estabelecimento'
                Description = 'Opcional: limita o perfil a uma filial.'
                TabOrder = 1
                object ComboBindingEstablishment: TComboBox
                  Left = 0
                  Top = 27
                  Width = 340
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
              object BindingButtons: TRhemCard
                Left = 0
                Top = 184
                Width = 340
                Height = 34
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
                object ButtonBindingRemove: TRhemButton
                  Left = 150
                  Top = 0
                  Width = 120
                  Height = 34
                  Align = alRight
                  Kind = bkDangerGhost
                  Size = bsSmall
                  IconName = 'trash'
                  Caption = 'Remover'
                  Hint = 'Remover o v'#237'nculo selecionado'
                  ShowHint = True
                  TabOrder = 1
                  OnClick = ButtonBindingRemoveClick
                end
                object ButtonBindingAdd: TRhemButton
                  Left = 0
                  Top = 0
                  Width = 130
                  Height = 34
                  Align = alLeft
                  Kind = bkPrimary
                  Size = bsSmall
                  IconName = 'plus'
                  Caption = 'Vincular'
                  Hint = 'Vincular o perfil ao usu'#225'rio'
                  ShowHint = True
                  TabOrder = 0
                  OnClick = ButtonBindingAddClick
                end
              end
              object GridBindings: TRhemDataGrid
                Left = 0
                Top = 226
                Width = 340
                Height = 110
                Align = alClient
                Header.AutoSizeIndex = 0
                Header.Height = 42
                Header.Options = [hoAutoResize, hoColumnResize, hoHotTrack, hoOwnerDraw, hoVisible]
                StatusField = ''
                Dense = True
                EmptyTitle = 'Sem v'#237'nculos'
                EmptyDescription = 'Vincule um perfil ao usu'#225'rio.'
                TabOrder = 3
                OnGetCellText = GridBindingsText
                Header.Columns = <
                  item
                    Position = 0
                    Text = 'Perfil'
                    Width = 140
                    FieldName = 'role_name'
                  end
                  item
                    Position = 1
                    Text = 'Escopo'
                    Width = 130
                    FieldName = 'scope_kind'
                  end>
              end
            end
            object UserPinCard: TRhemCard
              Left = 0
              Top = 64
              Width = 300
              Height = 330
              Align = alClient
              Padding.Left = 16
              Padding.Top = 14
              Padding.Right = 16
              Padding.Bottom = 12
              Title = 'PIN de atendimento'
              Description = 'C'#243'digo de 6 d'#237'gitos para o tablet.'
              Variant = cvSubtle
              TabOrder = 2
              object LabelPinStatus: TLabel
                Left = 16
                Top = 0
                Width = 300
                Height = 64
                Align = alTop
                AutoSize = False
                Caption = 'Selecione ou salve um usu'#225'rio para gerenciar o PIN.'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                WordWrap = True
              end
              object LabelPinHint: TLabel
                Left = 16
                Top = 64
                Width = 300
                Height = 52
                Align = alTop
                AutoSize = False
                Caption = 'O PIN aparece uma '#250'nica vez, na gera'#231#227'o. No tablet, o gar'#231'om informa o PIN e o c'#243'digo da mesa.'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -11
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                WordWrap = True
              end
              object ButtonPinGenerate: TRhemButton
                Left = 16
                Top = 114
                Width = 300
                Height = 36
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 12
                Margins.Right = 0
                Margins.Bottom = 0
                Kind = bkPrimary
                IconName = 'key'
                Caption = 'Gerar PIN'
                Hint = 'Gera um novo PIN aleat'#243'rio e mostra o valor uma '#250'nica vez'
                ShowHint = True
                Enabled = False
                OnClick = ButtonPinGenerateClick
              end
              object ButtonPinSet: TRhemButton
                Left = 16
                Top = 162
                Width = 300
                Height = 36
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 8
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'shield'
                Caption = 'Redefinir PIN'
                Hint = 'Define um PIN de 6 d'#237'gitos informado pelo administrador'
                ShowHint = True
                Enabled = False
                OnClick = ButtonPinSetClick
              end
              object ButtonPinRevoke: TRhemButton
                Left = 16
                Top = 206
                Width = 300
                Height = 36
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 8
                Margins.Right = 0
                Margins.Bottom = 0
                Kind = bkDangerGhost
                IconName = 'x'
                Caption = 'Revogar PIN'
                Hint = 'Impede novos atendimentos no tablet at'#233' gerar outro PIN'
                ShowHint = True
                Enabled = False
                OnClick = ButtonPinRevokeClick
              end
            end
            object UserLeftColumn: TRhemCard
              Left = 0
              Top = 64
              Width = 340
              Height = 330
              Align = alLeft
              AlignWithMargins = True
              Margins.Top = 0
              Margins.Right = 16
              Margins.Bottom = 0
              Padding.Left = 0
              Padding.Top = 0
              Padding.Right = 0
              Padding.Bottom = 0
              Variant = cvTransparent
              TabOrder = 0
              object FieldUserLogin: TRhemFormField
                Left = 0
                Top = 0
                Width = 300
                Height = 78
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 12
                Caption = 'Login'
                Required = True
                Description = 'N'#227'o pode ser alterado depois.'
                TabOrder = 0
                object EditUserLogin: TEdit
                  Left = 12
                  Top = 31
                  Width = 276
                  Height = 21
                  MaxLength = 60
                  TabOrder = 0
                  TextHint = 'nome.sobrenome'
                  OnChange = EditorChanged
                end
              end
              object FieldUserName: TRhemFormField
                Left = 0
                Top = 90
                Width = 300
                Height = 58
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 12
                Caption = 'Nome de exibi'#231#227'o'
                Required = True
                TabOrder = 1
                object EditUserName: TEdit
                  Left = 12
                  Top = 31
                  Width = 276
                  Height = 21
                  MaxLength = 120
                  TabOrder = 0
                  TextHint = 'Ana Souza'
                  OnChange = EditorChanged
                end
              end
              object FieldUserPassword: TRhemFormField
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
                Caption = 'Senha inicial'
                Description = 'Somente na cria'#231#227'o (m'#237'nimo 6 caracteres).'
                TabOrder = 2
                object EditUserPassword: TEdit
                  Left = 12
                  Top = 31
                  Width = 276
                  Height = 21
                  MaxLength = 128
                  PasswordChar = '*'
                  TabOrder = 0
                  TextHint = 'm'#237'nimo 6 caracteres'
                  OnChange = EditorChanged
                end
              end
              object CheckUserActive: TCheckBox
                Left = 0
                Top = 250
                Width = 300
                Height = 24
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 8
                Caption = 'Usu'#225'rio ativo'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                TabOrder = 3
                OnClick = EditorChanged
              end
              object ButtonUserResetPassword: TRhemButton
                Left = 0
                Top = 290
                Width = 180
                Height = 36
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 4
                Margins.Right = 80
                Margins.Bottom = 0
                IconName = 'shield'
                Caption = 'Redefinir senha'
                Hint = 'Define uma nova senha e encerra as sess'#245'es abertas do usu'#225'rio'
                ShowHint = True
                Enabled = False
                TabOrder = 4
                OnClick = ButtonUserResetPasswordClick
              end
            end
            object UserEditorActions: TRhemCard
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
              object ButtonUserSave: TRhemButton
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
              object ButtonUserCancel: TRhemButton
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
          object UserList: TRhemCard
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
            object UserToolbar: TRhemCard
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
              object SearchUser: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar por nome ou login...'
                TabOrder = 0
              end
              object StatusUser: TRhemTabBar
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
              object ButtonUserRefresh: TRhemButton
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
              object ButtonUserExport: TRhemButton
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
              object ButtonUserColumns: TRhemButton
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
              object ButtonUserFilter: TRhemButton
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
            object PagerUser: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridUser: TRhemDataGrid
              Tag = 0
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 0
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchUser
              Pagination = PagerUser
              StatusTabs = StatusUser
              RowActions = PopupUserActions
              MultiSelect = False
              EmptyTitle = 'Nenhum usu'#225'rio encontrado'
              EmptyDescription = 'Cadastre usu'#225'rios e vincule perfis de acesso.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Usu'#225'rio'
                  Width = 260
                  FieldName = 'display_name'
                  Kind = ckTwoLine
                  SecondaryField = 'login'
                  MinWidth = 180
                end
                item
                  Position = 1
                  Text = 'Situa'#231#227'o'
                  Width = 110
                  FieldName = 'active'
                  Kind = ckStatus
                end
                item
                  Position = 2
                  Width = 52
                  Kind = ckActions
                end>
            end
          end
        end
      end
      object CardRoles: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Perfis'
        CardIndex = 1
        TabOrder = 1
        object RolesBody: TRhemCard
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
          object RoleEditor: TRhemCard
            Left = 0
            Top = 0
            Width = 1072
            Height = 454
            Align = alClient
            Padding.Left = 20
            Padding.Top = 20
            Padding.Right = 20
            Padding.Bottom = 16
            Title = 'Dados do perfil'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            Visible = False
            TabOrder = 1
            object RolePermissionsColumn: TRhemCard
              Left = 0
              Top = 64
              Width = 420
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
              object LabelPermissions: TLabel
                Left = 0
                Top = 0
                Width = 400
                Height = 24
                Align = alTop
                AutoSize = False
                Caption = 'Permiss'#245'es'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = [fsBold]
                ParentFont = False
              end
              object CheckListRolePermissions: TCheckListBox
                Left = 0
                Top = 24
                Width = 400
                Height = 300
                Align = alClient
                BorderStyle = bsNone
                ItemHeight = 22
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                TabOrder = 0
                OnClickCheck = EditorChanged
              end
            end
            object RoleLeftColumn: TRhemCard
              Left = 0
              Top = 64
              Width = 380
              Height = 330
              Align = alLeft
              AlignWithMargins = True
              Margins.Top = 0
              Margins.Right = 16
              Margins.Bottom = 0
              Padding.Left = 0
              Padding.Top = 0
              Padding.Right = 0
              Padding.Bottom = 0
              Variant = cvTransparent
              TabOrder = 0
              object FieldRoleName: TRhemFormField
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
                Caption = 'Nome do perfil'
                Required = True
                TabOrder = 0
                object EditRoleName: TEdit
                  Left = 12
                  Top = 31
                  Width = 276
                  Height = 21
                  MaxLength = 80
                  TabOrder = 0
                  TextHint = 'Gerente de loja'
                  OnChange = EditorChanged
                end
              end
              object FieldRoleScope: TRhemFormField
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
                Caption = 'Tipo'
                Required = True
                Description = 'Definido na cria'#231#227'o.'
                TabOrder = 1
                object ComboRoleScope: TComboBox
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
                      'Instala'#231#227'o'
                      'Empresa'
                      'Estabelecimento')
                  OnChange = EditorChanged
                end
              end
              object FieldRoleCompany: TRhemFormField
                Left = 0
                Top = 180
                Width = 300
                Height = 58
                Align = alTop
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 12
                Caption = 'Empresa'
                TabOrder = 2
                object ComboRoleCompany: TComboBox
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
              object CheckRoleActive: TCheckBox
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
                Caption = 'Perfil ativo'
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
            object RoleEditorActions: TRhemCard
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
              object ButtonRoleSave: TRhemButton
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
              object ButtonRoleCancel: TRhemButton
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
          object RoleList: TRhemCard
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
            object RoleToolbar: TRhemCard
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
              object SearchRole: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar perfis...'
                TabOrder = 0
              end
              object StatusRole: TRhemTabBar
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
              object ButtonRoleRefresh: TRhemButton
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
              object ButtonRoleExport: TRhemButton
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
              object ButtonRoleColumns: TRhemButton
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
              object ButtonRoleFilter: TRhemButton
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
            object PagerRole: TRhemPagination
              Left = 1
              Top = 405
              Width = 714
              Height = 48
              Align = alBottom
            end
            object GridRole: TRhemDataGrid
              Tag = 1
              Left = 1
              Top = 64
              Width = 714
              Height = 341
              Align = alClient
              Header.AutoSizeIndex = 0
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchRole
              Pagination = PagerRole
              StatusTabs = StatusRole
              RowActions = PopupRoleActions
              MultiSelect = False
              EmptyTitle = 'Nenhum perfil encontrado'
              EmptyDescription = 'Perfis agrupam permiss'#245'es at'#244'micas.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              OnGetCellText = GridLookupText
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Perfil'
                  Width = 220
                  FieldName = 'name'
                end
                item
                  Position = 1
                  Text = 'Tipo'
                  Width = 130
                  FieldName = 'scope_kind'
                end
                item
                  Position = 2
                  Text = 'Empresa'
                  Width = 200
                  FieldName = 'company_id'
                end
                item
                  Alignment = taRightJustify
                  Position = 3
                  Text = 'Permiss'#245'es'
                  Width = 110
                  FieldName = 'permission_count'
                  Kind = ckNumber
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
    end
  end
  object PopupUserActions: TPopupMenu
    Left = 1000
    Top = 24
    object MenuUserEdit: TMenuItem
      Tag = 0
      Caption = 'Editar usu'#225'rio'
      OnClick = MenuEditClick
    end
    object MenuUserDeactivate: TMenuItem
      Tag = 0
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuUserActivate: TMenuItem
      Tag = 0
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
    object MenuUserDelete: TMenuItem
      Tag = 0
      Caption = 'Excluir definitivamente...'
      OnClick = MenuUserDeleteClick
    end
  end
  object PopupRoleActions: TPopupMenu
    Left = 1000
    Top = 88
    object MenuRoleEdit: TMenuItem
      Tag = 1
      Caption = 'Editar perfil'
      OnClick = MenuEditClick
    end
    object MenuRoleDeactivate: TMenuItem
      Tag = 1
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuRoleActivate: TMenuItem
      Tag = 1
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
  end
end
