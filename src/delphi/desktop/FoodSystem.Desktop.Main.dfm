object MainForm: TMainForm
  Left = 0
  Top = 0
  Caption = 'Food System - Administrativo | Etapa 3'
  ClientHeight = 900
  ClientWidth = 1280
  Color = clBtnFace
  Constraints.MinHeight = 720
  Constraints.MinWidth = 1180
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  ShowHint = True
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  TextHeight = 17
  object PanelHeader: TPanel
    Left = 0
    Top = 0
    Width = 1280
    Height = 64
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 0
    object LabelBrand: TLabel
      Left = 88
      Top = 20
      Width = 120
      Height = 23
      Caption = 'Food System'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -17
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object ButtonToggleMenu: TButton
      Left = 12
      Top = 10
      Width = 64
      Height = 44
      Hint = 'Recolher ou expandir navega'#231#227'o'
      Caption = 'Menu'
      TabOrder = 0
      OnClick = ButtonToggleMenuClick
    end
    object LabelCompany: TLabel
      Left = 230
      Top = 6
      Width = 200
      Height = 15
      Caption = 'Empresa'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -11
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
    end
    object ComboBoxCompany: TComboBox
      Left = 230
      Top = 24
      Width = 230
      Height = 25
      Hint = 'Empresa em uso (somente as que seu usu'#225'rio pode acessar)'
      Style = csDropDownList
      Enabled = False
      TabOrder = 1
      OnChange = ComboBoxCompanyChange
    end
    object LabelEstablishment: TLabel
      Left = 472
      Top = 6
      Width = 200
      Height = 15
      Caption = 'Estabelecimento'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -11
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
    end
    object ComboBoxEstablishment: TComboBox
      Left = 472
      Top = 24
      Width = 230
      Height = 25
      Hint = 'Estabelecimento (filial) em uso'
      Style = csDropDownList
      Enabled = False
      TabOrder = 2
      OnChange = ComboBoxEstablishmentChange
    end
    object LabelStyle: TLabel
      Left = 868
      Top = 6
      Width = 200
      Height = 15
      Caption = 'Tema'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -11
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
    end
    object ComboBoxStyle: TComboBox
      Left = 868
      Top = 24
      Width = 228
      Height = 25
      Hint = 'Estilo VCL instalado - prefer'#234'ncia local'
      Style = csDropDownList
      Anchors = [akTop, akRight]
      Enabled = False
      TabOrder = 3
      OnChange = ComboBoxStyleChange
    end
    object ButtonCheckApi: TButton
      Left = 1110
      Top = 10
      Width = 158
      Height = 44
      Hint = 'Consultar GET /health na API local'
      Anchors = [akTop, akRight]
      Caption = 'Verificar API'
      TabOrder = 4
      OnClick = ButtonCheckApiClick
    end
  end
  object StatusBarMain: TStatusBar
    Left = 0
    Top = 877
    Width = 1280
    Height = 23
    Panels = <>
    SimplePanel = True
    SimpleText = 'API n'#227'o verificada | Dashboard demonstrativo'
  end
  object PanelSidebar: TPanel
    Left = 0
    Top = 64
    Width = 240
    Height = 813
    Align = alLeft
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 1
    object LabelSection: TLabel
      Left = 0
      Top = 0
      Width = 240
      Height = 48
      Align = alTop
      Alignment = taCenter
      AutoSize = False
      Caption = 'ADMINISTRA'#199#195'O'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
    end
    object ButtonDashboard: TButton
      Tag = 0
      AlignWithMargins = True
      Left = 12
      Top = 52
      Width = 216
      Height = 46
      Hint = 'Dashboard: Vis'#227'o geral com indicadores e gr'#225'fico'
      Margins.Left = 12
      Margins.Top = 4
      Margins.Right = 12
      Margins.Bottom = 4
      Align = alTop
      Caption = '1   Dashboard'
      TabOrder = 0
      OnClick = NavigationButtonClick
    end
    object ButtonAccess: TButton
      Tag = 1
      AlignWithMargins = True
      Left = 12
      Top = 108
      Width = 216
      Height = 46
      Hint = 'Acesso: Entrar, consultar a sess'#227'o e sair'
      Margins.Left = 12
      Margins.Top = 4
      Margins.Right = 12
      Margins.Bottom = 4
      Align = alTop
      Caption = '2   Acesso'
      TabOrder = 1
      OnClick = NavigationButtonClick
    end
    object ButtonOrganization: TButton
      Tag = 2
      AlignWithMargins = True
      Left = 12
      Top = 164
      Width = 216
      Height = 46
      Hint = 'Organiza'#231#227'o: Grupos, empresas e estabelecimentos'
      Margins.Left = 12
      Margins.Top = 4
      Margins.Right = 12
      Margins.Bottom = 4
      Align = alTop
      Caption = '3   Organiza'#231#227'o'
      TabOrder = 2
      OnClick = NavigationButtonClick
    end
    object ButtonUsers: TButton
      Tag = 3
      AlignWithMargins = True
      Left = 12
      Top = 220
      Width = 216
      Height = 46
      Hint = 'Usu'#225'rios e perfis: Usu'#225'rios, perfis, permiss'#245'es e v'#237'nculos'
      Margins.Left = 12
      Margins.Top = 4
      Margins.Right = 12
      Margins.Bottom = 4
      Align = alTop
      Caption = '4   Usu'#225'rios e perfis'
      TabOrder = 3
      OnClick = NavigationButtonClick
    end
    object ButtonCatalog: TButton
      Tag = 4
      AlignWithMargins = True
      Left = 12
      Top = 276
      Width = 216
      Height = 46
      Hint = 'Cat'#225'logo: Categorias, unidades, produtos e imagens'
      Margins.Left = 12
      Margins.Top = 4
      Margins.Right = 12
      Margins.Bottom = 4
      Align = alTop
      Caption = '5   Cat'#225'logo'
      TabOrder = 4
      OnClick = NavigationButtonClick
    end
    object ButtonMenus: TButton
      Tag = 5
      AlignWithMargins = True
      Left = 12
      Top = 332
      Width = 216
      Height = 46
      Hint = 'Card'#225'pios e pre'#231'os: Card'#225'pios por canal, itens e pre'#231'os com vig'#234'ncia'
      Margins.Left = 12
      Margins.Top = 4
      Margins.Right = 12
      Margins.Bottom = 4
      Align = alTop
      Caption = '6   Card'#225'pios e pre'#231'os'
      TabOrder = 5
      OnClick = NavigationButtonClick
    end
    object ButtonFloor: TButton
      Tag = 6
      AlignWithMargins = True
      Left = 12
      Top = 388
      Width = 216
      Height = 46
      Hint = 'Sal'#227'o e mesas: Ambientes, mesas e mapa do sal'#227'o'
      Margins.Left = 12
      Margins.Top = 4
      Margins.Right = 12
      Margins.Bottom = 4
      Align = alTop
      Caption = '7   Sal'#227'o e mesas'
      TabOrder = 6
      OnClick = NavigationButtonClick
    end
  end
  object PanelHost: TPanel
    Left = 240
    Top = 64
    Width = 1040
    Height = 813
    Align = alClient
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 2
    inline DashboardFrame: TDashboardFrame
      Left = 0
      Top = 0
      Width = 1040
      Height = 813
      Align = alClient
      TabOrder = 0
      Visible = True
    end
    inline AccessFrame: TAccessFrame
      Left = 0
      Top = 0
      Width = 1040
      Height = 813
      Align = alClient
      TabOrder = 1
      Visible = False
    end
    inline OrganizationFrame: TOrganizationFrame
      Left = 0
      Top = 0
      Width = 1040
      Height = 813
      Align = alClient
      TabOrder = 2
      Visible = False
    end
    inline UsersFrame: TUsersFrame
      Left = 0
      Top = 0
      Width = 1040
      Height = 813
      Align = alClient
      TabOrder = 3
      Visible = False
    end
    inline CatalogFrame: TCatalogFrame
      Left = 0
      Top = 0
      Width = 1040
      Height = 813
      Align = alClient
      TabOrder = 4
      Visible = False
    end
    inline MenusFrame: TMenusFrame
      Left = 0
      Top = 0
      Width = 1040
      Height = 813
      Align = alClient
      TabOrder = 5
      Visible = False
    end
    inline FloorFrame: TFloorFrame
      Left = 0
      Top = 0
      Width = 1040
      Height = 813
      Align = alClient
      TabOrder = 6
      Visible = False
    end
  end
  object TimerHealth: TTimer
    Enabled = False
    Interval = 100
    OnTimer = TimerHealthTimer
    Left = 1176
    Top = 96
  end
end
