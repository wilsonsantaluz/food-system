object LoginForm: TLoginForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMinimize]
  Caption = 'RhemAlice-Food - Acesso'
  ClientHeight = 720
  ClientWidth = 1000
  Color = clBtnFace
  Constraints.MinHeight = 640
  Constraints.MinWidth = 720
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  ShowHint = True
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  OnShow = FormShow
  OnResize = FormResize
  TextHeight = 17
  object PanelBackground: TPanel
    Left = 0
    Top = 0
    Width = 1000
    Height = 720
    Align = alClient
    TabOrder = 0
    BevelOuter = bvNone
    ShowCaption = False
    ParentBackground = False
    StyleElements = [seFont, seBorder]
    object PanelCenter: TPanel
      Left = 280
      Top = 40
      Width = 440
      Height = 640
      TabOrder = 0
      BevelOuter = bvNone
      ShowCaption = False
      ParentBackground = False
      StyleElements = [seFont, seBorder]
      object PanelLogo: TPanel
        Left = 188
        Top = 0
        Width = 64
        Height = 64
        Color = $006E760F
        StyleElements = []
        TabOrder = 1
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        object VirtualImageLogo: TVirtualImage
          Left = 12
          Top = 12
          Width = 40
          Height = 40
          ImageCollection = IconsModule.ImageCollectionWhite
          ImageWidth = 0
          ImageHeight = 0
          ImageIndex = 11
          ImageName = 'utensils'
        end
      end
      object LabelAppName: TLabel
        Left = 0
        Top = 76
        Width = 440
        Height = 37
        Caption = 'RhemAlice-Food'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -27
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
        Alignment = taCenter
        AutoSize = False
      end
      object LabelTagline: TLabel
        Left = 0
        Top = 116
        Width = 440
        Height = 20
        Caption = 'Gest'#227'o inteligente de restaurantes'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -14
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        Alignment = taCenter
        AutoSize = False
      end
      object PanelCardBorder: TPanel
        Left = 0
        Top = 156
        Width = 440
        Height = 440
        TabOrder = 0
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        object PanelCard: TPanel
          AlignWithMargins = True
          Margins.Left = 1
          Margins.Top = 1
          Margins.Right = 1
          Margins.Bottom = 1
          Left = 1
          Top = 1
          Width = 438
          Height = 438
          Align = alClient
          TabOrder = 0
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object LabelCardTitle: TLabel
            Left = 24
            Top = 20
            Width = 300
            Height = 25
            Caption = 'Acesso ao sistema'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -19
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
          end
          object LabelCardHint: TLabel
            Left = 24
            Top = 52
            Width = 390
            Height = 20
            Caption = 'Informe suas credenciais para continuar.'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
          end
          object LabelLogin: TLabel
            Left = 24
            Top = 88
            Width = 200
            Height = 20
            Caption = 'Usu'#225'rio'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            FocusControl = EditLogin
          end
          object EditLogin: TEdit
            Left = 24
            Top = 112
            Width = 390
            Height = 32
            AutoSize = False
            MaxLength = 80
            TabOrder = 0
            TextHint = 'Digite seu usu'#225'rio'
          end
          object LabelPassword: TLabel
            Left = 24
            Top = 158
            Width = 200
            Height = 20
            Caption = 'Senha'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            FocusControl = EditPassword
          end
          object EditPassword: TEdit
            Left = 24
            Top = 182
            Width = 390
            Height = 32
            AutoSize = False
            MaxLength = 1024
            PasswordChar = '*'
            TabOrder = 1
            TextHint = 'Digite sua senha'
          end
          object ButtonSignIn: TButton
            Left = 24
            Top = 236
            Width = 390
            Height = 48
            Hint = 'Autenticar na API local'
            Caption = 'Entrar no sistema'
            Default = True
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -15
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            TabOrder = 2
            OnClick = ButtonSignInClick
          end
          object LabelForgot: TLabel
            Left = 24
            Top = 274
            Width = 390
            Height = 20
            Cursor = crHandPoint
            Caption = 'Esqueci minha senha ou tenho um c'#243'digo de recupera'#231#227'o'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -12
            Font.Name = 'Segoe UI'
            Font.Style = [fsUnderline]
            ParentFont = False
            OnClick = LabelForgotClick
          end
          object LabelMessage: TLabel
            Left = 24
            Top = 292
            Width = 390
            Height = 40
            Caption = ''
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -12
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            AutoSize = False
            WordWrap = True
          end
          object BevelSeparator: TBevel
            Left = 24
            Top = 344
            Width = 390
            Height = 2
            Shape = bsTopLine
          end
          object VirtualImageStatus: TVirtualImage
            Left = 24
            Top = 362
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionAccent
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 19
            ImageName = 'refresh'
          end
          object LabelServerStatus: TLabel
            Left = 52
            Top = 362
            Width = 360
            Height = 20
            Caption = 'Verificando servidor local...'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
          end
        end
      end
      object LabelStation: TLabel
        Left = 0
        Top = 588
        Width = 440
        Height = 17
        Cursor = crHandPoint
        Hint = 'Endere'#231'o do servidor na rede e impressora do caixa deste computador'
        Alignment = taCenter
        AutoSize = False
        Caption = 'Configurar esta'#231#227'o (servidor e impressora)...'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Segoe UI'
        Font.Style = [fsUnderline]
        ParentFont = False
        OnClick = LabelStationClick
      end
      object LabelVersion: TLabel
        Left = 0
        Top = 612
        Width = 440
        Height = 17
        Caption = 'RhemAlice-Food '#183' Vers'#227'o 0.1.0'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        Alignment = taCenter
        AutoSize = False
      end
    end
  end
  object TimerWorker: TTimer
    Enabled = False
    Interval = 50
    OnTimer = TimerWorkerTimer
    Left = 40
    Top = 40
  end
end
