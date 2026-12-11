object LoginForm: TLoginForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMinimize]
  Caption = 'RhemAlice-Food - Acesso'
  ClientHeight = 720
  ClientWidth = 1100
  Color = clBtnFace
  Constraints.MinHeight = 680
  Constraints.MinWidth = 940
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poScreenCenter
  ShowHint = True
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  OnShow = FormShow
  OnResize = FormResize
  TextHeight = 17
  object PanelBrand: TPanel
    Left = 0
    Top = 0
    Width = 480
    Height = 720
    Align = alLeft
    BevelOuter = bvNone
    Color = $2D3A15
    ParentBackground = False
    ShowCaption = False
    StyleElements = []
    TabOrder = 0
    object PanelBrandContent: TPanel
      Left = 40
      Top = 100
      Width = 400
      Height = 420
      BevelOuter = bvNone
      Color = $2D3A15
      ParentBackground = False
      ShowCaption = False
      StyleElements = []
      TabOrder = 0
      object ShapeLogo: TShape
        Left = 0
        Top = 0
        Width = 64
        Height = 64
        Brush.Color = $526B2C
        Pen.Color = $6AA2BF
        Shape = stRoundRect
      end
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
      object LabelAppName: TLabel
        Left = 0
        Top = 88
        Width = 400
        Height = 44
        AutoSize = False
        Caption = 'RhemAlice'#183'Food'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = $E7EFF2
        Font.Height = -34
        Font.Name = 'Georgia'
        Font.Style = [fsBold]
        ParentFont = False
        StyleElements = []
        Transparent = True
      end
      object LabelTagline: TLabel
        Left = 0
        Top = 136
        Width = 400
        Height = 20
        AutoSize = False
        Caption = 'GEST'#195'O DE RESTAURANTES'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = $6AA2BF
        Font.Height = -12
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
        StyleElements = []
        Transparent = True
      end
      object LabelHeadline: TLabel
        Left = 0
        Top = 190
        Width = 400
        Height = 84
        AutoSize = False
        Caption = 'Do sal'#227'o '#224' cozinha, tudo em um s'#243' lugar.'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = $E7EFF2
        Font.Height = -24
        Font.Name = 'Georgia'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        Transparent = True
        WordWrap = True
      end
      object VirtualImagePillar1: TVirtualImage
        Left = 0
        Top = 300
        Width = 20
        Height = 20
        ImageCollection = IconsModule.ImageCollectionWhite
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = -1
        ImageName = 'check'
      end
      object LabelPillar1: TLabel
        Left = 34
        Top = 299
        Width = 360
        Height = 22
        AutoSize = False
        Caption = 'Sal'#227'o, caixa e pedidos em tempo real'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = $B8C4B9
        Font.Height = -14
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        Transparent = True
      end
      object VirtualImagePillar2: TVirtualImage
        Left = 0
        Top = 340
        Width = 20
        Height = 20
        ImageCollection = IconsModule.ImageCollectionWhite
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = -1
        ImageName = 'check'
      end
      object LabelPillar2: TLabel
        Left = 34
        Top = 339
        Width = 360
        Height = 22
        AutoSize = False
        Caption = 'Cozinha, impress'#227'o e painel conectados'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = $B8C4B9
        Font.Height = -14
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        Transparent = True
      end
      object VirtualImagePillar3: TVirtualImage
        Left = 0
        Top = 380
        Width = 20
        Height = 20
        ImageCollection = IconsModule.ImageCollectionWhite
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = -1
        ImageName = 'check'
      end
      object LabelPillar3: TLabel
        Left = 34
        Top = 379
        Width = 360
        Height = 22
        AutoSize = False
        Caption = 'Estoque, financeiro e fiscal no mesmo sistema'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = $B8C4B9
        Font.Height = -14
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        Transparent = True
      end
    end
  end
  object PanelRight: TPanel
    Left = 480
    Top = 0
    Width = 620
    Height = 720
    Align = alClient
    BevelOuter = bvNone
    ParentBackground = False
    ShowCaption = False
    StyleElements = [seFont, seBorder]
    TabOrder = 1
    object LabelVersion: TLabel
      Left = 0
      Top = 700
      Width = 300
      Height = 20
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 0
      Margins.Right = 0
      Margins.Bottom = 14
      Align = alBottom
      AutoSize = False
      Caption = 'RhemAlice-Food '#183' Vers'#227'o 0.1.0'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
      Alignment = taCenter
      StyleElements = []
    end
    object LabelStation: TLabel
      Left = 0
      Top = 670
      Width = 300
      Height = 20
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 0
      Margins.Right = 0
      Margins.Bottom = 6
      Align = alBottom
      AutoSize = False
      Caption = 'Configurar esta'#231#227'o (servidor e impressora)...'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
      Alignment = taCenter
      Cursor = crHandPoint
      Hint = 'Endere'#231'o do servidor na rede e impressora do caixa deste computador'
      StyleElements = []
      OnClick = LabelStationClick
    end
    object CardLogin: TRhemCard
      Left = 100
      Top = 120
      Width = 420
      Height = 460
      AutoSize = True
      Padding.Left = 28
      Padding.Top = 28
      Padding.Right = 28
      Padding.Bottom = 24
      TabOrder = 0
      Variant = cvElevated
        object LabelEyebrow: TLabel
          Left = 0
          Top = 0
          Width = 300
          Height = 18
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 0
          Align = alTop
          AutoSize = False
          Caption = 'ACESSO RESTRITO'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -11
          Font.Name = 'Segoe UI'
          Font.Style = [fsBold]
          ParentFont = False
          StyleElements = []
        end
        object LabelCardTitle: TLabel
          Left = 0
          Top = 100
          Width = 300
          Height = 40
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 0
          Align = alTop
          AutoSize = False
          Caption = 'Bem-vindo de volta'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -28
          Font.Name = 'Georgia'
          Font.Style = [fsBold]
          ParentFont = False
        end
        object LabelCardHint: TLabel
          Left = 0
          Top = 200
          Width = 300
          Height = 22
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 2
          Margins.Right = 0
          Margins.Bottom = 18
          Align = alTop
          AutoSize = False
          Caption = 'Entre com sua conta para continuar.'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -13
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          StyleElements = []
        end
        object FieldLogin: TRhemFormField
          Left = 0
          Top = 300
          Width = 364
          Height = 58
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 10
          Caption = 'Usu'#225'rio'
          object EditLogin: TEdit
            Left = 12
            Top = 31
            Width = 340
            Height = 21
            MaxLength = 80
            TabOrder = 0
            TextHint = 'Digite seu usu'#225'rio'
            OnKeyPress = EditKeyPress
          end
        end
        object FieldPassword: TRhemFormField
          Left = 0
          Top = 400
          Width = 364
          Height = 58
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 14
          Caption = 'Senha'
          object EditPassword: TEdit
            Left = 12
            Top = 31
            Width = 340
            Height = 21
            MaxLength = 1024
            PasswordChar = '*'
            TabOrder = 0
            TextHint = 'Digite sua senha'
            OnKeyPress = EditKeyPress
          end
        end
        object ButtonSignIn: TRhemButton
          Left = 0
          Top = 500
          Width = 364
          Height = 44
          Hint = 'Autenticar na API local'
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 0
          Caption = 'Entrar no sistema'
          Kind = bkPrimary
          IconName = 'arrow-right'
          TabOrder = 2
          OnClick = ButtonSignInClick
        end
        object LabelForgot: TLabel
          Left = 0
          Top = 600
          Width = 300
          Height = 22
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 14
          Margins.Right = 0
          Margins.Bottom = 0
          Align = alTop
          AutoSize = False
          Caption = 'Esqueci minha senha'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -13
          Font.Name = 'Segoe UI'
          Font.Style = [fsBold]
          ParentFont = False
          Alignment = taCenter
          Cursor = crHandPoint
          StyleElements = []
          OnClick = LabelForgotClick
        end
        object LabelMessage: TLabel
          Left = 0
          Top = 700
          Width = 300
          Height = 38
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 8
          Margins.Right = 0
          Margins.Bottom = 0
          Align = alTop
          AutoSize = False
          Caption = ''
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          Alignment = taCenter
          StyleElements = []
          WordWrap = True
        end
        object LabelServerStatus: TLabel
          Left = 0
          Top = 800
          Width = 300
          Height = 20
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 6
          Margins.Right = 0
          Margins.Bottom = 0
          Align = alTop
          AutoSize = False
          Caption = 'Verificando servidor local...'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          Alignment = taCenter
          StyleElements = []
        end
    end
  end
end
