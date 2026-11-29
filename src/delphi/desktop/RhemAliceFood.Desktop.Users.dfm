object UsersFrame: TUsersFrame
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
      Caption = 'Usu'#225'rios e perfis'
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
      Caption = 'Usu'#225'rios locais, perfis com permiss'#245'es at'#244'micas e v'#237'nculos por instala'#231#227'o, empresa ou estabelecimento.'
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
    ActivePage = TabUser
    Align = alClient
    TabOrder = 1
    OnChange = PageControlMainChange
    object TabUser: TTabSheet
      Caption = 'Usu'#225'rios'
      object PanelUserToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonUserNew: TButton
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
        object ButtonUserSave: TButton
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
        object ButtonUserCancel: TButton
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
        object ButtonUserRefresh: TButton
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
        object EditUserSearch: TEdit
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
        object CheckUserActiveOnly: TCheckBox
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
      object GroupBoxUserEditor: TGroupBox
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
        Caption = 'Dados do usu'#225'rio'
        Enabled = False
        TabOrder = 1
        object LabelEditUserLogin: TLabel
          Left = 16
          Top = 28
          Width = 300
          Height = 17
          Caption = 'Login (definido na cria'#231#227'o)'
          FocusControl = EditUserLogin
        end
        object EditUserLogin: TEdit
          Left = 16
          Top = 48
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          MaxLength = 80
          TabOrder = 0
          TextHint = 'ex.: maria.silva'
        end
        object LabelEditUserName: TLabel
          Left = 16
          Top = 84
          Width = 300
          Height = 17
          Caption = 'Nome de exibi'#231#227'o'
          FocusControl = EditUserName
        end
        object EditUserName: TEdit
          Left = 16
          Top = 104
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          MaxLength = 160
          TabOrder = 1
        end
        object LabelEditUserPassword: TLabel
          Left = 16
          Top = 140
          Width = 300
          Height = 17
          Caption = 'Senha inicial (m'#237'nimo 15 caracteres)'
          FocusControl = EditUserPassword
        end
        object EditUserPassword: TEdit
          Left = 16
          Top = 160
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          MaxLength = 256
          PasswordChar = '*'
          TabOrder = 2
        end
        object CheckUserActive: TCheckBox
          Left = 16
          Top = 196
          Width = 360
          Height = 19
          Caption = 'Ativo'
          TabOrder = 3
          Hint = 'Inativar encerra imediatamente as sess'#245'es'
        end
        object ButtonUserResetPassword: TButton
          Left = 16
          Top = 226
          Width = 200
          Height = 32
          Hint = 'Define nova senha (m'#237'n. 15 caracteres) e encerra as sess'#245'es do usu'#225'rio'
          Caption = 'Redefinir senha'
          TabOrder = 8
          OnClick = ButtonUserResetPasswordClick
        end
        object GroupBoxBindings: TGroupBox
          Left = 16
          Top = 266
          Width = 360
          Height = 250
          Anchors = [akLeft, akTop, akRight]
          Caption = 'V'#237'nculos (perfil e escopo)'
          TabOrder = 9
          object ListViewBindings: TListView
            Left = 10
            Top = 22
            Width = 340
            Height = 92
            Anchors = [akLeft, akTop, akRight]
            Columns = <
      item
        Caption = 'Perfil'
        Width = 150
      end
      item
        Caption = 'Escopo'
        Width = 170
      end>
            GridLines = True
            ReadOnly = True
            RowSelect = True
            TabOrder = 0
            ViewStyle = vsReport
          end
          object LabelBindingRole: TLabel
            Left = 10
            Top = 120
            Width = 40
            Height = 17
            Caption = 'Perfil'
          end
          object ComboBindingRole: TComboBox
            Left = 10
            Top = 138
            Width = 340
            Height = 25
            Anchors = [akLeft, akTop, akRight]
            Style = csDropDownList
            TabOrder = 1
          end
          object LabelBindingEstablishment: TLabel
            Left = 10
            Top = 166
            Width = 300
            Height = 17
            Caption = 'Estabelecimento (s'#243' para perfil de estabelecimento)'
          end
          object ComboBindingEstablishment: TComboBox
            Left = 10
            Top = 184
            Width = 340
            Height = 25
            Anchors = [akLeft, akTop, akRight]
            Style = csDropDownList
            TabOrder = 2
          end
          object ButtonBindingAdd: TButton
            Left = 10
            Top = 214
            Width = 120
            Height = 30
            Hint = 'Vincular o perfil ao usu'#225'rio'
            Caption = 'Vincular'
            TabOrder = 3
            OnClick = ButtonBindingAddClick
          end
          object ButtonBindingRemove: TButton
            Left = 140
            Top = 214
            Width = 120
            Height = 30
            Hint = 'Remover o v'#237'nculo selecionado'
            Caption = 'Remover'
            TabOrder = 4
            OnClick = ButtonBindingRemoveClick
          end
        end
      end
      object ListViewUser: TListView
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
        Caption = 'Login'
        Width = 160
      end
      item
        Caption = 'Nome'
        Width = 220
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
    object TabRole: TTabSheet
      Caption = 'Perfis'
      object PanelRoleToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonRoleNew: TButton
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
        object ButtonRoleSave: TButton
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
        object ButtonRoleCancel: TButton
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
        object ButtonRoleRefresh: TButton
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
      object GroupBoxRoleEditor: TGroupBox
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
        Caption = 'Dados do perfil'
        Enabled = False
        TabOrder = 1
        object LabelEditRoleName: TLabel
          Left = 16
          Top = 28
          Width = 300
          Height = 17
          Caption = 'Nome do perfil'
          FocusControl = EditRoleName
        end
        object EditRoleName: TEdit
          Left = 16
          Top = 48
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          MaxLength = 80
          TabOrder = 0
          TextHint = 'ex.: Gerente, Caixa, Gar'#231'om'
        end
        object LabelComboRoleScope: TLabel
          Left = 16
          Top = 84
          Width = 300
          Height = 17
          Caption = 'Tipo de perfil (definido na cria'#231#227'o)'
          FocusControl = ComboRoleScope
        end
        object ComboRoleScope: TComboBox
          Left = 16
          Top = 104
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          Style = csDropDownList
          TabOrder = 1
          Hint = 'Instala'#231#227'o: tudo; Empresa: uma empresa; Estabelecimento: vinculado a uma filial'
          Items.Strings = (
            'Instala'#231#227'o'
            'Empresa'
            'Estabelecimento')
        end
        object LabelComboRoleCompany: TLabel
          Left = 16
          Top = 140
          Width = 300
          Height = 17
          Caption = 'Empresa do perfil'
          FocusControl = ComboRoleCompany
        end
        object ComboRoleCompany: TComboBox
          Left = 16
          Top = 160
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          Style = csDropDownList
          TabOrder = 2
        end
        object LabelCheckListRolePermissions: TLabel
          Left = 16
          Top = 196
          Width = 300
          Height = 17
          Caption = 'Permiss'#245'es concedidas'
          FocusControl = CheckListRolePermissions
        end
        object CheckListRolePermissions: TCheckListBox
          Left = 16
          Top = 216
          Width = 360
          Height = 250
          Anchors = [akLeft, akTop, akRight]
          ItemHeight = 17
          TabOrder = 3
        end
        object CheckRoleActive: TCheckBox
          Left = 16
          Top = 476
          Width = 360
          Height = 19
          Caption = 'Ativo'
          TabOrder = 4
        end
      end
      object ListViewRole: TListView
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
        Caption = 'Nome'
        Width = 180
      end
      item
        Caption = 'Tipo'
        Width = 100
      end
      item
        Caption = 'Empresa'
        Width = 170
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
  end
end
