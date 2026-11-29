object MainForm: TMainForm
  Left = 0
  Top = 0
  Caption = 'Food System - Administrativo | Etapa 3'
  ClientHeight = 900
  ClientWidth = 1240
  Color = clBtnFace
  Constraints.MinHeight = 720
  Constraints.MinWidth = 1024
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
    Width = 1240
    Height = 64
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 0
    object LabelBrand: TLabel
      Left = 92
      Top = 20
      Width = 230
      Height = 23
      Caption = 'Food System  /  Administrativo'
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
    object ComboBoxStyle: TComboBox
      Left = 798
      Top = 18
      Width = 264
      Height = 25
      Hint = 'Estilo VCL instalado - prefer'#234'ncia local'
      Style = csDropDownList
      Anchors = [akTop, akRight]
      Enabled = False
      TabOrder = 1
      OnChange = ComboBoxStyleChange
    end
    object ButtonCheckApi: TButton
      Left = 1078
      Top = 10
      Width = 146
      Height = 44
      Hint = 'Consultar GET /health na API local'
      Anchors = [akTop, akRight]
      Caption = 'Verificar API'
      TabOrder = 2
      OnClick = ButtonCheckApiClick
    end
  end
  object StatusBarMain: TStatusBar
    Left = 0
    Top = 877
    Width = 1240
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
      Height = 48
      Hint = 'Dashboard'
      Margins.Left = 12
      Margins.Top = 4
      Margins.Right = 12
      Margins.Bottom = 4
      Align = alTop
      Caption = '1   Dashboard'
      TabOrder = 0
      OnClick = NavigationButtonClick
    end
    object ButtonListing: TButton
      Tag = 1
      AlignWithMargins = True
      Left = 12
      Top = 108
      Width = 216
      Height = 48
      Hint = 'Listagem exemplo'
      Margins.Left = 12
      Margins.Top = 4
      Margins.Right = 12
      Margins.Bottom = 4
      Align = alTop
      Caption = '2   Listagem exemplo'
      TabOrder = 1
      OnClick = NavigationButtonClick
    end
    object ButtonRecordForm: TButton
      Tag = 2
      AlignWithMargins = True
      Left = 12
      Top = 164
      Width = 216
      Height = 48
      Hint = 'Formul'#225'rio-base'
      Margins.Left = 12
      Margins.Top = 4
      Margins.Right = 12
      Margins.Bottom = 4
      Align = alTop
      Caption = '3   Formul'#225'rio-base'
      TabOrder = 2
      OnClick = NavigationButtonClick
    end
    object ButtonAccess: TButton
      Tag = 3
      AlignWithMargins = True
      Left = 12
      Top = 220
      Width = 216
      Height = 48
      Hint = 'Acesso'
      Margins.Left = 12
      Margins.Top = 4
      Margins.Right = 12
      Margins.Bottom = 4
      Align = alTop
      Caption = '4   Acesso'
      TabOrder = 3
      OnClick = NavigationButtonClick
    end
  end
  object PanelHost: TPanel
    Left = 240
    Top = 64
    Width = 1000
    Height = 813
    Align = alClient
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 2
  end
  object TimerHealth: TTimer
    Enabled = False
    Interval = 100
    OnTimer = TimerHealthTimer
    Left = 1176
    Top = 96
  end
end
