object AccessFrame: TAccessFrame
  Left = 0
  Top = 0
  Width = 1000
  Height = 813
  TabOrder = 0
  object PanelHeader: TPanel
    Left = 0
    Top = 0
    Width = 1000
    Height = 106
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 0
    object LabelTitle: TLabel
      Left = 24
      Top = 14
      Width = 400
      Height = 37
      Caption = 'Acesso administrativo'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -27
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object LabelDescription: TLabel
      Left = 24
      Top = 56
      Width = 952
      Height = 44
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      Caption = 'Esta p'#225'gina usa a API real local. O dashboard permanece demonstrativo. Sem credenciais padr'#227'o.'
      WordWrap = True
    end
  end
  object PanelContent: TPanel
    Left = 0
    Top = 106
    Width = 1000
    Height = 707
    Align = alClient
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 1
    object LabelIdentity: TLabel
      Left = 24
      Top = 324
      Width = 160
      Height = 20
      Caption = 'Nenhuma sess'#227'o local.'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -15
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object LabelMessage: TLabel
      Left = 24
      Top = 360
      Width = 952
      Height = 84
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      Caption = 'Configure o primeiro administrador pela ferramenta local de console.'
      WordWrap = True
    end
    object GroupBoxIdentification: TGroupBox
      Left = 24
      Top = 16
      Width = 952
      Height = 224
      Anchors = [akLeft, akTop, akRight]
      Caption = 'Identifica'#231#227'o'
      TabOrder = 0
      object LabelLogin: TLabel
        Left = 20
        Top = 32
        Width = 47
        Height = 17
        Caption = 'Usu'#225'rio'
        FocusControl = EditLogin
      end
      object LabelPassword: TLabel
        Left = 20
        Top = 106
        Width = 36
        Height = 17
        Caption = 'Senha'
        FocusControl = EditPassword
      end
      object EditLogin: TEdit
        Left = 20
        Top = 56
        Width = 912
        Height = 25
        Anchors = [akLeft, akTop, akRight]
        MaxLength = 80
        TabOrder = 0
        TextHint = 'Login configurado pelo respons'#225'vel local'
      end
      object EditPassword: TEdit
        Left = 20
        Top = 130
        Width = 912
        Height = 25
        Anchors = [akLeft, akTop, akRight]
        MaxLength = 1024
        PasswordChar = '*'
        TabOrder = 1
        OnKeyDown = EditPasswordKeyDown
      end
    end
    object ButtonSignIn: TButton
      Left = 24
      Top = 260
      Width = 130
      Height = 44
      Hint = 'Autenticar na API local'
      Caption = 'Entrar'
      TabOrder = 1
      OnClick = ButtonSignInClick
    end
    object ButtonCurrent: TButton
      Left = 170
      Top = 260
      Width = 190
      Height = 44
      Hint = 'Consultar a identidade da sess'#227'o atual'
      Caption = 'Verificar sess'#227'o'
      TabOrder = 2
      OnClick = ButtonCurrentClick
    end
    object ButtonSignOut: TButton
      Left = 376
      Top = 260
      Width = 130
      Height = 44
      Hint = 'Revogar a sess'#227'o na API'
      Caption = 'Sair'
      TabOrder = 3
      OnClick = ButtonSignOutClick
    end
  end
  object TimerPoll: TTimer
    Enabled = False
    Interval = 100
    OnTimer = TimerPollTimer
    Left = 920
    Top = 120
  end
end
