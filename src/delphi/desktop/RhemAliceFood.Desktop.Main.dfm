object MainForm: TMainForm
  Left = 0
  Top = 0
  Caption = 'RhemAlice-Food - Administrativo'
  ClientHeight = 760
  ClientWidth = 1544
  Color = clBtnFace
  Constraints.MinHeight = 680
  Constraints.MinWidth = 1180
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
  OnKeyDown = FormKeyDown
  TextHeight = 17
  object PanelSidebar: TPanel
    Left = 0
    Top = 0
    Width = 232
    Height = 737
    Align = alLeft
    BevelOuter = bvNone
    Color = 2958102
    ParentBackground = False
    ShowCaption = False
    TabOrder = 0
    StyleElements = [seFont, seBorder]
    ExplicitHeight = 729
    object LabelGroup0: TLabel
      AlignWithMargins = True
      Left = 20
      Top = 76
      Width = 204
      Height = 28
      Margins.Left = 20
      Margins.Top = 12
      Margins.Right = 8
      Margins.Bottom = 2
      Align = alTop
      AutoSize = False
      Caption = 'PRINCIPAL'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 9139300
      Font.Height = -11
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
      StyleElements = []
      ExplicitTop = 64
      ExplicitWidth = 180
    end
    object LabelGroup1: TLabel
      AlignWithMargins = True
      Left = 20
      Top = 198
      Width = 204
      Height = 28
      Margins.Left = 20
      Margins.Top = 12
      Margins.Right = 8
      Margins.Bottom = 2
      Align = alTop
      AutoSize = False
      Caption = 'GEST'#195'O'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 9139300
      Font.Height = -11
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
      StyleElements = []
      ExplicitTop = 194
      ExplicitWidth = 180
    end
    object LabelGroup2: TLabel
      AlignWithMargins = True
      Left = 20
      Top = 440
      Width = 204
      Height = 28
      Margins.Left = 20
      Margins.Top = 12
      Margins.Right = 8
      Margins.Bottom = 2
      Align = alTop
      AutoSize = False
      Caption = 'SISTEMA'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 9139300
      Font.Height = -11
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
      StyleElements = []
      ExplicitTop = 324
      ExplicitWidth = 180
    end
    object PanelBrand: TPanel
      Left = 0
      Top = 0
      Width = 232
      Height = 64
      Align = alTop
      BevelOuter = bvNone
      Color = 2958102
      ParentBackground = False
      ShowCaption = False
      TabOrder = 0
      StyleElements = [seFont, seBorder]
      object LabelBrandName: TLabel
        Left = 62
        Top = 14
        Width = 116
        Height = 20
        Caption = 'RhemAlice-Food'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWhite
        Font.Height = -15
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
        StyleElements = []
      end
      object LabelBrandTag: TLabel
        Left = 62
        Top = 36
        Width = 74
        Height = 13
        Caption = 'Administrativo'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 14800331
        Font.Height = -11
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
      end
      object PanelBrandLogo: TPanel
        Left = 16
        Top = 14
        Width = 36
        Height = 36
        BevelOuter = bvNone
        Color = 7239183
        ParentBackground = False
        ShowCaption = False
        TabOrder = 0
        StyleElements = [seFont, seBorder]
        object VirtualImageBrand: TVirtualImage
          Left = 6
          Top = 6
          Width = 24
          Height = 24
          ImageCollection = IconsModule.ImageCollectionWhite
          ImageWidth = 0
          ImageHeight = 0
          ImageIndex = 11
          ImageName = 'utensils'
        end
      end
    end
    object NavDashboard: TPanel
      AlignWithMargins = True
      Left = 10
      Top = 108
      Width = 212
      Height = 36
      Cursor = crHandPoint
      Hint = 'Dashboard'
      Margins.Left = 10
      Margins.Top = 2
      Margins.Right = 10
      Margins.Bottom = 2
      Align = alTop
      BevelOuter = bvNone
      Caption = 'Dashboard'
      Color = 2958102
      ParentBackground = False
      ShowCaption = False
      TabOrder = 1
      StyleElements = [seFont, seBorder]
      OnClick = NavigationItemClick
      OnMouseEnter = NavigationItemEnter
      OnMouseLeave = NavigationItemLeave
      object VirtualImageNavDashboard: TVirtualImage
        Left = 12
        Top = 8
        Width = 20
        Height = 20
        Hint = 'Dashboard'
        ImageCollection = IconsModule.ImageCollectionLight
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = 0
        ImageName = 'dashboard'
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
      object LabelNavDashboard: TLabel
        Left = 44
        Top = 9
        Width = 65
        Height = 17
        Cursor = crHandPoint
        Caption = 'Dashboard'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 14800331
        Font.Height = -13
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
    end
    object NavFloor: TPanel
      Tag = 1
      AlignWithMargins = True
      Left = 10
      Top = 148
      Width = 212
      Height = 36
      Cursor = crHandPoint
      Hint = 'Sal'#227'o e mesas'
      Margins.Left = 10
      Margins.Top = 2
      Margins.Right = 10
      Margins.Bottom = 2
      Align = alTop
      BevelOuter = bvNone
      Caption = 'Sal'#227'o e mesas'
      Color = 2958102
      ParentBackground = False
      ShowCaption = False
      TabOrder = 2
      StyleElements = [seFont, seBorder]
      OnClick = NavigationItemClick
      OnMouseEnter = NavigationItemEnter
      OnMouseLeave = NavigationItemLeave
      object VirtualImageNavFloor: TVirtualImage
        Tag = 1
        Left = 12
        Top = 8
        Width = 20
        Height = 20
        Hint = 'Sal'#227'o e mesas'
        ImageCollection = IconsModule.ImageCollectionLight
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = 1
        ImageName = 'floor'
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
      object LabelNavFloor: TLabel
        Tag = 1
        Left = 44
        Top = 9
        Width = 84
        Height = 17
        Cursor = crHandPoint
        Caption = 'Sal'#227'o e mesas'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 14800331
        Font.Height = -13
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
    end
    object NavOrders: TPanel
      Tag = 7
      AlignWithMargins = True
      Left = 10
      Top = 270
      Width = 212
      Height = 36
      Cursor = crHandPoint
      Hint = 'Pedidos'
      Margins.Left = 10
      Margins.Top = 2
      Margins.Right = 10
      Margins.Bottom = 2
      Align = alTop
      BevelOuter = bvNone
      Caption = 'Pedidos'
      Color = 2958102
      ParentBackground = False
      ShowCaption = False
      TabOrder = 7
      StyleElements = [seFont, seBorder]
      OnClick = NavigationItemClick
      OnMouseEnter = NavigationItemEnter
      OnMouseLeave = NavigationItemLeave
      object VirtualImageNavOrders: TVirtualImage
        Tag = 7
        Left = 12
        Top = 8
        Width = 20
        Height = 20
        Hint = 'Pedidos'
        ImageCollection = IconsModule.ImageCollectionLight
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = 15
        ImageName = 'orders'
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
      object LabelNavOrders: TLabel
        Tag = 7
        Left = 44
        Top = 9
        Width = 47
        Height = 17
        Cursor = crHandPoint
        Caption = 'Pedidos'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 14800331
        Font.Height = -13
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
    end
    object NavCash: TPanel
      Tag = 6
      AlignWithMargins = True
      Left = 10
      Top = 230
      Width = 212
      Height = 36
      Cursor = crHandPoint
      Hint = 'Caixa'
      Margins.Left = 10
      Margins.Top = 2
      Margins.Right = 10
      Margins.Bottom = 2
      Align = alTop
      BevelOuter = bvNone
      Caption = 'Caixa'
      Color = 2958102
      ParentBackground = False
      ShowCaption = False
      TabOrder = 8
      StyleElements = [seFont, seBorder]
      OnClick = NavigationItemClick
      OnMouseEnter = NavigationItemEnter
      OnMouseLeave = NavigationItemLeave
      object VirtualImageNavCash: TVirtualImage
        Tag = 6
        Left = 12
        Top = 8
        Width = 20
        Height = 20
        Hint = 'Caixa'
        ImageCollection = IconsModule.ImageCollectionLight
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = 14
        ImageName = 'revenue'
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
      object LabelNavCash: TLabel
        Tag = 6
        Left = 44
        Top = 9
        Width = 31
        Height = 17
        Cursor = crHandPoint
        Caption = 'Caixa'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 14800331
        Font.Height = -13
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
    end
    object NavPrinting: TPanel
      Tag = 8
      AlignWithMargins = True
      Left = 10
      Top = 310
      Width = 212
      Height = 36
      Cursor = crHandPoint
      Hint = 'Impress'#227'o'
      Margins.Left = 10
      Margins.Top = 2
      Margins.Right = 10
      Margins.Bottom = 2
      Align = alTop
      BevelOuter = bvNone
      Caption = 'Impress'#227'o'
      Color = 2958102
      ParentBackground = False
      ShowCaption = False
      TabOrder = 9
      StyleElements = [seFont, seBorder]
      OnClick = NavigationItemClick
      OnMouseEnter = NavigationItemEnter
      OnMouseLeave = NavigationItemLeave
      object VirtualImageNavPrinting: TVirtualImage
        Tag = 8
        Left = 12
        Top = 8
        Width = 20
        Height = 20
        Hint = 'Impress'#227'o'
        ImageCollection = IconsModule.ImageCollectionLight
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = 20
        ImageName = 'printer'
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
      object LabelNavPrinting: TLabel
        Tag = 8
        Left = 44
        Top = 9
        Width = 61
        Height = 17
        Cursor = crHandPoint
        Caption = 'Impress'#227'o'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 14800331
        Font.Height = -13
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
    end
    object NavCatalog: TPanel
      Tag = 2
      AlignWithMargins = True
      Left = 10
      Top = 350
      Width = 212
      Height = 36
      Cursor = crHandPoint
      Hint = 'Cat'#225'logo'
      Margins.Left = 10
      Margins.Top = 2
      Margins.Right = 10
      Margins.Bottom = 2
      Align = alTop
      BevelOuter = bvNone
      Caption = 'Cat'#225'logo'
      Color = 2958102
      ParentBackground = False
      ShowCaption = False
      TabOrder = 3
      StyleElements = [seFont, seBorder]
      OnClick = NavigationItemClick
      OnMouseEnter = NavigationItemEnter
      OnMouseLeave = NavigationItemLeave
      object VirtualImageNavCatalog: TVirtualImage
        Tag = 2
        Left = 12
        Top = 8
        Width = 20
        Height = 20
        Hint = 'Cat'#225'logo'
        ImageCollection = IconsModule.ImageCollectionLight
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = 2
        ImageName = 'catalog'
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
      object LabelNavCatalog: TLabel
        Tag = 2
        Left = 44
        Top = 9
        Width = 53
        Height = 17
        Cursor = crHandPoint
        Caption = 'Cat'#225'logo'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 14800331
        Font.Height = -13
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
    end
    object NavMenus: TPanel
      Tag = 3
      AlignWithMargins = True
      Left = 10
      Top = 390
      Width = 212
      Height = 36
      Cursor = crHandPoint
      Hint = 'Card'#225'pios e pre'#231'os'
      Margins.Left = 10
      Margins.Top = 2
      Margins.Right = 10
      Margins.Bottom = 2
      Align = alTop
      BevelOuter = bvNone
      Caption = 'Card'#225'pios e pre'#231'os'
      Color = 2958102
      ParentBackground = False
      ShowCaption = False
      TabOrder = 4
      StyleElements = [seFont, seBorder]
      OnClick = NavigationItemClick
      OnMouseEnter = NavigationItemEnter
      OnMouseLeave = NavigationItemLeave
      object VirtualImageNavMenus: TVirtualImage
        Tag = 3
        Left = 12
        Top = 8
        Width = 20
        Height = 20
        Hint = 'Card'#225'pios e pre'#231'os'
        ImageCollection = IconsModule.ImageCollectionLight
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = 3
        ImageName = 'menus'
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
      object LabelNavMenus: TLabel
        Tag = 3
        Left = 44
        Top = 9
        Width = 115
        Height = 17
        Cursor = crHandPoint
        Caption = 'Card'#225'pios e pre'#231'os'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 14800331
        Font.Height = -13
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
    end
    object NavOrganization: TPanel
      Tag = 4
      AlignWithMargins = True
      Left = 10
      Top = 472
      Width = 212
      Height = 36
      Cursor = crHandPoint
      Hint = 'Organiza'#231#227'o'
      Margins.Left = 10
      Margins.Top = 2
      Margins.Right = 10
      Margins.Bottom = 2
      Align = alTop
      BevelOuter = bvNone
      Caption = 'Organiza'#231#227'o'
      Color = 2958102
      ParentBackground = False
      ShowCaption = False
      TabOrder = 5
      StyleElements = [seFont, seBorder]
      OnClick = NavigationItemClick
      OnMouseEnter = NavigationItemEnter
      OnMouseLeave = NavigationItemLeave
      object VirtualImageNavOrganization: TVirtualImage
        Tag = 4
        Left = 12
        Top = 8
        Width = 20
        Height = 20
        Hint = 'Organiza'#231#227'o'
        ImageCollection = IconsModule.ImageCollectionLight
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = 4
        ImageName = 'organization'
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
      object LabelNavOrganization: TLabel
        Tag = 4
        Left = 44
        Top = 9
        Width = 74
        Height = 17
        Cursor = crHandPoint
        Caption = 'Organiza'#231#227'o'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 14800331
        Font.Height = -13
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
    end
    object NavUsers: TPanel
      Tag = 5
      AlignWithMargins = True
      Left = 10
      Top = 512
      Width = 212
      Height = 36
      Cursor = crHandPoint
      Hint = 'Usu'#225'rios e perfis'
      Margins.Left = 10
      Margins.Top = 2
      Margins.Right = 10
      Margins.Bottom = 2
      Align = alTop
      BevelOuter = bvNone
      Caption = 'Usu'#225'rios e perfis'
      Color = 2958102
      ParentBackground = False
      ShowCaption = False
      TabOrder = 6
      StyleElements = [seFont, seBorder]
      OnClick = NavigationItemClick
      OnMouseEnter = NavigationItemEnter
      OnMouseLeave = NavigationItemLeave
      object VirtualImageNavUsers: TVirtualImage
        Tag = 5
        Left = 12
        Top = 8
        Width = 20
        Height = 20
        Hint = 'Usu'#225'rios e perfis'
        ImageCollection = IconsModule.ImageCollectionLight
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = 5
        ImageName = 'users'
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
      object LabelNavUsers: TLabel
        Tag = 5
        Left = 44
        Top = 9
        Width = 99
        Height = 17
        Cursor = crHandPoint
        Caption = 'Usu'#225'rios e perfis'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 14800331
        Font.Height = -13
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        OnClick = NavigationItemClick
        OnMouseEnter = NavigationItemEnter
      end
    end
    object NavLogout: TPanel
      AlignWithMargins = True
      Left = 10
      Top = 695
      Width = 212
      Height = 36
      Cursor = crHandPoint
      Hint = 'Sair'
      Margins.Left = 10
      Margins.Top = 2
      Margins.Right = 10
      Margins.Bottom = 6
      Align = alBottom
      BevelOuter = bvNone
      Caption = 'Sair'
      Color = 2958102
      ParentBackground = False
      ShowCaption = False
      TabOrder = 10
      StyleElements = [seFont, seBorder]
      OnClick = NavLogoutClick
      OnMouseEnter = NavigationItemEnter
      OnMouseLeave = NavigationItemLeave
      ExplicitTop = 687
      object VirtualImageNavLogout: TVirtualImage
        Left = 12
        Top = 8
        Width = 20
        Height = 20
        Hint = 'Sair'
        ImageCollection = IconsModule.ImageCollectionLight
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = 7
        ImageName = 'logout'
        OnClick = NavLogoutClick
      end
      object LabelNavLogout: TLabel
        Left = 44
        Top = 9
        Width = 22
        Height = 17
        Cursor = crHandPoint
        Caption = 'Sair'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 14800331
        Font.Height = -13
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        OnClick = NavLogoutClick
      end
    end
    object NavCollapse: TPanel
      AlignWithMargins = True
      Left = 10
      Top = 655
      Width = 212
      Height = 36
      Cursor = crHandPoint
      Hint = 'Recolher menu'
      Margins.Left = 10
      Margins.Top = 2
      Margins.Right = 10
      Margins.Bottom = 2
      Align = alBottom
      BevelOuter = bvNone
      Caption = 'Recolher menu'
      Color = 2958102
      ParentBackground = False
      ShowCaption = False
      TabOrder = 11
      StyleElements = [seFont, seBorder]
      OnClick = NavCollapseClick
      OnMouseEnter = NavigationItemEnter
      OnMouseLeave = NavigationItemLeave
      ExplicitTop = 647
      object VirtualImageNavCollapse: TVirtualImage
        Left = 12
        Top = 8
        Width = 20
        Height = 20
        Hint = 'Recolher menu'
        ImageCollection = IconsModule.ImageCollectionLight
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = 22
        ImageName = 'collapse'
        OnClick = NavCollapseClick
      end
      object LabelNavCollapse: TLabel
        Left = 44
        Top = 9
        Width = 87
        Height = 17
        Cursor = crHandPoint
        Caption = 'Recolher menu'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 14800331
        Font.Height = -13
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        OnClick = NavCollapseClick
      end
    end
  end
  object PanelContent: TPanel
    Left = 232
    Top = 0
    Width = 1312
    Height = 737
    Align = alClient
    BevelOuter = bvNone
    ParentBackground = False
    ShowCaption = False
    TabOrder = 1
    StyleElements = [seFont, seBorder]
    ExplicitWidth = 1048
    object PanelHeader: TPanel
      Left = 0
      Top = 0
      Width = 1312
      Height = 64
      Align = alTop
      BevelOuter = bvNone
      Padding.Left = 24
      Padding.Top = 10
      Padding.Right = 16
      Padding.Bottom = 10
      ParentBackground = False
      ShowCaption = False
      TabOrder = 0
      StyleElements = [seFont, seBorder]
      ExplicitWidth = 1046
      object PanelUser: TPanel
        Left = 1120
        Top = 10
        Width = 176
        Height = 44
        Align = alRight
        BevelOuter = bvNone
        Padding.Left = 8
        ParentBackground = False
        ParentColor = True
        ShowCaption = False
        TabOrder = 5
        StyleElements = [seFont, seBorder]
        ExplicitLeft = 854
        DesignSize = (
          176
          44)
        object VirtualImageUser: TVirtualImage
          Left = 0
          Top = 12
          Width = 20
          Height = 20
          ImageCollection = IconsModule.ImageCollectionAccent
          ImageWidth = 0
          ImageHeight = 0
          ImageIndex = -1
          ImageName = 'user'
        end
        object LabelUserName: TLabel
          Left = 28
          Top = 2
          Width = 148
          Height = 19
          Anchors = [akLeft, akTop, akRight]
          AutoSize = False
          EllipsisPosition = epEndEllipsis
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Segoe UI'
          Font.Style = [fsBold]
          ParentFont = False
        end
        object LabelUserRole: TLabel
          Left = 28
          Top = 22
          Width = 148
          Height = 17
          Anchors = [akLeft, akTop, akRight]
          AutoSize = False
          EllipsisPosition = epEndEllipsis
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -11
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
        end
      end
      object PanelNotifications: TPanel
        Left = 1076
        Top = 10
        Width = 44
        Height = 44
        Cursor = crHandPoint
        Hint = 'Notifica'#231#245'es (nenhuma: m'#243'dulo ainda n'#227'o dispon'#237'vel)'
        Align = alRight
        BevelOuter = bvNone
        Caption = 'Notifica'#231#245'es (nenhuma: m'#243'dulo ainda n'#227'o dispon'#237'vel)'
        ParentBackground = False
        ParentColor = True
        ShowCaption = False
        TabOrder = 4
        StyleElements = [seFont, seBorder]
        OnClick = ButtonNotificationsClick
        ExplicitLeft = 810
        object VirtualImageNotifications: TVirtualImage
          Left = 12
          Top = 12
          Width = 20
          Height = 20
          Cursor = crHandPoint
          Hint = 'Notifica'#231#245'es (nenhuma: m'#243'dulo ainda n'#227'o dispon'#237'vel)'
          ImageCollection = IconsModule.ImageCollectionDark
          ImageWidth = 0
          ImageHeight = 0
          ImageIndex = -1
          ImageName = 'bell'
          OnClick = ButtonNotificationsClick
        end
      end
      object PanelTheme: TPanel
        Left = 1032
        Top = 10
        Width = 44
        Height = 44
        Cursor = crHandPoint
        Hint = 'Alternar tema claro/escuro'
        Align = alRight
        BevelOuter = bvNone
        Caption = 'Alternar tema claro/escuro'
        ParentBackground = False
        ParentColor = True
        ShowCaption = False
        TabOrder = 3
        StyleElements = [seFont, seBorder]
        OnClick = ButtonThemeClick
        ExplicitLeft = 766
        object VirtualImageTheme: TVirtualImage
          Left = 12
          Top = 12
          Width = 20
          Height = 20
          Cursor = crHandPoint
          Hint = 'Alternar tema claro/escuro'
          ImageCollection = IconsModule.ImageCollectionDark
          ImageWidth = 0
          ImageHeight = 0
          ImageIndex = -1
          ImageName = 'moon'
          OnClick = ButtonThemeClick
        end
      end
      object PanelStyle: TPanel
        Left = 880
        Top = 10
        Width = 152
        Height = 44
        Align = alRight
        BevelOuter = bvNone
        Padding.Right = 12
        ParentBackground = False
        ParentColor = True
        ShowCaption = False
        TabOrder = 2
        StyleElements = [seFont, seBorder]
        ExplicitLeft = 614
        object LabelStyle: TLabel
          Left = 0
          Top = 0
          Width = 140
          Height = 13
          Align = alTop
          Caption = 'Estilo'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -11
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          ExplicitWidth = 28
        end
        object ComboBoxStyle: TComboBox
          AlignWithMargins = True
          Left = 0
          Top = 15
          Width = 140
          Height = 25
          Hint = 'Estilo VCL instalado (prefer'#234'ncia local)'
          Margins.Left = 0
          Margins.Top = 2
          Margins.Right = 0
          Margins.Bottom = 0
          Align = alTop
          Style = csDropDownList
          Enabled = False
          TabOrder = 0
          OnChange = ComboBoxStyleChange
        end
      end
      object PanelEstablishment: TPanel
        Left = 688
        Top = 10
        Width = 192
        Height = 44
        Align = alRight
        BevelOuter = bvNone
        Padding.Right = 12
        ParentBackground = False
        ParentColor = True
        ShowCaption = False
        TabOrder = 1
        StyleElements = [seFont, seBorder]
        ExplicitLeft = 422
        object LabelEstablishment: TLabel
          Left = 0
          Top = 0
          Width = 180
          Height = 13
          Align = alTop
          Caption = 'Estabelecimento'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -11
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          ExplicitWidth = 84
        end
        object ComboBoxEstablishment: TComboBox
          AlignWithMargins = True
          Left = 0
          Top = 15
          Width = 180
          Height = 25
          Hint = 'Estabelecimento (filial) em uso'
          Margins.Left = 0
          Margins.Top = 2
          Margins.Right = 0
          Margins.Bottom = 0
          Align = alTop
          Style = csDropDownList
          Enabled = False
          TabOrder = 0
          OnChange = ComboBoxEstablishmentChange
        end
      end
      object PanelCompany: TPanel
        Left = 496
        Top = 10
        Width = 192
        Height = 44
        Align = alRight
        BevelOuter = bvNone
        Padding.Right = 12
        ParentBackground = False
        ParentColor = True
        ShowCaption = False
        TabOrder = 0
        StyleElements = [seFont, seBorder]
        ExplicitLeft = 230
        object LabelCompany: TLabel
          Left = 0
          Top = 0
          Width = 180
          Height = 13
          Align = alTop
          Caption = 'Empresa'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -11
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          ExplicitWidth = 43
        end
        object ComboBoxCompany: TComboBox
          AlignWithMargins = True
          Left = 0
          Top = 15
          Width = 180
          Height = 25
          Hint = 'Empresa em uso'
          Margins.Left = 0
          Margins.Top = 2
          Margins.Right = 0
          Margins.Bottom = 0
          Align = alTop
          Style = csDropDownList
          Enabled = False
          TabOrder = 0
          OnChange = ComboBoxCompanyChange
        end
      end
      object PanelHeaderTitle: TPanel
        Left = 24
        Top = 10
        Width = 472
        Height = 44
        Align = alClient
        BevelOuter = bvNone
        ParentBackground = False
        ParentColor = True
        ShowCaption = False
        TabOrder = 6
        StyleElements = [seFont, seBorder]
        ExplicitWidth = 206
        object LabelPageTitle: TLabel
          Left = 0
          Top = 0
          Width = 472
          Height = 22
          Align = alTop
          AutoSize = False
          Caption = 'Dashboard'
          EllipsisPosition = epEndEllipsis
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -15
          Font.Name = 'Segoe UI'
          Font.Style = [fsBold]
          ParentFont = False
          ExplicitWidth = 200
        end
        object LabelPageContext: TLabel
          Left = 0
          Top = 22
          Width = 472
          Height = 18
          Align = alTop
          AutoSize = False
          EllipsisPosition = epEndEllipsis
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          ExplicitWidth = 200
        end
      end
    end
    object PanelHost: TPanel
      Left = 0
      Top = 64
      Width = 1312
      Height = 673
      Align = alClient
      BevelOuter = bvNone
      ParentBackground = False
      ShowCaption = False
      TabOrder = 1
      StyleElements = [seFont, seBorder]
      ExplicitWidth = 1048
      inline DashboardFrame: TDashboardFrame
        Left = 0
        Top = 0
        Width = 1312
        Height = 673
        Align = alClient
        TabOrder = 0
        ExplicitWidth = 1046
        ExplicitHeight = 665
        inherited PanelPage: TPanel
          Width = 1312
          StyleElements = [seFont, seBorder]
          ExplicitWidth = 1046
          ExplicitHeight = 665
          inherited PanelHead: TPanel
            Width = 1280
            StyleElements = [seFont, seBorder]
            ExplicitWidth = 1014
            inherited LabelTitle: TLabel
              StyleElements = [seFont, seClient, seBorder]
            end
            inherited LabelSubtitle: TLabel
              StyleElements = [seFont, seClient, seBorder]
            end
            inherited LabelDemoBadge: TLabel
              Left = 784
              StyleElements = [seFont, seClient, seBorder]
            end
            inherited CheckBoxDemo: TCheckBox
              Left = 1016
              ExplicitLeft = 750
            end
            inherited ComboBoxPeriod: TComboBox
              Left = 1172
              Height = 25
              StyleElements = [seFont, seClient, seBorder]
              ExplicitLeft = 906
              ExplicitHeight = 25
            end
          end
          inherited PanelShortcuts: TPanel
            Width = 1280
            StyleElements = [seFont, seBorder]
            ExplicitTop = 597
            ExplicitWidth = 1014
            inherited LabelShortcuts: TLabel
              StyleElements = [seFont, seClient, seBorder]
            end
            inherited PanelShortcutProduct: TPanel
              StyleElements = [seFont, seBorder]
              inherited PanelShortcutProductBody: TPanel
                StyleElements = [seFont, seBorder]
                inherited LabelShortcutProduct: TLabel
                  StyleElements = [seFont, seClient, seBorder]
                end
              end
            end
            inherited PanelShortcutTable: TPanel
              StyleElements = [seFont, seBorder]
              inherited PanelShortcutTableBody: TPanel
                StyleElements = [seFont, seBorder]
                inherited LabelShortcutTable: TLabel
                  StyleElements = [seFont, seClient, seBorder]
                end
              end
            end
            inherited PanelShortcutMenu: TPanel
              StyleElements = [seFont, seBorder]
              inherited PanelShortcutMenuBody: TPanel
                StyleElements = [seFont, seBorder]
                inherited LabelShortcutMenu: TLabel
                  StyleElements = [seFont, seClient, seBorder]
                end
              end
            end
            inherited PanelShortcutUser: TPanel
              StyleElements = [seFont, seBorder]
              inherited PanelShortcutUserBody: TPanel
                StyleElements = [seFont, seBorder]
                inherited LabelShortcutUser: TLabel
                  StyleElements = [seFont, seClient, seBorder]
                end
              end
            end
          end
          inherited GridPanelKpis: TGridPanel
            Width = 1292
            ControlCollection = <
              item
                Column = 0
                Control = DashboardFrame.PanelCardKpiRevenue
                Row = 0
              end
              item
                Column = 1
                Control = DashboardFrame.PanelCardKpiOrders
                Row = 0
              end
              item
                Column = 2
                Control = DashboardFrame.PanelCardKpiOccupancy
                Row = 0
              end
              item
                Column = 3
                Control = DashboardFrame.PanelCardKpiTicket
                Row = 0
              end>
            StyleElements = [seFont, seBorder]
            ExplicitWidth = 1026
            inherited PanelCardKpiRevenue: TPanel
              Width = 311
              StyleElements = [seFont, seBorder]
              ExplicitWidth = 311
              inherited PanelCardKpiRevenueBody: TPanel
                Width = 309
                StyleElements = [seFont, seBorder]
                ExplicitWidth = 309
                inherited LabelKpiRevenueTitle: TLabel
                  StyleElements = [seFont, seClient, seBorder]
                end
                inherited VirtualImageKpiRevenue: TVirtualImage
                  Left = 552
                end
                inherited LabelKpiRevenueValue: TLabel
                  StyleElements = [seFont, seClient, seBorder]
                end
                inherited LabelKpiRevenueDetail: TLabel
                  Width = 572
                  StyleElements = [seFont, seClient, seBorder]
                end
              end
            end
            inherited PanelCardKpiOrders: TPanel
              Left = 329
              Width = 311
              StyleElements = [seFont, seBorder]
              ExplicitLeft = 329
              ExplicitWidth = 311
              inherited PanelCardKpiOrdersBody: TPanel
                Width = 309
                StyleElements = [seFont, seBorder]
                ExplicitWidth = 309
                inherited LabelKpiOrdersTitle: TLabel
                  StyleElements = [seFont, seClient, seBorder]
                end
                inherited VirtualImageKpiOrders: TVirtualImage
                  Left = 552
                end
                inherited LabelKpiOrdersValue: TLabel
                  StyleElements = [seFont, seClient, seBorder]
                end
                inherited LabelKpiOrdersDetail: TLabel
                  Width = 572
                  StyleElements = [seFont, seClient, seBorder]
                end
              end
            end
            inherited PanelCardKpiOccupancy: TPanel
              Left = 652
              Width = 311
              StyleElements = [seFont, seBorder]
              ExplicitLeft = 652
              ExplicitWidth = 311
              inherited PanelCardKpiOccupancyBody: TPanel
                Width = 309
                StyleElements = [seFont, seBorder]
                ExplicitWidth = 309
                inherited LabelKpiOccupancyTitle: TLabel
                  StyleElements = [seFont, seClient, seBorder]
                end
                inherited VirtualImageKpiOccupancy: TVirtualImage
                  Left = 552
                end
                inherited LabelKpiOccupancyValue: TLabel
                  StyleElements = [seFont, seClient, seBorder]
                end
                inherited LabelKpiOccupancyDetail: TLabel
                  Width = 572
                  StyleElements = [seFont, seClient, seBorder]
                end
              end
            end
            inherited PanelCardKpiTicket: TPanel
              Left = 975
              Width = 311
              StyleElements = [seFont, seBorder]
              ExplicitLeft = 975
              ExplicitWidth = 311
              inherited PanelCardKpiTicketBody: TPanel
                Width = 309
                StyleElements = [seFont, seBorder]
                ExplicitWidth = 309
                inherited LabelKpiTicketTitle: TLabel
                  StyleElements = [seFont, seClient, seBorder]
                end
                inherited VirtualImageKpiTicket: TVirtualImage
                  Left = 552
                end
                inherited LabelKpiTicketValue: TLabel
                  StyleElements = [seFont, seClient, seBorder]
                end
                inherited LabelKpiTicketDetail: TLabel
                  Width = 572
                  StyleElements = [seFont, seClient, seBorder]
                end
              end
            end
          end
          inherited GridPanelBody: TGridPanel
            Width = 1292
            ControlCollection = <
              item
                Column = 0
                Control = DashboardFrame.GridPanelCharts
                Row = 0
              end
              item
                Column = 0
                Control = DashboardFrame.GridPanelOperations
                Row = 1
              end>
            StyleElements = [seFont, seBorder]
            ExplicitWidth = 1026
            ExplicitHeight = 419
            inherited GridPanelCharts: TGridPanel
              Width = 1292
              ControlCollection = <
                item
                  Column = 0
                  Control = DashboardFrame.PanelCardSales
                  Row = 0
                end
                item
                  Column = 1
                  Control = DashboardFrame.PanelCardChannels
                  Row = 0
                end>
              StyleElements = [seFont, seBorder]
              ExplicitWidth = 1292
              inherited PanelCardSales: TPanel
                Width = 789
                StyleElements = [seFont, seBorder]
                ExplicitWidth = 789
                inherited PanelCardSalesBody: TPanel
                  Width = 787
                  StyleElements = [seFont, seBorder]
                  ExplicitWidth = 787
                  inherited LabelSalesEmpty: TLabel
                    Width = 787
                    StyleElements = [seFont, seClient, seBorder]
                  end
                  inherited PanelCardSalesHead: TPanel
                    Width = 787
                    StyleElements = [seFont, seBorder]
                    ExplicitWidth = 787
                    inherited LabelCardSalesTitle: TLabel
                      StyleElements = [seFont, seClient, seBorder]
                    end
                    inherited LabelCardSalesNote: TLabel
                      Left = 930
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited ChartSales: TChart
                    Width = 771
                    ExplicitTop = 44
                    ExplicitWidth = 771
                    ExplicitHeight = 148
                  end
                end
              end
              inherited PanelCardChannels: TPanel
                Left = 807
                Width = 479
                StyleElements = [seFont, seBorder]
                ExplicitLeft = 807
                ExplicitWidth = 479
                inherited PanelCardChannelsBody: TPanel
                  Width = 477
                  StyleElements = [seFont, seBorder]
                  ExplicitWidth = 477
                  inherited LabelChannelsEmpty: TLabel
                    Width = 477
                    StyleElements = [seFont, seClient, seBorder]
                  end
                  inherited PanelCardChannelsHead: TPanel
                    Width = 477
                    StyleElements = [seFont, seBorder]
                    ExplicitWidth = 477
                    inherited LabelCardChannelsTitle: TLabel
                      StyleElements = [seFont, seClient, seBorder]
                    end
                    inherited LabelCardChannelsNote: TLabel
                      Left = 374
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited ChartChannels: TChart
                    Width = 461
                    ExplicitTop = 44
                    ExplicitWidth = 461
                    ExplicitHeight = 148
                  end
                end
              end
            end
            inherited GridPanelOperations: TGridPanel
              Width = 1292
              ControlCollection = <
                item
                  Column = 0
                  Control = DashboardFrame.PanelCardTables
                  Row = 0
                end
                item
                  Column = 1
                  Control = DashboardFrame.PanelCardOrders
                  Row = 0
                end>
              StyleElements = [seFont, seBorder]
              ExplicitWidth = 1292
              inherited PanelCardTables: TPanel
                Width = 699
                StyleElements = [seFont, seBorder]
                ExplicitWidth = 699
                inherited PanelCardTablesBody: TPanel
                  Width = 697
                  StyleElements = [seFont, seBorder]
                  ExplicitWidth = 697
                  inherited LabelTablesLegend: TLabel
                    Width = 671
                    StyleElements = [seFont, seClient, seBorder]
                  end
                  inherited PanelCardTablesHead: TPanel
                    Width = 697
                    StyleElements = [seFont, seBorder]
                    ExplicitWidth = 697
                    inherited LabelCardTablesTitle: TLabel
                      StyleElements = [seFont, seClient, seBorder]
                    end
                    inherited LabelCardTablesNote: TLabel
                      Left = 768
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited ScrollBoxTables: TScrollBox
                    Width = 673
                    ExplicitWidth = 673
                    ExplicitHeight = 123
                    inherited FlowPanelTables: TFlowPanel
                      Width = 673
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitWidth = 673
                    end
                  end
                end
              end
              inherited PanelCardOrders: TPanel
                Left = 717
                Width = 569
                StyleElements = [seFont, seBorder]
                ExplicitLeft = 717
                ExplicitWidth = 569
                inherited PanelCardOrdersBody: TPanel
                  Width = 567
                  StyleElements = [seFont, seBorder]
                  ExplicitWidth = 567
                  inherited LabelOrdersEmpty: TLabel
                    Width = 567
                    StyleElements = [seFont, seClient, seBorder]
                  end
                  inherited PanelCardOrdersHead: TPanel
                    Width = 567
                    StyleElements = [seFont, seBorder]
                    ExplicitWidth = 567
                    inherited LabelCardOrdersTitle: TLabel
                      StyleElements = [seFont, seClient, seBorder]
                    end
                    inherited LabelCardOrdersNote: TLabel
                      Left = 536
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited ListViewOrders: TListView
                    Width = 543
                    ExplicitWidth = 543
                    ExplicitHeight = 143
                  end
                end
              end
            end
          end
        end
      end
      inline FloorFrame: TFloorFrame
        Left = 0
        Top = 0
        Width = 1312
        Height = 673
        Align = alClient
        TabOrder = 1
        Visible = False
        ExplicitWidth = 1048
        ExplicitHeight = 673
        inherited PageBody: TRhemCard
          Width = 1312
          Height = 673
          ExplicitWidth = 1046
          ExplicitHeight = 665
          inherited HeaderCard: TRhemCard
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            ExplicitWidth = 998
            inherited ButtonHeaderNew: TRhemButton
              Left = 1076
              Top = 26
              Height = 20
              ExplicitLeft = 810
              ExplicitTop = 26
              ExplicitHeight = 20
            end
          end
          inherited MetricsRow: TRhemCard
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            ExplicitWidth = 998
            inherited MetricRooms: TRhemCard
              Left = 16
              Top = 16
              Height = 60
              ExplicitLeft = 16
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricActiveRooms: TRhemCard
              Left = 264
              Top = 16
              Height = 60
              ExplicitLeft = 264
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricTables: TRhemCard
              Left = 512
              Top = 16
              Height = 60
              ExplicitLeft = 512
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricSeats: TRhemCard
              Left = 760
              Top = 16
              Height = 60
              ExplicitLeft = 760
              ExplicitTop = 16
              ExplicitHeight = 60
            end
          end
          inherited TabsMain: TRhemTabBar
            Width = 1264
            ExplicitTop = 172
            ExplicitWidth = 998
          end
          inherited FooterBar: TRhemCard
            Top = 637
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            Padding.Bottom = 16
            ExplicitTop = 629
            ExplicitWidth = 998
            inherited LabelMessage: TLabel
              Left = 16
              Top = 16
              Width = 1232
              StyleElements = [seFont, seClient, seBorder]
            end
          end
          inherited CardPanelMain: TCardPanel
            Width = 1264
            Height = 421
            StyleElements = [seFont, seClient, seBorder]
            ExplicitWidth = 998
            ExplicitHeight = 413
            inherited CardRooms: TCard
              Width = 1264
              Height = 421
              StyleElements = [seFont, seClient, seBorder]
              ExplicitWidth = 998
              ExplicitHeight = 413
              inherited RoomsBody: TRhemCard
                Width = 1264
                Height = 421
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                ExplicitWidth = 998
                ExplicitHeight = 413
                inherited RoomEditor: TRhemCard
                  Left = 908
                  Height = 389
                  ExplicitLeft = 642
                  ExplicitHeight = 381
                  inherited FieldRoomName: TRhemFormField
                    Top = 76
                    ExplicitTop = 76
                    inherited EditRoomName: TEdit
                      Top = 29
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitTop = 29
                    end
                  end
                  inherited FieldRoomPosition: TRhemFormField
                    Top = 146
                    ExplicitTop = 146
                    inherited EditRoomPosition: TEdit
                      Top = 29
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitTop = 29
                    end
                  end
                  inherited CheckRoomActive: TCheckBox
                    Top = 236
                    ExplicitTop = 236
                  end
                  inherited RoomEditorActions: TRhemCard
                    Top = 333
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitTop = 325
                    inherited ButtonRoomSave: TRhemButton
                      Left = 164
                      Top = 16
                      Height = 8
                      ExplicitLeft = 164
                      ExplicitTop = 16
                      ExplicitHeight = 8
                    end
                    inherited ButtonRoomCancel: TRhemButton
                      Left = 40
                      Top = 16
                      Height = 8
                      ExplicitLeft = 40
                      ExplicitTop = 16
                      ExplicitHeight = 8
                    end
                  end
                end
                inherited RoomList: TRhemCard
                  Left = 16
                  Width = 876
                  Height = 389
                  Padding.Top = 16
                  ExplicitLeft = 16
                  ExplicitWidth = 610
                  ExplicitHeight = 381
                  inherited RoomToolbar: TRhemCard
                    Top = 16
                    Width = 874
                    ExplicitTop = 16
                    ExplicitWidth = 608
                    inherited SearchRoom: TRhemSearchBox
                      Left = 242
                      Width = 440
                      ExplicitLeft = 242
                      ExplicitWidth = 174
                    end
                    inherited StatusRoom: TRhemTabBar
                      Left = 16
                      ExplicitLeft = 16
                    end
                    inherited ButtonRoomRefresh: TRhemButton
                      Left = 822
                      ExplicitLeft = 556
                    end
                    inherited ButtonRoomExport: TRhemButton
                      Left = 778
                      ExplicitLeft = 512
                    end
                    inherited ButtonRoomColumns: TRhemButton
                      Left = 734
                      ExplicitLeft = 468
                    end
                    inherited ButtonRoomFilter: TRhemButton
                      Left = 690
                      ExplicitLeft = 424
                    end
                  end
                  inherited PagerRoom: TRhemPagination
                    Top = 340
                    Width = 874
                    ExplicitTop = 332
                    ExplicitWidth = 608
                  end
                  inherited GridRoom: TRhemDataGrid
                    Top = 80
                    Width = 874
                    Height = 260
                    ExplicitTop = 80
                    ExplicitWidth = 874
                    ExplicitHeight = 260
                    Columns = <
                      item
                        Position = 0
                        Text = 'Ambiente'
                        Width = 488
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
                        MinWidth = 44
                        Options = [coAllowClick, coEnabled, coParentBidiMode, coParentColor, coShowDropMark, coVisible, coAllowFocus, coEditable, coStyleColor]
                        Position = 4
                        Width = 56
                        Kind = ckActions
                      end>
                  end
                end
              end
            end
            inherited CardTables: TCard
              StyleElements = [seFont, seClient, seBorder]
              inherited TablesBody: TRhemCard
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                inherited TableEditor: TRhemCard
                  Left = 716
                  Height = 476
                  ExplicitLeft = 716
                  ExplicitHeight = 476
                  inherited FieldTableRoom: TRhemFormField
                    inherited ComboTableRoom: TComboBox
                      Top = 28
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitTop = 28
                    end
                  end
                  inherited FieldTableIdentification: TRhemFormField
                    inherited EditTableIdentification: TEdit
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited TableNumbersRow: TRhemCard
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    inherited FieldTableCapacity: TRhemFormField
                      inherited EditTableCapacity: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldTablePosition: TRhemFormField
                      inherited EditTablePosition: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                  end
                  inherited TableEditorActions: TRhemCard
                    Top = 420
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                  end
                end
                inherited TableList: TRhemCard
                  Left = 16
                  Width = 684
                  Height = 476
                  Padding.Top = 16
                end
              end
            end
            inherited CardMap: TCard
              StyleElements = [seFont, seClient, seBorder]
              inherited MapBody: TRhemCard
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                inherited MapToolbar: TRhemCard
                  Padding.Left = 16
                  Padding.Right = 16
                end
              end
            end
          end
        end
      end
      inline CatalogFrame: TCatalogFrame
        Left = 0
        Top = 0
        Width = 1312
        Height = 673
        Align = alClient
        TabOrder = 2
        Visible = False
        ExplicitWidth = 1048
        ExplicitHeight = 673
        inherited PageBody: TRhemCard
          Width = 1312
          Height = 673
          ExplicitWidth = 1046
          ExplicitHeight = 665
          inherited HeaderCard: TRhemCard
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            ExplicitWidth = 998
            inherited ButtonHeaderNew: TRhemButton
              Left = 1076
              Top = 26
              Height = 20
              ExplicitLeft = 810
              ExplicitTop = 26
              ExplicitHeight = 20
            end
          end
          inherited MetricsRow: TRhemCard
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            ExplicitWidth = 998
            inherited MetricProducts: TRhemCard
              Left = 16
              Top = 16
              Height = 60
              ExplicitLeft = 16
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricActiveProducts: TRhemCard
              Left = 264
              Top = 16
              Height = 60
              ExplicitLeft = 264
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricImages: TRhemCard
              Left = 512
              Top = 16
              Height = 60
              ExplicitLeft = 512
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricCategories: TRhemCard
              Left = 760
              Top = 16
              Height = 60
              ExplicitLeft = 760
              ExplicitTop = 16
              ExplicitHeight = 60
            end
          end
          inherited TabsMain: TRhemTabBar
            Width = 1264
            ExplicitTop = 172
            ExplicitWidth = 998
          end
          inherited FooterBar: TRhemCard
            Top = 637
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            Padding.Bottom = 16
            ExplicitTop = 629
            ExplicitWidth = 998
            inherited LabelMessage: TLabel
              Left = 16
              Top = 16
              Width = 1232
              StyleElements = [seFont, seClient, seBorder]
            end
          end
          inherited CardPanelMain: TCardPanel
            Width = 1264
            Height = 421
            StyleElements = [seFont, seClient, seBorder]
            ExplicitWidth = 998
            ExplicitHeight = 413
            inherited CardProducts: TCard
              Width = 1264
              Height = 421
              StyleElements = [seFont, seClient, seBorder]
              ExplicitWidth = 998
              ExplicitHeight = 413
              inherited ProductsBody: TRhemCard
                Width = 1264
                Height = 421
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                ExplicitWidth = 998
                ExplicitHeight = 413
                inherited ProductEditor: TRhemCard
                  Left = 688
                  Height = 389
                  ExplicitLeft = 422
                  ExplicitHeight = 381
                  inherited ProductImageColumn: TRhemCard
                    Height = 257
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitTop = 76
                    ExplicitHeight = 249
                    inherited LabelProductImage: TLabel
                      Left = 16
                      Top = 16
                      Width = 162
                      StyleElements = [seFont, seClient, seBorder]
                    end
                    inherited PickerProduct: TRhemImagePicker
                      Left = 16
                      Top = 38
                      Width = 162
                      Height = 203
                      ExplicitLeft = 16
                      ExplicitTop = 38
                      ExplicitWidth = 162
                      ExplicitHeight = 195
                    end
                  end
                  inherited ProductFieldsColumn: TRhemCard
                    Height = 257
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitHeight = 249
                    inherited FieldProductDescription: TRhemFormField
                      Left = 16
                      Top = 16
                      Width = 278
                      ExplicitLeft = 16
                      ExplicitTop = 16
                      ExplicitWidth = 278
                      inherited EditProductDescription: TEdit
                        Top = 29
                        Width = 254
                        StyleElements = [seFont, seClient, seBorder]
                        ExplicitTop = 29
                        ExplicitWidth = 254
                      end
                    end
                    inherited ProductCodeRow: TRhemCard
                      Left = 16
                      Top = 86
                      Width = 278
                      Padding.Left = 16
                      Padding.Top = 16
                      Padding.Right = 16
                      Padding.Bottom = 16
                      ExplicitLeft = 16
                      ExplicitTop = 86
                      ExplicitWidth = 278
                      inherited FieldProductCode: TRhemFormField
                        Left = 16
                        Top = 16
                        Height = 26
                        ExplicitLeft = 16
                        ExplicitTop = 16
                        ExplicitHeight = 26
                        inherited EditProductCode: TEdit
                          Top = 29
                          StyleElements = [seFont, seClient, seBorder]
                          ExplicitTop = 29
                        end
                      end
                      inherited FieldProductUnit: TRhemFormField
                        Left = 178
                        Top = 16
                        Width = 84
                        Height = 26
                        ExplicitLeft = 178
                        ExplicitTop = 16
                        ExplicitWidth = 84
                        ExplicitHeight = 26
                        inherited ComboProductUnit: TComboBox
                          Top = 28
                          Width = 84
                          StyleElements = [seFont, seClient, seBorder]
                          ExplicitTop = 28
                          ExplicitWidth = 84
                        end
                      end
                    end
                    inherited FieldProductCategory: TRhemFormField
                      Left = 16
                      Top = 156
                      Width = 278
                      ExplicitLeft = 16
                      ExplicitTop = 156
                      ExplicitWidth = 278
                      inherited ComboProductCategory: TComboBox
                        Top = 28
                        Width = 278
                        StyleElements = [seFont, seClient, seBorder]
                        ExplicitTop = 28
                        ExplicitWidth = 278
                      end
                    end
                    inherited CheckProductActive: TCheckBox
                      Left = 16
                      Top = 226
                      Width = 278
                      ExplicitLeft = 16
                      ExplicitTop = 226
                      ExplicitWidth = 278
                    end
                  end
                  inherited ProductEditorActions: TRhemCard
                    Top = 333
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitTop = 325
                    ExplicitWidth = 520
                    inherited ButtonProductSave: TRhemButton
                      Left = 384
                      Top = 16
                      Height = 8
                      ExplicitLeft = 384
                      ExplicitTop = 16
                      ExplicitHeight = 8
                    end
                    inherited ButtonProductCancel: TRhemButton
                      Left = 260
                      Top = 16
                      Height = 8
                      ExplicitLeft = 260
                      ExplicitTop = 16
                      ExplicitHeight = 8
                    end
                  end
                end
                inherited ProductList: TRhemCard
                  Left = 16
                  Width = 656
                  Height = 389
                  Padding.Top = 16
                  ExplicitLeft = 16
                  ExplicitWidth = 390
                  ExplicitHeight = 381
                  inherited ProductToolbar: TRhemCard
                    Top = 16
                    Width = 654
                    ExplicitTop = 16
                    ExplicitWidth = 388
                    inherited SearchProduct: TRhemSearchBox
                      Left = 242
                      Width = 220
                      ExplicitLeft = 242
                      ExplicitWidth = 220
                    end
                    inherited StatusProduct: TRhemTabBar
                      Left = 16
                      ExplicitLeft = 16
                    end
                    inherited ButtonProductRefresh: TRhemButton
                      Left = 602
                      ExplicitLeft = 336
                    end
                    inherited ButtonProductExport: TRhemButton
                      Left = 558
                      ExplicitLeft = 292
                    end
                    inherited ButtonProductColumns: TRhemButton
                      Left = 514
                      ExplicitLeft = 248
                    end
                    inherited ButtonProductFilter: TRhemButton
                      Left = 470
                      ExplicitLeft = 204
                    end
                  end
                  inherited PagerProduct: TRhemPagination
                    Top = 340
                    Width = 654
                    ExplicitTop = 332
                    ExplicitWidth = 388
                  end
                  inherited GridProduct: TRhemDataGrid
                    Top = 80
                    Width = 654
                    Height = 260
                    ExplicitTop = 80
                    ExplicitWidth = 654
                    ExplicitHeight = 260
                  end
                end
              end
            end
            inherited CardCategories: TCard
              StyleElements = [seFont, seClient, seBorder]
              inherited CategoriesBody: TRhemCard
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                inherited CategoryEditor: TRhemCard
                  inherited FieldCategoryName: TRhemFormField
                    inherited EditCategoryName: TEdit
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited FieldCategoryPosition: TRhemFormField
                    inherited EditCategoryPosition: TEdit
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited CategoryEditorActions: TRhemCard
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                  end
                end
                inherited CategoryList: TRhemCard
                  Padding.Top = 16
                end
              end
            end
            inherited CardUnits: TCard
              StyleElements = [seFont, seClient, seBorder]
              inherited UnitsBody: TRhemCard
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                inherited UnitEditor: TRhemCard
                  inherited FieldUnitCode: TRhemFormField
                    inherited EditUnitCode: TEdit
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited FieldUnitDescription: TRhemFormField
                    inherited EditUnitDescription: TEdit
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited UnitEditorActions: TRhemCard
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                  end
                end
                inherited UnitList: TRhemCard
                  Padding.Top = 16
                end
              end
            end
            inherited CardAvailability: TCard
              StyleElements = [seFont, seClient, seBorder]
              inherited AvailabilityBody: TRhemCard
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                inherited AvailabilityEditor: TRhemCard
                  Left = 716
                  Height = 476
                  ExplicitLeft = 716
                  ExplicitHeight = 476
                  inherited FieldAvailabilityProduct: TRhemFormField
                    inherited ComboAvailabilityProduct: TComboBox
                      Top = 28
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitTop = 28
                    end
                  end
                  inherited AvailabilityEditorActions: TRhemCard
                    Top = 420
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                  end
                end
                inherited AvailabilityList: TRhemCard
                  Left = 16
                  Width = 684
                  Height = 476
                  Padding.Top = 16
                end
              end
            end
            inherited CardOptions: TCard
              StyleElements = [seFont, seClient, seBorder]
              inherited OptionsEditor: TOptionsFrame
                inherited LabelMessage: TLabel
                  StyleElements = [seFont, seClient, seBorder]
                  ExplicitTop = 480
                end
                inherited Toolbar: TRhemCard
                  inherited FieldKind: TRhemFormField
                    inherited ComboKind: TComboBox
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited ButtonNew: TRhemButton
                    ExplicitTop = 34
                    ExplicitHeight = 8
                  end
                  inherited ButtonRefresh: TRhemButton
                    ExplicitTop = 34
                    ExplicitHeight = 8
                  end
                  inherited ButtonSave: TRhemButton
                    ExplicitTop = 34
                    ExplicitHeight = 8
                  end
                end
                inherited ListCard: TRhemCard
                  ExplicitHeight = 416
                end
                inherited EditorShell: TRhemCard
                  inherited Editor: TScrollBox
                    inherited FieldQuestion: TRhemFormField
                      inherited EditQuestion: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited AnswersRow: TGridPanel
                      ControlCollection = <
                        item
                          Column = 0
                          Control = CatalogFrame.OptionsEditor.FieldMinAnswers
                          Row = 0
                        end
                        item
                          Column = 1
                          Control = CatalogFrame.OptionsEditor.FieldMaxAnswers
                          Row = 0
                        end>
                      StyleElements = [seFont, seBorder]
                      inherited FieldMinAnswers: TRhemFormField
                        inherited EditMinAnswers: TEdit
                          StyleElements = [seFont, seClient, seBorder]
                        end
                      end
                      inherited FieldMaxAnswers: TRhemFormField
                        inherited EditMaxAnswers: TEdit
                          StyleElements = [seFont, seClient, seBorder]
                        end
                      end
                    end
                    inherited QuantitiesRow: TGridPanel
                      ControlCollection = <
                        item
                          Column = 0
                          Control = CatalogFrame.OptionsEditor.FieldMinQuantity
                          Row = 0
                        end
                        item
                          Column = 1
                          Control = CatalogFrame.OptionsEditor.FieldMaxQuantity
                          Row = 0
                        end>
                      StyleElements = [seFont, seBorder]
                      inherited FieldMinQuantity: TRhemFormField
                        inherited EditMinQuantity: TEdit
                          StyleElements = [seFont, seClient, seBorder]
                        end
                      end
                      inherited FieldMaxQuantity: TRhemFormField
                        inherited EditMaxQuantity: TEdit
                          StyleElements = [seFont, seClient, seBorder]
                        end
                      end
                    end
                    inherited FieldPricing: TRhemFormField
                      inherited ComboPricing: TComboBox
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldGroup: TRhemFormField
                      inherited ComboGroup: TComboBox
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldProduct: TRhemFormField
                      inherited ComboProduct: TComboBox
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldAdditional: TRhemFormField
                      inherited EditAdditional: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldPosition: TRhemFormField
                      inherited EditPosition: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end
      inline MenusFrame: TMenusFrame
        Left = 0
        Top = 0
        Width = 1312
        Height = 673
        Align = alClient
        TabOrder = 3
        Visible = False
        ExplicitWidth = 1048
        ExplicitHeight = 673
        inherited PageBody: TRhemCard
          Width = 1312
          Height = 673
          ExplicitWidth = 1046
          ExplicitHeight = 665
          inherited HeaderCard: TRhemCard
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            ExplicitWidth = 998
            inherited ButtonHeaderNew: TRhemButton
              Left = 1076
              Top = 26
              Height = 20
              ExplicitLeft = 810
              ExplicitTop = 26
              ExplicitHeight = 20
            end
          end
          inherited MetricsRow: TRhemCard
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            ExplicitWidth = 998
            inherited MetricMenus: TRhemCard
              Left = 16
              Top = 16
              Height = 60
              ExplicitLeft = 16
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricItems: TRhemCard
              Left = 264
              Top = 16
              Height = 60
              ExplicitLeft = 264
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricPrices: TRhemCard
              Left = 512
              Top = 16
              Height = 60
              ExplicitLeft = 512
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricUnpriced: TRhemCard
              Left = 760
              Top = 16
              Height = 60
              ExplicitLeft = 760
              ExplicitTop = 16
              ExplicitHeight = 60
            end
          end
          inherited TabsMain: TRhemTabBar
            Width = 1264
            ExplicitTop = 172
            ExplicitWidth = 998
          end
          inherited FooterBar: TRhemCard
            Top = 637
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            Padding.Bottom = 16
            ExplicitTop = 629
            ExplicitWidth = 998
            inherited LabelMessage: TLabel
              Left = 16
              Top = 16
              Width = 1232
              StyleElements = [seFont, seClient, seBorder]
            end
          end
          inherited CardPanelMain: TCardPanel
            Width = 1264
            Height = 421
            StyleElements = [seFont, seClient, seBorder]
            ExplicitTop = 216
            ExplicitWidth = 998
            ExplicitHeight = 413
            inherited CardMenus: TCard
              Width = 1264
              Height = 421
              StyleElements = [seFont, seClient, seBorder]
              ExplicitWidth = 998
              ExplicitHeight = 413
              inherited MenusBody: TRhemCard
                Width = 1264
                Height = 421
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                ExplicitWidth = 998
                ExplicitHeight = 413
                inherited MenuEditor: TRhemCard
                  Left = 908
                  Height = 389
                  ExplicitLeft = 642
                  ExplicitHeight = 381
                  inherited FieldMenuName: TRhemFormField
                    ExplicitLeft = 20
                    ExplicitTop = 76
                    inherited EditMenuName: TEdit
                      Top = 29
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitTop = 29
                    end
                  end
                  inherited FieldMenuChannel: TRhemFormField
                    ExplicitLeft = 20
                    ExplicitTop = 146
                    inherited ComboMenuChannel: TComboBox
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited CheckMenuActive: TCheckBox
                    ExplicitLeft = 20
                    ExplicitTop = 216
                  end
                  inherited MenuEditorActions: TRhemCard
                    Top = 333
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitTop = 325
                    inherited ButtonMenuSave: TRhemButton
                      Left = 164
                      Top = 16
                      Height = 8
                      ExplicitLeft = 164
                      ExplicitTop = 16
                      ExplicitHeight = 8
                    end
                    inherited ButtonMenuCancel: TRhemButton
                      Left = 40
                      Top = 16
                      Height = 8
                      ExplicitLeft = 40
                      ExplicitTop = 16
                      ExplicitHeight = 8
                    end
                  end
                end
                inherited MenuList: TRhemCard
                  Left = 16
                  Width = 876
                  Height = 389
                  Padding.Top = 16
                  ExplicitLeft = 16
                  ExplicitWidth = 610
                  ExplicitHeight = 381
                  inherited MenuToolbar: TRhemCard
                    Top = 16
                    Width = 874
                    ExplicitTop = 16
                    ExplicitWidth = 608
                    inherited SearchMenu: TRhemSearchBox
                      Left = 242
                      Width = 440
                      ExplicitLeft = 242
                      ExplicitWidth = 174
                    end
                    inherited StatusMenu: TRhemTabBar
                      Left = 16
                      ExplicitLeft = 16
                    end
                    inherited ButtonMenuRefresh: TRhemButton
                      Left = 822
                      ExplicitLeft = 556
                    end
                    inherited ButtonMenuExport: TRhemButton
                      Left = 778
                      ExplicitLeft = 512
                    end
                    inherited ButtonMenuColumns: TRhemButton
                      Left = 734
                      ExplicitLeft = 468
                    end
                    inherited ButtonMenuFilter: TRhemButton
                      Left = 690
                      ExplicitLeft = 424
                    end
                  end
                  inherited PagerMenu: TRhemPagination
                    Top = 340
                    Width = 874
                    ExplicitTop = 332
                    ExplicitWidth = 608
                  end
                  inherited GridMenu: TRhemDataGrid
                    Top = 80
                    Width = 874
                    Height = 260
                    ExplicitTop = 80
                    ExplicitWidth = 874
                    ExplicitHeight = 260
                    Columns = <
                      item
                        Position = 0
                        Text = 'Card'#225'pio'
                        Width = 502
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
                        MinWidth = 44
                        Options = [coAllowClick, coEnabled, coParentBidiMode, coParentColor, coShowDropMark, coVisible, coAllowFocus, coEditable, coStyleColor]
                        Position = 4
                        Width = 52
                        Kind = ckActions
                      end>
                  end
                end
              end
            end
            inherited CardItems: TCard
              Width = 342
              Height = 94
              StyleElements = [seFont, seClient, seBorder]
              ExplicitWidth = 342
              ExplicitHeight = 94
              inherited ItemsBody: TRhemCard
                Width = 342
                Height = 94
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                ExplicitWidth = 342
                ExplicitHeight = 94
                inherited ItemEditor: TRhemCard
                  Left = -14
                  Height = 62
                  ExplicitLeft = -14
                  ExplicitHeight = 62
                  inherited FieldItemMenu: TRhemFormField
                    inherited ComboItemMenu: TComboBox
                      Top = 28
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitTop = 28
                    end
                  end
                  inherited FieldItemProduct: TRhemFormField
                    inherited ComboItemProduct: TComboBox
                      Top = 28
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitTop = 28
                    end
                  end
                  inherited FieldItemPosition: TRhemFormField
                    inherited EditItemPosition: TEdit
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited ItemEditorActions: TRhemCard
                    Top = 6
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                  end
                end
                inherited ItemList: TRhemCard
                  Left = 16
                  Width = 684
                  Height = 62
                  Padding.Top = 16
                end
              end
            end
            inherited CardPrices: TCard
              Width = 342
              Height = 94
              StyleElements = [seFont, seClient, seBorder]
              ExplicitWidth = 342
              ExplicitHeight = 94
              inherited PricesBody: TRhemCard
                Width = 342
                Height = 94
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                ExplicitWidth = 342
                ExplicitHeight = 94
                inherited PriceEditor: TRhemCard
                  Left = -234
                  Height = 62
                  ExplicitLeft = -234
                  ExplicitHeight = 62
                  inherited PriceRightColumn: TRhemCard
                    Height = 344
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    inherited PriceFromRow: TRhemCard
                      Padding.Left = 16
                      Padding.Top = 16
                      Padding.Right = 16
                      Padding.Bottom = 16
                    end
                    inherited PriceUntilRow: TRhemCard
                      Padding.Left = 16
                      Padding.Top = 16
                      Padding.Right = 16
                      Padding.Bottom = 16
                    end
                  end
                  inherited PriceLeftColumn: TRhemCard
                    Height = 344
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitLeft = 20
                    ExplicitTop = 76
                    ExplicitWidth = 254
                    ExplicitHeight = 344
                    inherited FieldPriceProduct: TRhemFormField
                      Left = 16
                      Top = 16
                      Width = 222
                      ExplicitLeft = 16
                      ExplicitTop = 16
                      ExplicitWidth = 222
                      inherited ComboPriceProduct: TComboBox
                        Top = 28
                        Width = 222
                        StyleElements = [seFont, seClient, seBorder]
                        ExplicitTop = 28
                        ExplicitWidth = 222
                      end
                    end
                    inherited PriceValueRow: TRhemCard
                      Left = 16
                      Top = 86
                      Width = 222
                      Padding.Left = 16
                      Padding.Top = 16
                      Padding.Right = 16
                      Padding.Bottom = 16
                      ExplicitLeft = 16
                      ExplicitTop = 86
                      ExplicitWidth = 222
                      inherited FieldPriceChannel: TRhemFormField
                        Left = 16
                        Top = 16
                        Height = 26
                        ExplicitLeft = 16
                        ExplicitTop = 16
                        ExplicitHeight = 26
                        inherited ComboPriceChannel: TComboBox
                          StyleElements = [seFont, seClient, seBorder]
                        end
                      end
                      inherited FieldPriceAmount: TRhemFormField
                        Left = 148
                        Top = 16
                        Width = 58
                        Height = 26
                        inherited EditPriceAmount: TEdit
                          StyleElements = [seFont, seClient, seBorder]
                        end
                      end
                    end
                    inherited CheckPriceActive: TCheckBox
                      Left = 16
                      Top = 156
                      Width = 222
                    end
                  end
                  inherited PriceEditorActions: TRhemCard
                    Top = 6
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                  end
                end
                inherited PriceList: TRhemCard
                  Left = 16
                  Width = 464
                  Height = 62
                  Padding.Top = 16
                end
              end
            end
            inherited CardPreview: TCard
              Width = 342
              Height = 94
              StyleElements = [seFont, seClient, seBorder]
              ExplicitWidth = 342
              ExplicitHeight = 94
              inherited PreviewBody: TRhemCard
                Width = 342
                Height = 94
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                ExplicitWidth = 342
                ExplicitHeight = 94
                inherited PreviewList: TRhemCard
                  Left = 16
                  Width = 310
                  Height = 62
                  Padding.Top = 16
                  ExplicitLeft = 16
                  ExplicitWidth = 310
                  ExplicitHeight = 62
                  inherited PreviewToolbar: TRhemCard
                    Top = 16
                    Width = 308
                    ExplicitTop = 16
                    ExplicitWidth = 308
                    inherited FieldPreviewChannel: TRhemFormField
                      ExplicitLeft = 16
                      ExplicitTop = 12
                      ExplicitHeight = 68
                      inherited ComboPreviewChannel: TComboBox
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited SearchPreview: TRhemSearchBox
                      Width = 360
                    end
                    inherited ButtonPreviewExport: TRhemButton
                      Left = 256
                    end
                  end
                  inherited PagerPreview: TRhemPagination
                    Top = 13
                    Width = 308
                  end
                  inherited GridPreview: TRhemDataGrid
                    Top = 108
                    Width = 308
                    Height = 319
                    StatusField = 'active'
                    Columns = <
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
                        Width = 10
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
          end
        end
      end
      inline OrganizationFrame: TOrganizationFrame
        Left = 0
        Top = 0
        Width = 1312
        Height = 673
        Align = alClient
        TabOrder = 4
        Visible = False
        ExplicitWidth = 1048
        ExplicitHeight = 673
        inherited PageBody: TRhemCard
          Width = 1312
          Height = 673
          ExplicitWidth = 1046
          ExplicitHeight = 665
          inherited HeaderCard: TRhemCard
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            ExplicitWidth = 998
            inherited ButtonHeaderNew: TRhemButton
              Left = 1076
              Top = 26
              Height = 20
              ExplicitLeft = 810
              ExplicitTop = 26
              ExplicitHeight = 20
            end
          end
          inherited MetricsRow: TRhemCard
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            ExplicitWidth = 998
            inherited MetricGroups: TRhemCard
              Left = 16
              Top = 16
              Height = 60
              ExplicitLeft = 16
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricCompanies: TRhemCard
              Left = 264
              Top = 16
              Height = 60
              ExplicitLeft = 264
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricEstablishments: TRhemCard
              Left = 512
              Top = 16
              Height = 60
              ExplicitLeft = 512
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricActiveEstablishments: TRhemCard
              Left = 760
              Top = 16
              Height = 60
              ExplicitLeft = 760
              ExplicitTop = 16
              ExplicitHeight = 60
            end
          end
          inherited TabsMain: TRhemTabBar
            Width = 1264
            ExplicitTop = 172
            ExplicitWidth = 998
          end
          inherited FooterBar: TRhemCard
            Top = 637
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            Padding.Bottom = 16
            ExplicitTop = 629
            ExplicitWidth = 998
            inherited LabelMessage: TLabel
              Left = 16
              Top = 16
              Width = 1232
              StyleElements = [seFont, seClient, seBorder]
            end
          end
          inherited CardPanelMain: TCardPanel
            Width = 1264
            Height = 421
            StyleElements = [seFont, seClient, seBorder]
            ExplicitTop = 216
            ExplicitWidth = 998
            ExplicitHeight = 413
            inherited CardGroups: TCard
              Width = 1264
              Height = 421
              StyleElements = [seFont, seClient, seBorder]
              ExplicitWidth = 998
              ExplicitHeight = 413
              inherited GroupsBody: TRhemCard
                Width = 1264
                Height = 421
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                ExplicitWidth = 998
                ExplicitHeight = 413
                inherited GroupEditor: TRhemCard
                  Left = 908
                  Height = 389
                  ExplicitLeft = 642
                  ExplicitHeight = 381
                  inherited FieldGroupName: TRhemFormField
                    Left = 20
                    Top = 76
                    ExplicitLeft = 20
                    ExplicitTop = 76
                    inherited EditGroupName: TEdit
                      Top = 29
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitTop = 29
                    end
                  end
                  inherited CheckGroupActive: TCheckBox
                    Left = 20
                    Top = 146
                    ExplicitLeft = 20
                    ExplicitTop = 146
                  end
                  inherited GroupEditorActions: TRhemCard
                    Top = 333
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitTop = 325
                    inherited ButtonGroupSave: TRhemButton
                      Left = 164
                      Top = 16
                      Height = 8
                      ExplicitLeft = 164
                      ExplicitTop = 16
                      ExplicitHeight = 8
                    end
                    inherited ButtonGroupCancel: TRhemButton
                      Left = 40
                      Top = 16
                      Height = 8
                      ExplicitLeft = 40
                      ExplicitTop = 16
                      ExplicitHeight = 8
                    end
                  end
                end
                inherited GroupList: TRhemCard
                  Left = 16
                  Width = 876
                  Height = 389
                  Padding.Top = 16
                  ExplicitLeft = 16
                  ExplicitWidth = 610
                  ExplicitHeight = 381
                  inherited GroupToolbar: TRhemCard
                    Top = 16
                    Width = 874
                    ExplicitTop = 16
                    ExplicitWidth = 608
                    inherited SearchGroup: TRhemSearchBox
                      Left = 242
                      Width = 440
                      ExplicitLeft = 242
                      ExplicitWidth = 174
                    end
                    inherited StatusGroup: TRhemTabBar
                      Left = 16
                      ExplicitLeft = 16
                    end
                    inherited ButtonGroupRefresh: TRhemButton
                      Left = 822
                      ExplicitLeft = 556
                    end
                    inherited ButtonGroupExport: TRhemButton
                      Left = 778
                      ExplicitLeft = 512
                    end
                    inherited ButtonGroupColumns: TRhemButton
                      Left = 734
                      ExplicitLeft = 468
                    end
                    inherited ButtonGroupFilter: TRhemButton
                      Left = 690
                      ExplicitLeft = 424
                    end
                  end
                  inherited PagerGroup: TRhemPagination
                    Top = 340
                    Width = 874
                    ExplicitTop = 332
                    ExplicitWidth = 608
                  end
                  inherited GridGroup: TRhemDataGrid
                    Top = 80
                    Width = 874
                    Height = 260
                    ExplicitTop = 80
                    ExplicitWidth = 874
                    ExplicitHeight = 260
                    Columns = <
                      item
                        Position = 0
                        Text = 'Grupo econ'#244'mico'
                        Width = 612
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
                        MinWidth = 44
                        Options = [coAllowClick, coEnabled, coParentBidiMode, coParentColor, coShowDropMark, coVisible, coAllowFocus, coEditable, coStyleColor]
                        Position = 3
                        Width = 52
                        Kind = ckActions
                      end>
                  end
                end
              end
            end
            inherited CardCompanies: TCard
              StyleElements = [seFont, seClient, seBorder]
              inherited CompaniesBody: TRhemCard
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                inherited CompanyEditor: TRhemCard
                  Left = 516
                  Height = 476
                  ExplicitLeft = 516
                  ExplicitHeight = 476
                  inherited FieldCompanyName: TRhemFormField
                    inherited EditCompanyName: TEdit
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited FieldCompanyGroup: TRhemFormField
                    inherited ComboCompanyGroup: TComboBox
                      Top = 28
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitTop = 28
                    end
                  end
                  inherited CompanyEditorActions: TRhemCard
                    Top = 420
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                  end
                end
                inherited CompanyList: TRhemCard
                  Left = 16
                  Width = 484
                  Height = 476
                  Padding.Top = 16
                end
              end
            end
            inherited CardEstablishments: TCard
              StyleElements = [seFont, seClient, seBorder]
              inherited EstablishmentsBody: TRhemCard
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                inherited EstablishmentEditor: TRhemCard
                  Left = 716
                  Height = 476
                  ExplicitLeft = 716
                  ExplicitHeight = 476
                  inherited FieldEstablishmentName: TRhemFormField
                    inherited EditEstablishmentName: TEdit
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited FieldEstablishmentCompany: TRhemFormField
                    inherited ComboEstablishmentCompany: TComboBox
                      Top = 28
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitTop = 28
                    end
                  end
                  inherited FieldEstablishmentCnpj: TRhemFormField
                    inherited EditEstablishmentCnpj: TEdit
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited EstablishmentEditorActions: TRhemCard
                    Top = 420
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                  end
                end
                inherited EstablishmentList: TRhemCard
                  Left = 16
                  Width = 684
                  Height = 476
                  Padding.Top = 16
                end
              end
            end
            inherited CardFiscal: TCard
              StyleElements = [seFont, seClient, seBorder]
              ExplicitHeight = 508
              inherited FiscalBody: TRhemCard
                ExplicitHeight = 508
                inherited FiscalActions: TRhemCard
                  Padding.Left = 16
                  Padding.Top = 16
                  Padding.Right = 16
                  Padding.Bottom = 16
                end
                inherited ScrollFiscal: TScrollBox
                  ExplicitTop = 72
                  ExplicitHeight = 380
                  inherited LabelCertificate: TLabel
                    StyleElements = [seFont, seClient, seBorder]
                  end
                  inherited FlowFiscal: TFlowPanel
                    StyleElements = [seFont, seClient, seBorder]
                    ExplicitWidth = 1011
                    inherited FieldLegalName: TRhemFormField
                      inherited EditLegalName: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldTradeName: TRhemFormField
                      inherited EditTradeName: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldStateRegistration: TRhemFormField
                      inherited EditStateRegistration: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldMunicipalRegistration: TRhemFormField
                      inherited EditMunicipalRegistration: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldTaxRegime: TRhemFormField
                      inherited ComboTaxRegime: TComboBox
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldZipCode: TRhemFormField
                      inherited EditZipCode: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldStreet: TRhemFormField
                      inherited EditStreet: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldStreetNumber: TRhemFormField
                      inherited EditStreetNumber: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldComplement: TRhemFormField
                      inherited EditComplement: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldDistrict: TRhemFormField
                      inherited EditDistrict: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldCity: TRhemFormField
                      inherited EditCity: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldCityCode: TRhemFormField
                      inherited EditCityCode: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldState: TRhemFormField
                      inherited EditState: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldPhone: TRhemFormField
                      inherited EditPhone: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldEnvironment: TRhemFormField
                      inherited ComboEnvironment: TComboBox
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldNfceSeries: TRhemFormField
                      inherited EditNfceSeries: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldNfceNextNumber: TRhemFormField
                      inherited EditNfceNextNumber: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldCscId: TRhemFormField
                      inherited EditCscId: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldCscToken: TRhemFormField
                      inherited EditCscToken: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldCertificateFile: TRhemFormField
                      inherited EditCertificateFile: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldCertificatePassword: TRhemFormField
                      inherited EditCertificatePassword: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end
      inline UsersFrame: TUsersFrame
        Left = 0
        Top = 0
        Width = 1312
        Height = 673
        Align = alClient
        TabOrder = 5
        Visible = False
        ExplicitWidth = 1048
        ExplicitHeight = 673
        inherited PageBody: TRhemCard
          Width = 1312
          Height = 673
          ExplicitWidth = 1046
          ExplicitHeight = 665
          inherited HeaderCard: TRhemCard
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            ExplicitWidth = 998
            inherited ButtonHeaderNew: TRhemButton
              Left = 1076
              Top = 26
              Height = 20
              ExplicitLeft = 810
              ExplicitTop = 26
              ExplicitHeight = 20
            end
          end
          inherited MetricsRow: TRhemCard
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            ExplicitWidth = 998
            inherited MetricUsers: TRhemCard
              Left = 16
              Top = 16
              Height = 60
              ExplicitLeft = 16
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricActiveUsers: TRhemCard
              Left = 264
              Top = 16
              Height = 60
              ExplicitLeft = 264
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricRoles: TRhemCard
              Left = 512
              Top = 16
              Height = 60
              ExplicitLeft = 512
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricPermissions: TRhemCard
              Left = 760
              Top = 16
              Height = 60
              ExplicitLeft = 760
              ExplicitTop = 16
              ExplicitHeight = 60
            end
          end
          inherited TabsMain: TRhemTabBar
            Width = 1264
            ExplicitTop = 172
            ExplicitWidth = 998
          end
          inherited FooterBar: TRhemCard
            Top = 637
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            Padding.Bottom = 16
            ExplicitTop = 629
            ExplicitWidth = 998
            inherited LabelMessage: TLabel
              Left = 16
              Top = 16
              Width = 1232
              StyleElements = [seFont, seClient, seBorder]
            end
          end
          inherited CardPanelMain: TCardPanel
            Width = 1264
            Height = 421
            StyleElements = [seFont, seClient, seBorder]
            ExplicitTop = 216
            ExplicitWidth = 998
            ExplicitHeight = 413
            inherited CardUsers: TCard
              Width = 1264
              Height = 421
              StyleElements = [seFont, seClient, seBorder]
              ExplicitWidth = 998
              ExplicitHeight = 413
              inherited UsersBody: TRhemCard
                Width = 1264
                Height = 421
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                ExplicitWidth = 998
                ExplicitHeight = 413
                inherited UserEditor: TRhemCard
                  Left = 628
                  Height = 389
                  ExplicitLeft = 362
                  ExplicitHeight = 381
                  inherited UserBindingsColumn: TRhemCard
                    Height = 257
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitHeight = 249
                    inherited LabelBindings: TLabel
                      Left = 16
                      Top = 16
                      Width = 248
                      StyleElements = [seFont, seClient, seBorder]
                    end
                    inherited FieldBindingRole: TRhemFormField
                      Left = 16
                      Top = 40
                      Width = 248
                      ExplicitLeft = 16
                      ExplicitTop = 40
                      ExplicitWidth = 248
                      inherited ComboBindingRole: TComboBox
                        Top = 28
                        Width = 248
                        StyleElements = [seFont, seClient, seBorder]
                        ExplicitTop = 28
                        ExplicitWidth = 248
                      end
                    end
                    inherited FieldBindingEstablishment: TRhemFormField
                      Left = 16
                      Top = 110
                      Width = 248
                      ExplicitLeft = 16
                      ExplicitTop = 110
                      ExplicitWidth = 248
                      inherited ComboBindingEstablishment: TComboBox
                        Top = 28
                        Width = 248
                        StyleElements = [seFont, seClient, seBorder]
                        ExplicitTop = 28
                        ExplicitWidth = 248
                      end
                    end
                    inherited BindingButtons: TRhemCard
                      Left = 16
                      Top = 200
                      Width = 248
                      Padding.Left = 16
                      Padding.Top = 16
                      Padding.Right = 16
                      Padding.Bottom = 16
                      ExplicitLeft = 16
                      ExplicitTop = 200
                      ExplicitWidth = 248
                      inherited ButtonBindingRemove: TRhemButton
                        Left = 112
                        Top = 16
                        Height = 2
                        ExplicitLeft = 112
                        ExplicitTop = 16
                        ExplicitHeight = 2
                      end
                      inherited ButtonBindingAdd: TRhemButton
                        Left = 16
                        Top = 16
                        Height = 2
                        ExplicitLeft = 16
                        ExplicitTop = 16
                        ExplicitHeight = 2
                      end
                    end
                    inherited GridBindings: TRhemDataGrid
                      Left = 16
                      Top = 242
                      Width = 248
                      Height = 7
                      StatusField = 'active'
                      ExplicitLeft = 16
                      ExplicitTop = 242
                      ExplicitWidth = 248
                      ExplicitHeight = 7
                      Columns = <
                        item
                          Position = 0
                          Text = 'Perfil'
                          Width = 118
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
                  inherited UserLeftColumn: TRhemCard
                    Height = 257
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitLeft = 20
                    ExplicitTop = 76
                    ExplicitWidth = 284
                    ExplicitHeight = 249
                    inherited FieldUserLogin: TRhemFormField
                      Left = 16
                      Top = 16
                      Width = 252
                      ExplicitLeft = 16
                      ExplicitTop = 16
                      ExplicitWidth = 252
                      inherited EditUserLogin: TEdit
                        Top = 29
                        Width = 228
                        StyleElements = [seFont, seClient, seBorder]
                        ExplicitTop = 29
                        ExplicitWidth = 228
                      end
                    end
                    inherited FieldUserName: TRhemFormField
                      Left = 16
                      Top = 106
                      Width = 252
                      ExplicitLeft = 16
                      ExplicitTop = 106
                      ExplicitWidth = 252
                      inherited EditUserName: TEdit
                        Top = 29
                        Width = 228
                        StyleElements = [seFont, seClient, seBorder]
                        ExplicitTop = 29
                        ExplicitWidth = 228
                      end
                    end
                    inherited FieldUserPassword: TRhemFormField
                      Left = 16
                      Top = 176
                      Width = 252
                      ExplicitLeft = 16
                      ExplicitTop = 176
                      ExplicitWidth = 252
                      inherited EditUserPassword: TEdit
                        Top = 29
                        Width = 228
                        StyleElements = [seFont, seClient, seBorder]
                        ExplicitTop = 29
                        ExplicitWidth = 228
                      end
                    end
                    inherited CheckUserActive: TCheckBox
                      Left = 16
                      Top = 266
                      Width = 252
                      ExplicitLeft = 16
                      ExplicitTop = 266
                      ExplicitWidth = 252
                    end
                    inherited ButtonUserResetPassword: TRhemButton
                      Left = 16
                      Top = 302
                      Width = 172
                      ExplicitLeft = 16
                      ExplicitTop = 302
                      ExplicitWidth = 172
                    end
                  end
                  inherited UserEditorActions: TRhemCard
                    Top = 333
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitTop = 325
                    ExplicitWidth = 580
                    inherited ButtonUserSave: TRhemButton
                      Left = 444
                      Top = 16
                      Height = 8
                      ExplicitLeft = 444
                      ExplicitTop = 16
                      ExplicitHeight = 8
                    end
                    inherited ButtonUserCancel: TRhemButton
                      Left = 320
                      Top = 16
                      Height = 8
                      ExplicitLeft = 320
                      ExplicitTop = 16
                      ExplicitHeight = 8
                    end
                  end
                end
                inherited UserList: TRhemCard
                  Left = 16
                  Width = 596
                  Height = 389
                  Padding.Top = 16
                  ExplicitLeft = 16
                  ExplicitWidth = 330
                  ExplicitHeight = 381
                  inherited UserToolbar: TRhemCard
                    Top = 16
                    Width = 594
                    ExplicitTop = 16
                    ExplicitWidth = 328
                    inherited SearchUser: TRhemSearchBox
                      Left = 242
                      Width = 160
                      ExplicitLeft = 242
                      ExplicitWidth = 160
                    end
                    inherited StatusUser: TRhemTabBar
                      Left = 16
                      ExplicitLeft = 16
                    end
                    inherited ButtonUserRefresh: TRhemButton
                      Left = 542
                      ExplicitLeft = 276
                    end
                    inherited ButtonUserExport: TRhemButton
                      Left = 498
                      ExplicitLeft = 232
                    end
                    inherited ButtonUserColumns: TRhemButton
                      Left = 454
                      ExplicitLeft = 188
                    end
                    inherited ButtonUserFilter: TRhemButton
                      Left = 410
                      ExplicitLeft = 144
                    end
                  end
                  inherited PagerUser: TRhemPagination
                    Top = 340
                    Width = 594
                    ExplicitTop = 332
                    ExplicitWidth = 328
                  end
                  inherited GridUser: TRhemDataGrid
                    Top = 80
                    Width = 594
                    Height = 260
                    ExplicitTop = 80
                    ExplicitWidth = 594
                    ExplicitHeight = 260
                    Columns = <
                      item
                        MinWidth = 180
                        Position = 0
                        Text = 'Usu'#225'rio'
                        Width = 432
                        FieldName = 'display_name'
                        Kind = ckTwoLine
                        SecondaryField = 'login'
                      end
                      item
                        Position = 1
                        Text = 'Situa'#231#227'o'
                        Width = 110
                        FieldName = 'active'
                        Kind = ckStatus
                      end
                      item
                        MinWidth = 44
                        Options = [coAllowClick, coEnabled, coParentBidiMode, coParentColor, coShowDropMark, coVisible, coAllowFocus, coEditable, coStyleColor]
                        Position = 2
                        Width = 52
                        Kind = ckActions
                      end>
                  end
                end
              end
            end
            inherited CardRoles: TCard
              StyleElements = [seFont, seClient, seBorder]
              ExplicitHeight = 508
              inherited RolesBody: TRhemCard
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                ExplicitHeight = 508
                inherited RoleEditor: TRhemCard
                  Left = 436
                  Height = 476
                  ExplicitLeft = 436
                  ExplicitHeight = 476
                  inherited RolePermissionsColumn: TRhemCard
                    Height = 344
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitHeight = 344
                    inherited LabelPermissions: TLabel
                      Left = 16
                      Top = 16
                      Width = 268
                      StyleElements = [seFont, seClient, seBorder]
                    end
                    inherited CheckListRolePermissions: TCheckListBox
                      Left = 16
                      Top = 40
                      Width = 268
                      Height = 288
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitLeft = 16
                      ExplicitTop = 40
                      ExplicitWidth = 268
                      ExplicitHeight = 288
                    end
                  end
                  inherited RoleLeftColumn: TRhemCard
                    Height = 344
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitLeft = 20
                    ExplicitTop = 76
                    ExplicitWidth = 264
                    ExplicitHeight = 344
                    inherited FieldRoleName: TRhemFormField
                      Left = 16
                      Top = 16
                      Width = 232
                      inherited EditRoleName: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldRoleScope: TRhemFormField
                      Left = 16
                      Top = 86
                      Width = 232
                      ExplicitLeft = 16
                      ExplicitTop = 86
                      ExplicitWidth = 232
                      inherited ComboRoleScope: TComboBox
                        Width = 232
                        StyleElements = [seFont, seClient, seBorder]
                        ExplicitWidth = 232
                      end
                    end
                    inherited FieldRoleCompany: TRhemFormField
                      Left = 16
                      Top = 176
                      Width = 232
                      ExplicitLeft = 16
                      ExplicitTop = 176
                      ExplicitWidth = 232
                      inherited ComboRoleCompany: TComboBox
                        Top = 28
                        Width = 232
                        StyleElements = [seFont, seClient, seBorder]
                        ExplicitTop = 28
                        ExplicitWidth = 232
                      end
                    end
                    inherited CheckRoleActive: TCheckBox
                      Left = 16
                      Top = 246
                      Width = 232
                    end
                  end
                  inherited RoleEditorActions: TRhemCard
                    Top = 420
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                  end
                end
                inherited RoleList: TRhemCard
                  Left = 16
                  Width = 404
                  Height = 476
                  Padding.Top = 16
                end
              end
            end
          end
        end
      end
      inline CashFrame: TCashFrame
        Left = 0
        Top = 0
        Width = 1312
        Height = 673
        Align = alClient
        TabOrder = 6
        Visible = False
        ExplicitWidth = 1046
        ExplicitHeight = 665
        inherited PageBody: TRhemCard
          Width = 1312
          Height = 673
          ExplicitWidth = 1046
          ExplicitHeight = 665
          inherited HeaderCard: TRhemCard
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            ExplicitWidth = 998
            inherited ButtonRefresh: TRhemButton
              Left = 1212
              Top = 26
              Height = 20
              ExplicitLeft = 946
              ExplicitTop = 26
              ExplicitHeight = 20
            end
          end
          inherited MetricsRow: TRhemCard
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            ExplicitWidth = 998
            inherited MetricStatus: TRhemCard
              Left = 16
              Top = 16
              Height = 60
              ExplicitLeft = 16
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricOpening: TRhemCard
              Left = 264
              Top = 16
              Height = 60
              ExplicitLeft = 264
              ExplicitTop = 16
              ExplicitHeight = 60
            end
            inherited MetricOpenedAt: TRhemCard
              Left = 512
              Top = 16
              Height = 60
              ExplicitLeft = 512
              ExplicitTop = 16
              ExplicitHeight = 60
            end
          end
          inherited OpenCard: TRhemCard
            Width = 1264
            ExplicitWidth = 998
            inherited FieldOpening: TRhemFormField
              Top = 104
              Height = 4
              ExplicitTop = 104
              ExplicitHeight = 4
              inherited EditOpening: TEdit
                Top = 29
                StyleElements = [seFont, seClient, seBorder]
                ExplicitTop = 29
              end
            end
            inherited FieldOpeningNote: TRhemFormField
              Top = 104
              Height = 4
              ExplicitTop = 104
              ExplicitHeight = 4
              inherited EditOpeningNote: TEdit
                Top = 29
                StyleElements = [seFont, seClient, seBorder]
                ExplicitTop = 29
              end
            end
            inherited ButtonOpen: TRhemButton
              Top = 122
              Height = 0
              ExplicitTop = 122
              ExplicitHeight = 0
            end
          end
          inherited ResultCard: TRhemCard
            Width = 1264
            Height = 329
            ExplicitTop = 308
            ExplicitWidth = 998
            ExplicitHeight = 321
            inherited GridTotals: TRhemDataGrid
              Top = 98
              Width = 1262
              Height = 230
              ExplicitTop = 98
              ExplicitWidth = 1262
              ExplicitHeight = 230
              Columns = <
                item
                  Position = 0
                  Text = 'Forma'
                  Width = 782
                  FieldName = 'method_description'
                end
                item
                  Alignment = taRightJustify
                  Position = 1
                  Text = 'Esperado'
                  Width = 160
                  FieldName = 'expected_cents'
                  Kind = ckMoney
                end
                item
                  Alignment = taRightJustify
                  Position = 2
                  Text = 'Contado'
                  Width = 160
                  FieldName = 'counted_cents'
                  Kind = ckMoney
                end
                item
                  Alignment = taRightJustify
                  Position = 3
                  Text = 'Diferen'#231'a'
                  Width = 160
                  FieldName = 'difference_cents'
                  Kind = ckMoney
                end>
            end
          end
          inherited SessionBody: TRhemCard
            Width = 1264
            Height = 345
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            Padding.Bottom = 16
            ExplicitWidth = 998
            ExplicitHeight = 337
            inherited SideCard: TRhemCard
              Left = 16
              Top = 16
              Height = 313
              Padding.Left = 16
              Padding.Top = 16
              Padding.Right = 16
              Padding.Bottom = 16
              ExplicitLeft = 16
              ExplicitTop = 16
              ExplicitHeight = 305
              inherited MovementCard: TRhemCard
                Left = 16
                Top = 16
                Width = 348
                ExplicitLeft = 16
                ExplicitTop = 16
                ExplicitWidth = 348
                inherited FieldKind: TRhemFormField
                  Width = 308
                  ExplicitTop = 82
                  ExplicitWidth = 308
                  ExplicitHeight = 58
                  inherited ComboKind: TComboBox
                    Width = 308
                    StyleElements = [seFont, seClient, seBorder]
                    ExplicitWidth = 308
                  end
                end
                inherited FieldAmount: TRhemFormField
                  Width = 308
                  Height = 58
                  ExplicitTop = 140
                  ExplicitWidth = 308
                  ExplicitHeight = 58
                  inherited EditAmount: TEdit
                    Width = 284
                    StyleElements = [seFont, seClient, seBorder]
                    ExplicitWidth = 284
                  end
                end
                inherited FieldReason: TRhemFormField
                  Top = 198
                  Width = 208
                  Height = 20
                  ExplicitTop = 198
                  ExplicitWidth = 208
                  ExplicitHeight = 20
                  inherited EditReason: TEdit
                    Width = 184
                    StyleElements = [seFont, seClient, seBorder]
                    ExplicitWidth = 184
                  end
                end
                inherited ButtonMovement: TRhemButton
                  Left = 236
                  Top = 216
                  Height = 0
                  ExplicitLeft = 236
                  ExplicitTop = 216
                  ExplicitHeight = 0
                end
              end
              inherited CloseCard: TRhemCard
                Left = 16
                Top = 262
                Width = 348
                Height = 35
                ExplicitLeft = 16
                ExplicitTop = 262
                ExplicitWidth = 348
                ExplicitHeight = 27
                inherited GridCount: TStringGrid
                  Top = 120
                  Width = 308
                  ExplicitTop = 120
                  ExplicitWidth = 308
                end
                inherited FieldClosingNote: TRhemFormField
                  Top = -79
                  Width = 308
                  Height = 58
                  ExplicitTop = -87
                  ExplicitWidth = 308
                  ExplicitHeight = 58
                  inherited EditClosingNote: TEdit
                    Width = 284
                    StyleElements = [seFont, seClient, seBorder]
                    ExplicitWidth = 284
                  end
                end
                inherited ButtonClose: TRhemButton
                  Top = -13
                  Width = 308
                  ExplicitTop = -21
                  ExplicitWidth = 308
                end
              end
            end
            inherited ListCard: TRhemCard
              Left = 412
              Top = 16
              Width = 836
              Height = 313
              ExplicitLeft = 412
              ExplicitTop = 16
              ExplicitWidth = 570
              ExplicitHeight = 305
              inherited GridMovements: TRhemDataGrid
                Top = 82
                Width = 834
                Height = 230
                ExplicitTop = 82
                ExplicitWidth = 834
                ExplicitHeight = 230
                Columns = <
                  item
                    Position = 0
                    Text = 'Tipo'
                    Width = 314
                    FieldName = 'kind_label'
                  end
                  item
                    Alignment = taRightJustify
                    Position = 1
                    Text = 'Valor'
                    Width = 120
                    FieldName = 'amount_cents'
                    Kind = ckMoney
                  end
                  item
                    Position = 2
                    Text = 'Motivo'
                    Width = 240
                    FieldName = 'reason'
                  end
                  item
                    Position = 3
                    Text = 'Quando'
                    Width = 160
                    FieldName = 'created_at'
                    Kind = ckDateTime
                  end>
              end
            end
          end
          inherited FooterBar: TRhemCard
            Top = 637
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            Padding.Bottom = 16
            ExplicitTop = 629
            ExplicitWidth = 998
            inherited LabelMessage: TLabel
              Left = 16
              Top = 16
              Width = 1232
              StyleElements = [seFont, seClient, seBorder]
            end
          end
        end
      end
      inline OrdersFrame: TOrdersFrame
        Left = 0
        Top = 0
        Width = 1312
        Height = 673
        Align = alClient
        TabOrder = 7
        Visible = False
        ExplicitWidth = 1046
        ExplicitHeight = 665
        inherited PageBody: TRhemCard
          Width = 1312
          Height = 673
          ExplicitWidth = 1046
          ExplicitHeight = 665
          inherited HeaderCard: TRhemCard
            Top = 16
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            ExplicitLeft = 24
            ExplicitTop = 16
            ExplicitWidth = 998
            inherited ButtonRefresh: TRhemButton
              Left = 1036
              Top = 26
              Height = 28
              ExplicitLeft = 770
              ExplicitTop = 26
              ExplicitHeight = 28
            end
            inherited ButtonNew: TRhemButton
              Left = 1080
              Top = 26
              Height = 28
              ExplicitLeft = 814
              ExplicitTop = 26
              ExplicitHeight = 28
            end
          end
          inherited TabsOrders: TTabControl
            Width = 1264
            ExplicitWidth = 998
          end
          inherited NewCard: TRhemCard
            Top = 88
            Width = 1264
            ExplicitTop = 88
            ExplicitWidth = 998
            inherited NewRow1: TRhemCard
              Width = 1224
              Padding.Left = 16
              Padding.Top = 16
              Padding.Right = 16
              Padding.Bottom = 16
              ExplicitWidth = 958
              inherited FieldChannel: TRhemFormField
                Left = 16
                Top = 16
                Height = 32
                ExplicitLeft = 16
                ExplicitTop = 16
                ExplicitHeight = 32
                inherited ComboChannel: TComboBox
                  Top = 26
                  StyleElements = [seFont, seClient, seBorder]
                  ExplicitTop = 26
                end
              end
              inherited FieldTable: TRhemFormField
                Left = 178
                Top = 16
                Height = 32
                ExplicitLeft = 178
                ExplicitTop = 16
                ExplicitHeight = 32
                inherited ComboTable: TComboBox
                  Top = 26
                  StyleElements = [seFont, seClient, seBorder]
                  ExplicitTop = 26
                end
              end
              inherited FieldZone: TRhemFormField
                Left = 340
                Top = 16
                Height = 32
                ExplicitLeft = 340
                ExplicitTop = 16
                ExplicitHeight = 32
                inherited ComboZone: TComboBox
                  Top = 26
                  StyleElements = [seFont, seClient, seBorder]
                  ExplicitTop = 26
                end
              end
              inherited FieldNote: TRhemFormField
                Left = 592
                Top = 16
                Height = 32
                ExplicitLeft = 592
                ExplicitTop = 16
                ExplicitHeight = 32
                inherited EditNote: TEdit
                  StyleElements = [seFont, seClient, seBorder]
                end
              end
            end
            inherited NewRow2: TRhemCard
              Width = 1224
              Padding.Left = 16
              Padding.Top = 16
              Padding.Right = 16
              Padding.Bottom = 16
              ExplicitWidth = 958
              inherited FieldCustomerSearch: TRhemFormField
                Left = 16
                Top = 16
                Height = 32
                ExplicitLeft = 16
                ExplicitTop = 16
                ExplicitHeight = 32
                inherited EditCustomerSearch: TEdit
                  StyleElements = [seFont, seClient, seBorder]
                end
              end
              inherited ButtonCustomerSearch: TRhemButton
                Left = 228
                Top = 34
                Height = 12
                ExplicitLeft = 228
                ExplicitTop = 34
                ExplicitHeight = 12
              end
              inherited FieldCustomer: TRhemFormField
                Left = 272
                Top = 16
                Height = 32
                ExplicitLeft = 272
                ExplicitTop = 16
                ExplicitHeight = 32
                inherited ComboCustomer: TComboBox
                  Top = 26
                  StyleElements = [seFont, seClient, seBorder]
                  ExplicitTop = 26
                end
              end
              inherited FieldAddress: TRhemFormField
                Left = 504
                Top = 16
                Height = 32
                ExplicitLeft = 504
                ExplicitTop = 16
                ExplicitHeight = 32
                inherited ComboAddress: TComboBox
                  Top = 26
                  StyleElements = [seFont, seClient, seBorder]
                  ExplicitTop = 26
                end
              end
              inherited CheckFinishOnPayment: TCheckBox
                Left = 736
                Top = 40
                Height = 4
                ExplicitLeft = 736
                ExplicitTop = 40
                ExplicitHeight = 4
              end
              inherited ButtonCreate: TRhemButton
                Left = 878
                Top = 34
                Height = 12
                ExplicitLeft = 878
                ExplicitTop = 34
                ExplicitHeight = 12
              end
              inherited ButtonCancelNew: TRhemButton
                Left = 976
                Top = 34
                Height = 12
                ExplicitLeft = 976
                ExplicitTop = 34
                ExplicitHeight = 12
              end
            end
          end
          inherited FooterBar: TRhemCard
            Top = 637
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            Padding.Bottom = 16
            ExplicitLeft = 24
            ExplicitTop = 629
            ExplicitWidth = 998
            inherited LabelMessage: TLabel
              Left = 16
              Top = 16
              Width = 1232
              StyleElements = [seFont, seClient, seBorder]
            end
          end
          inherited OrderBody: TRhemCard
            Width = 1264
            Height = 315
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            Padding.Bottom = 16
            ExplicitWidth = 998
            ExplicitHeight = 307
            inherited ActionsScroll: TScrollBox
              Left = 948
              Top = 16
              Height = 283
              ExplicitLeft = 682
              ExplicitTop = 16
              ExplicitHeight = 275
              inherited ActionsCard: TRhemCard
                inherited LabelSplit: TLabel
                  Top = 746
                  StyleElements = [seFont, seClient, seBorder]
                  ExplicitLeft = 16
                  ExplicitTop = 736
                end
                inherited FieldStage: TRhemFormField
                  inherited ComboStage: TComboBox
                    Top = 26
                    StyleElements = [seFont, seClient, seBorder]
                    ExplicitTop = 26
                  end
                end
                inherited ButtonStage: TRhemButton
                  ExplicitLeft = 16
                  ExplicitTop = 142
                  ExplicitWidth = 223
                end
                inherited FieldDiscount: TRhemFormField
                  inherited EditDiscount: TEdit
                    StyleElements = [seFont, seClient, seBorder]
                  end
                end
                inherited FieldDiscountReason: TRhemFormField
                  inherited EditDiscountReason: TEdit
                    StyleElements = [seFont, seClient, seBorder]
                  end
                end
                inherited CheckServiceFee: TCheckBox
                  ExplicitLeft = 16
                  ExplicitTop = 312
                  ExplicitWidth = 219
                end
                inherited ButtonCloseOrder: TRhemButton
                  ExplicitLeft = 16
                  ExplicitTop = 340
                  ExplicitWidth = 223
                end
                inherited ButtonReopen: TRhemButton
                  ExplicitLeft = 16
                  ExplicitTop = 382
                  ExplicitWidth = 223
                end
                inherited FieldMethod: TRhemFormField
                  inherited ComboMethod: TComboBox
                    Top = 26
                    StyleElements = [seFont, seClient, seBorder]
                    ExplicitTop = 26
                  end
                end
                inherited FieldPayAmount: TRhemFormField
                  inherited EditPayAmount: TEdit
                    StyleElements = [seFont, seClient, seBorder]
                  end
                end
                inherited ButtonPay: TRhemButton
                  ExplicitLeft = 16
                  ExplicitTop = 548
                  ExplicitWidth = 223
                end
                inherited SplitRow: TRhemCard
                  Padding.Left = 16
                  Padding.Top = 16
                  Padding.Right = 16
                  Padding.Bottom = 16
                  inherited FieldParts: TRhemFormField
                    Left = 16
                    Top = 16
                    Height = 26
                    ExplicitLeft = 16
                    ExplicitTop = 16
                    ExplicitHeight = 26
                    inherited EditParts: TEdit
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited ButtonSplit: TRhemButton
                    Left = 134
                    Top = 36
                    Width = 73
                    Height = 4
                    ExplicitLeft = 134
                    ExplicitTop = 36
                    ExplicitWidth = 73
                    ExplicitHeight = 4
                  end
                end
                inherited ButtonItemsValue: TRhemButton
                  ExplicitLeft = 16
                  ExplicitTop = 658
                  ExplicitWidth = 223
                end
                inherited PrintRow: TRhemCard
                  Top = 702
                  Padding.Left = 16
                  Padding.Top = 16
                  Padding.Right = 16
                  Padding.Bottom = 16
                  ExplicitLeft = 16
                  ExplicitTop = 702
                  ExplicitWidth = 223
                  inherited ButtonPrintBill: TRhemButton
                    Left = 16
                    Top = 16
                    Height = 8
                    ExplicitLeft = 16
                    ExplicitTop = 16
                    ExplicitHeight = 8
                  end
                  inherited ButtonPrintReceipt: TRhemButton
                    Left = 150
                    Top = 16
                    Width = 57
                    Height = 8
                    ExplicitLeft = 150
                    ExplicitTop = 16
                    ExplicitWidth = 57
                    ExplicitHeight = 8
                  end
                end
                inherited ButtonCancelOrder: TRhemButton
                  ExplicitLeft = 16
                  ExplicitTop = 1254
                  ExplicitWidth = 223
                end
              end
            end
            inherited MainCard: TRhemCard
              Left = 16
              Top = 16
              Width = 932
              Height = 283
              Padding.Left = 16
              Padding.Top = 16
              Padding.Right = 16
              Padding.Bottom = 16
              ExplicitLeft = 16
              ExplicitTop = 16
              ExplicitWidth = 666
              ExplicitHeight = 275
              inherited InfoCard: TRhemCard
                Left = 16
                Top = 16
                Width = 900
                ExplicitLeft = 16
                ExplicitTop = 16
                ExplicitWidth = 634
              end
              inherited ItemsRow: TRhemCard
                Left = 16
                Top = 120
                Width = 900
                Padding.Left = 16
                Padding.Top = 16
                Padding.Right = 16
                Padding.Bottom = 16
                ExplicitLeft = 16
                ExplicitTop = 120
                ExplicitWidth = 634
                inherited FieldProduct: TRhemFormField
                  Left = 16
                  Top = 16
                  Height = 32
                  ExplicitLeft = 16
                  ExplicitTop = 16
                  ExplicitHeight = 32
                  inherited ComboProduct: TComboBox
                    Top = 26
                    StyleElements = [seFont, seClient, seBorder]
                    ExplicitTop = 26
                  end
                end
                inherited FieldQuantity: TRhemFormField
                  Left = 358
                  Top = 16
                  Height = 32
                  ExplicitLeft = 358
                  ExplicitTop = 16
                  ExplicitHeight = 32
                  inherited EditQuantity: TEdit
                    StyleElements = [seFont, seClient, seBorder]
                  end
                end
                inherited ButtonAddItem: TRhemButton
                  Left = 440
                  Top = 34
                  Height = 12
                  ExplicitLeft = 440
                  ExplicitTop = 34
                  ExplicitHeight = 12
                end
              end
              inherited ItemsActions: TPanel
                Left = 16
                Top = 184
                Width = 900
                StyleElements = [seFont, seBorder]
                ExplicitLeft = 16
                ExplicitTop = 184
                ExplicitWidth = 634
                inherited ButtonCancelItem: TRhemButton
                  Top = 4
                  Height = 38
                  ExplicitTop = 4
                  ExplicitHeight = 38
                end
                inherited ButtonSend: TRhemButton
                  Left = 138
                  Top = 4
                  Height = 38
                  ExplicitLeft = 138
                  ExplicitTop = 4
                  ExplicitHeight = 38
                end
              end
              inherited OptionsCard: TRhemCard
                Left = 16
                Top = 232
                Width = 900
                Padding.Top = 16
                ExplicitLeft = 16
                ExplicitTop = 232
                ExplicitWidth = 634
                inherited OptionsHeader: TRhemCard
                  Top = 16
                  Width = 898
                  ExplicitTop = 16
                  ExplicitWidth = 632
                  inherited ButtonOptionMore: TRhemButton
                    Left = 776
                    ExplicitLeft = 510
                  end
                  inherited ButtonOptionLess: TRhemButton
                    Left = 658
                    ExplicitLeft = 392
                  end
                end
                inherited GridOptions: TRhemDataGrid
                  Top = 68
                  Width = 898
                  Height = 161
                  ExplicitTop = 68
                  ExplicitWidth = 898
                  ExplicitHeight = 161
                  Columns = <
                    item
                      Position = 0
                      Text = 'Pergunta'
                      Width = 478
                      FieldName = 'question'
                      Kind = ckTwoLine
                      SecondaryField = 'limits'
                      Sortable = False
                    end
                    item
                      Position = 1
                      Text = 'Escolha'
                      Width = 200
                      FieldName = 'description'
                      Sortable = False
                    end
                    item
                      Alignment = taRightJustify
                      Position = 2
                      Text = 'Adicional'
                      Width = 140
                      FieldName = 'price_label'
                      Sortable = False
                    end
                    item
                      Alignment = taRightJustify
                      Position = 3
                      Text = 'Qtde.'
                      Width = 80
                      FieldName = 'quantity'
                      Kind = ckNumber
                      Sortable = False
                    end>
                end
              end
              inherited GridItems: TRhemDataGrid
                Left = 16
                Top = 470
                Width = 900
                ExplicitLeft = 16
                ExplicitTop = 470
                ExplicitWidth = 900
                Columns = <
                  item
                    MinWidth = 44
                    Options = [coAllowClick, coEnabled, coParentBidiMode, coParentColor, coShowDropMark, coVisible, coAllowFocus, coEditable, coStyleColor]
                    Position = 0
                    Width = 44
                    Kind = ckSelect
                  end
                  item
                    Alignment = taRightJustify
                    Position = 1
                    Text = '#'
                    FieldName = 'line'
                    Kind = ckNumber
                  end
                  item
                    Position = 2
                    Text = 'Produto'
                    Width = 416
                    FieldName = 'description'
                  end
                  item
                    Alignment = taRightJustify
                    Position = 3
                    Text = 'Qtde.'
                    Width = 70
                    FieldName = 'quantity'
                    Kind = ckNumber
                  end
                  item
                    Alignment = taRightJustify
                    Position = 4
                    Text = 'Unit.'
                    Width = 100
                    FieldName = 'unit_price_cents'
                    Kind = ckMoney
                  end
                  item
                    Alignment = taRightJustify
                    Position = 5
                    Text = 'Total'
                    Width = 110
                    FieldName = 'total_cents'
                    Kind = ckMoney
                  end
                  item
                    Position = 6
                    Text = 'Situa'#231#227'o'
                    Width = 110
                    FieldName = 'status_label'
                  end>
              end
            end
          end
        end
      end
      inline PrintingFrame: TPrintingFrame
        Left = 0
        Top = 0
        Width = 1312
        Height = 673
        Align = alClient
        TabOrder = 8
        Visible = False
        ExplicitWidth = 1048
        ExplicitHeight = 673
        inherited PageBody: TRhemCard
          Width = 1312
          Height = 673
          ExplicitWidth = 1046
          ExplicitHeight = 665
          inherited HeaderCard: TRhemCard
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            ExplicitLeft = 24
            ExplicitTop = 16
            ExplicitWidth = 998
            inherited ButtonHeaderNew: TRhemButton
              Left = 1048
              Top = 26
              Height = 20
              ExplicitLeft = 782
              ExplicitTop = 26
              ExplicitHeight = 20
            end
          end
          inherited TabsMain: TRhemTabBar
            Width = 1264
            ExplicitWidth = 998
          end
          inherited FooterBar: TRhemCard
            Top = 637
            Width = 1264
            Padding.Left = 16
            Padding.Top = 16
            Padding.Right = 16
            Padding.Bottom = 16
            ExplicitLeft = 24
            ExplicitTop = 629
            ExplicitWidth = 998
            inherited LabelMessage: TLabel
              Left = 16
              Top = 16
              Width = 1232
              StyleElements = [seFont, seClient, seBorder]
            end
          end
          inherited CardPanelMain: TCardPanel
            Width = 1264
            Height = 513
            StyleElements = [seFont, seClient, seBorder]
            ExplicitWidth = 998
            ExplicitHeight = 505
            inherited CardQueue: TCard
              Width = 1264
              Height = 513
              StyleElements = [seFont, seClient, seBorder]
              ExplicitWidth = 998
              ExplicitHeight = 505
              inherited QueueBody: TRhemCard
                Width = 1264
                Height = 513
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                ExplicitWidth = 998
                ExplicitHeight = 505
                inherited PreviewCard: TRhemCard
                  Left = 808
                  Height = 481
                  ExplicitLeft = 542
                  ExplicitTop = 16
                  ExplicitHeight = 473
                  inherited MemoPreview: TMemo
                    Top = 76
                    Height = 337
                    StyleElements = [seFont, seClient, seBorder]
                    ExplicitTop = 76
                    ExplicitHeight = 329
                  end
                  inherited PreviewActions: TRhemCard
                    Left = 20
                    Top = 425
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitLeft = 20
                    ExplicitTop = 417
                    inherited ButtonPrint: TRhemButton
                      Left = 244
                      Top = 16
                      Height = 8
                      ExplicitLeft = 244
                      ExplicitTop = 16
                      ExplicitHeight = 8
                    end
                    inherited ButtonMarkPrinted: TRhemButton
                      Left = -2
                      Top = 16
                      Height = 8
                      ExplicitLeft = -2
                      ExplicitTop = 16
                      ExplicitHeight = 8
                    end
                    inherited ButtonReprint: TRhemButton
                      Left = 116
                      Top = 16
                      Height = 8
                      ExplicitLeft = 116
                      ExplicitTop = 16
                      ExplicitHeight = 8
                    end
                  end
                end
                inherited QueueList: TRhemCard
                  Left = 16
                  Width = 776
                  Height = 481
                  Padding.Top = 16
                  ExplicitLeft = 16
                  ExplicitWidth = 510
                  ExplicitHeight = 473
                  inherited QueueToolbar: TRhemCard
                    Top = 16
                    Width = 774
                    ExplicitLeft = 1
                    ExplicitTop = 16
                    ExplicitWidth = 508
                    inherited StatusQueue: TRhemTabBar
                      Left = 16
                      ExplicitLeft = 16
                    end
                    inherited CheckAutoPrint: TCheckBox
                      Left = 328
                      Width = 386
                      ExplicitLeft = 328
                      ExplicitWidth = 120
                    end
                    inherited ButtonQueueRefresh: TRhemButton
                      Left = 722
                      Top = 14
                      ExplicitLeft = 456
                      ExplicitTop = 14
                    end
                  end
                  inherited QueueSettings: TRhemCard
                    Top = 404
                    Width = 774
                    ExplicitTop = 396
                    ExplicitWidth = 508
                    inherited FieldCashPrinter: TRhemFormField
                      inherited ComboCashPrinter: TComboBox
                        Top = 26
                        StyleElements = [seFont, seClient, seBorder]
                        ExplicitTop = 26
                      end
                    end
                  end
                  inherited GridJobs: TRhemDataGrid
                    Top = 80
                    Width = 774
                    Height = 324
                    ExplicitTop = 80
                    ExplicitWidth = 774
                    ExplicitHeight = 324
                    Columns = <
                      item
                        Alignment = taRightJustify
                        Position = 0
                        Text = 'Pedido'
                        Width = 80
                        FieldName = 'order_number'
                        Kind = ckNumber
                      end
                      item
                        Position = 1
                        Text = 'Tipo'
                        Width = 110
                        FieldName = 'kind_label'
                      end
                      item
                        Position = 2
                        Text = 'Setor'
                        Width = 354
                        FieldName = 'sector_label'
                      end
                      item
                        Position = 3
                        Text = 'Situa'#231#227'o'
                        Width = 100
                        FieldName = 'status_label'
                      end
                      item
                        Position = 4
                        Text = 'Criado em'
                        Width = 130
                        FieldName = 'created_at'
                        Kind = ckDateTime
                      end>
                  end
                end
              end
            end
            inherited CardSectors: TCard
              StyleElements = [seFont, seClient, seBorder]
              ExplicitHeight = 600
              inherited SectorsBody: TRhemCard
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                ExplicitHeight = 600
                inherited SectorEditor: TRhemCard
                  Left = 696
                  Height = 568
                  ExplicitLeft = 696
                  ExplicitTop = 16
                  ExplicitHeight = 568
                  inherited FieldSectorName: TRhemFormField
                    ExplicitLeft = 0
                    ExplicitTop = 0
                    ExplicitWidth = 300
                    inherited EditSectorName: TEdit
                      StyleElements = [seFont, seClient, seBorder]
                    end
                  end
                  inherited FieldSectorPrinter: TRhemFormField
                    inherited ComboSectorPrinter: TComboBox
                      Top = 26
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitTop = 26
                    end
                  end
                  inherited SectorNetworkRow: TRhemCard
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitLeft = 0
                    ExplicitTop = 0
                    ExplicitWidth = 300
                    inherited FieldSectorHost: TRhemFormField
                      Width = 190
                      ExplicitWidth = 190
                      inherited EditSectorHost: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited FieldSectorPort: TRhemFormField
                      ExplicitLeft = 200
                      inherited EditSectorPort: TEdit
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                  end
                  inherited SectorColumnsRow: TRhemCard
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    ExplicitLeft = 20
                    ExplicitTop = 286
                    ExplicitWidth = 320
                    inherited FieldSectorColumns: TRhemFormField
                      Left = 16
                      Top = 16
                      Height = 26
                      ExplicitLeft = 16
                      ExplicitTop = 16
                      ExplicitHeight = 26
                      inherited ComboSectorColumns: TComboBox
                        StyleElements = [seFont, seClient, seBorder]
                      end
                    end
                    inherited CheckSectorActive: TCheckBox
                      Left = 186
                      Top = 42
                      Width = 118
                      Height = -4
                    end
                  end
                  inherited SectorEditorActions: TRhemCard
                    Top = 512
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                  end
                end
                inherited SectorList: TRhemCard
                  Left = 16
                  Width = 664
                  Height = 568
                  Padding.Top = 16
                end
              end
            end
            inherited CardLinks: TCard
              Width = 342
              Height = 186
              StyleElements = [seFont, seClient, seBorder]
              ExplicitWidth = 342
              ExplicitHeight = 186
              inherited LinksBody: TRhemCard
                Width = 342
                Height = 186
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                ExplicitWidth = 342
                ExplicitHeight = 186
                inherited LinkEditor: TRhemCard
                  Left = -34
                  Height = 154
                  ExplicitLeft = -34
                  ExplicitHeight = 154
                  inherited FieldLinkCategory: TRhemFormField
                    inherited ComboLinkCategory: TComboBox
                      Top = 26
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitTop = 26
                    end
                  end
                  inherited FieldLinkSector: TRhemFormField
                    inherited ComboLinkSector: TComboBox
                      Top = 26
                      StyleElements = [seFont, seClient, seBorder]
                      ExplicitTop = 26
                    end
                  end
                  inherited LinkEditorActions: TRhemCard
                    Top = 98
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                  end
                end
                inherited LinkList: TRhemCard
                  Left = 16
                  Width = 664
                  Height = 154
                  Padding.Top = 16
                end
              end
            end
            inherited CardNfce: TCard
              Width = 342
              Height = 186
              StyleElements = [seFont, seClient, seBorder]
              inherited NfceBody: TRhemCard
                Padding.Left = 16
                Padding.Right = 16
                Padding.Bottom = 16
                inherited NfceDetail: TRhemCard
                  inherited LabelNfceInfo: TLabel
                    StyleElements = [seFont, seClient, seBorder]
                  end
                  inherited NfceActions: TRhemCard
                    Padding.Left = 16
                    Padding.Top = 16
                    Padding.Right = 16
                    Padding.Bottom = 16
                    inherited NfceActionsTop: TRhemCard
                      Padding.Left = 16
                      Padding.Top = 16
                      Padding.Right = 16
                      Padding.Bottom = 16
                    end
                    inherited NfceActionsBottom: TRhemCard
                      Padding.Left = 16
                      Padding.Top = 16
                      Padding.Right = 16
                      Padding.Bottom = 16
                    end
                  end
                end
                inherited NfceList: TRhemCard
                  Padding.Top = 16
                end
              end
            end
          end
        end
      end
    end
  end
  object StatusBarMain: TStatusBar
    Left = 0
    Top = 737
    Width = 1280
    Height = 23
    Panels = <
      item
        Width = 420
      end
      item
        Width = 420
      end
      item
        Alignment = taRightJustify
        Width = 160
      end>
    SimpleText = 'API n'#227'o verificada'
    ExplicitTop = 729
    ExplicitWidth = 1278
  end
  object TimerHealth: TTimer
    Enabled = False
    Interval = 100
    OnTimer = TimerHealthTimer
    Left = 1100
    Top = 180
  end
  object TimerApiMonitor: TTimer
    Enabled = False
    Interval = 30000
    OnTimer = TimerApiMonitorTimer
    Left = 1100
    Top = 240
  end
end
