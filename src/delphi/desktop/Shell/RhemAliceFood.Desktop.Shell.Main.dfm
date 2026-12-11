object MainForm: TMainForm
  Left = 0
  Top = 0
  Caption = 'RhemAlice-Food - Administrativo'
  ClientHeight = 760
  ClientWidth = 1280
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
  WindowState = wsMaximized
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  OnKeyDown = FormKeyDown
  OnMouseWheel = FormMouseWheel
  TextHeight = 17
  object PanelSidebar: TPanel
    Left = 0
    Top = 0
    Width = 232
    Height = 737
    Align = alLeft
    Color = $002D2316
    StyleElements = []
    TabOrder = 0
    BevelOuter = bvNone
    ShowCaption = False
    ParentBackground = False
    StyleElements = [seFont, seBorder]
    object PanelBrand: TPanel
      Left = 0
      Top = 0
      Width = 232
      Height = 64
      Align = alTop
      Color = $002D2316
      StyleElements = []
      TabOrder = 0
      BevelOuter = bvNone
      ShowCaption = False
      ParentBackground = False
      StyleElements = [seFont, seBorder]
      object PanelBrandLogo: TPanel
        Left = 16
        Top = 14
        Width = 36
        Height = 36
        Color = $006E760F
        StyleElements = []
        TabOrder = 0
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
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
      object LabelBrandName: TLabel
        Left = 62
        Top = 14
        Width = 150
        Height = 21
        Caption = 'RhemAlice-Food'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -15
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
        StyleElements = []
        Font.Color = clWhite
      end
      object LabelBrandTag: TLabel
        Left = 62
        Top = 36
        Width = 150
        Height = 15
        Caption = 'Administrativo'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -11
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        Font.Color = $00E1D5CB
      end
    end
    object ScrollNav: TScrollBox
      Left = 0
      Top = 64
      Width = 232
      Height = 600
      Align = alClient
      BorderStyle = bsNone
      Color = $002D2316
      TabOrder = 1
      StyleElements = [seFont, seBorder]
      HorzScrollBar.Visible = False
      VertScrollBar.Visible = False
      OnResize = ScrollNavResize
      object PaintGroupMain: TPaintBox
        AlignWithMargins = True
        Margins.Left = 10
        Margins.Top = 6
        Margins.Right = 10
        Margins.Bottom = 2
        Left = 10
        Top = 0
        Width = 212
        Height = 40
        Cursor = crHandPoint
        Align = alTop
        Tag = 0
        OnClick = GroupHeaderClick
        OnMouseEnter = GroupHeaderEnter
        OnMouseLeave = GroupHeaderLeave
        OnPaint = GroupHeaderPaint
      end
      object PanelGroupMain: TPanel
        Left = 0
        Top = 100
        Width = 232
        Height = 72
        Align = alTop
        BevelOuter = bvNone
        Color = $002D2316
        Padding.Left = 8
        ParentBackground = False
        ShowCaption = False
        StyleElements = [seFont, seBorder]
        TabOrder = 10
        object NavDashboard: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 0
          Left = 10
          Top = 0
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Dashboard'
          Align = alTop
          Caption = 'Dashboard'
          Color = $002D2316
          StyleElements = []
          TabOrder = 1
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavDashboard: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 0
            ImageName = 'dashboard'
            Tag = 0
            Hint = 'Dashboard'
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavDashboard: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Dashboard'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Tag = 0
            Cursor = crHandPoint
            Font.Color = $00E1D5CB
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
        object NavAccess: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 12
          Left = 10
          Top = 40
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Central de acesso'
          Align = alTop
          Caption = 'Central de acesso'
          Color = $002D2316
          StyleElements = []
          TabOrder = 30
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavAccess: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = -1
            ImageName = 'key'
            Hint = 'Central de acesso'
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavAccess: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Central de acesso'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = $00E1D5CB
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Cursor = crHandPoint
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
      end
      object PaintGroupOperation: TPaintBox
        AlignWithMargins = True
        Margins.Left = 10
        Margins.Top = 6
        Margins.Right = 10
        Margins.Bottom = 2
        Left = 10
        Top = 200
        Width = 212
        Height = 40
        Cursor = crHandPoint
        Align = alTop
        Tag = 1
        OnClick = GroupHeaderClick
        OnMouseEnter = GroupHeaderEnter
        OnMouseLeave = GroupHeaderLeave
        OnPaint = GroupHeaderPaint
      end
      object PanelGroupOperation: TPanel
        Left = 0
        Top = 300
        Width = 232
        Height = 144
        Align = alTop
        BevelOuter = bvNone
        Color = $002D2316
        Padding.Left = 8
        ParentBackground = False
        ShowCaption = False
        StyleElements = [seFont, seBorder]
        TabOrder = 11
        object NavFloor: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 1
          Left = 10
          Top = 0
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Sal'#227'o e mesas'
          Align = alTop
          Caption = 'Sal'#227'o e mesas'
          Color = $002D2316
          StyleElements = []
          TabOrder = 2
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavFloor: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 1
            ImageName = 'floor'
            Tag = 1
            Hint = 'Sal'#227'o e mesas'
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavFloor: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Sal'#227'o e mesas'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Tag = 1
            Cursor = crHandPoint
            Font.Color = $00E1D5CB
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
        object NavCash: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 6
          Left = 10
          Top = 40
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Caixa'
          Align = alTop
          Caption = 'Caixa'
          Color = $002D2316
          StyleElements = []
          TabOrder = 3
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavCash: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = -1
            ImageName = 'revenue'
            Tag = 6
            Hint = 'Caixa'
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavCash: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Caixa'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Tag = 6
            Cursor = crHandPoint
            Font.Color = $00E1D5CB
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
        object NavOrders: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 7
          Left = 10
          Top = 80
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Pedidos'
          Align = alTop
          Caption = 'Pedidos'
          Color = $002D2316
          StyleElements = []
          TabOrder = 3
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavOrders: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = -1
            ImageName = 'orders'
            Tag = 7
            Hint = 'Pedidos'
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavOrders: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Pedidos'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Tag = 7
            Cursor = crHandPoint
            Font.Color = $00E1D5CB
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
        object NavPrinting: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 8
          Left = 10
          Top = 120
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Impress'#227'o'
          Align = alTop
          Caption = 'Impress'#227'o'
          Color = $002D2316
          StyleElements = []
          TabOrder = 20
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavPrinting: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = -1
            ImageName = 'printer'
            Tag = 8
            Hint = 'Impress'#227'o'
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavPrinting: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Impress'#227'o'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Tag = 8
            Cursor = crHandPoint
            Font.Color = $00E1D5CB
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
      end
      object PaintGroupCatalog: TPaintBox
        AlignWithMargins = True
        Margins.Left = 10
        Margins.Top = 6
        Margins.Right = 10
        Margins.Bottom = 2
        Left = 10
        Top = 400
        Width = 212
        Height = 40
        Cursor = crHandPoint
        Align = alTop
        Tag = 2
        OnClick = GroupHeaderClick
        OnMouseEnter = GroupHeaderEnter
        OnMouseLeave = GroupHeaderLeave
        OnPaint = GroupHeaderPaint
      end
      object PanelGroupCatalog: TPanel
        Left = 0
        Top = 500
        Width = 232
        Height = 72
        Align = alTop
        BevelOuter = bvNone
        Color = $002D2316
        Padding.Left = 8
        ParentBackground = False
        ShowCaption = False
        StyleElements = [seFont, seBorder]
        TabOrder = 12
        object NavCatalog: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 2
          Left = 10
          Top = 0
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Cat'#225'logo'
          Align = alTop
          Caption = 'Cat'#225'logo'
          Color = $002D2316
          StyleElements = []
          TabOrder = 3
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavCatalog: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 2
            ImageName = 'catalog'
            Tag = 2
            Hint = 'Cat'#225'logo'
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavCatalog: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Cat'#225'logo'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Tag = 2
            Cursor = crHandPoint
            Font.Color = $00E1D5CB
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
        object NavMenus: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 3
          Left = 10
          Top = 40
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Card'#225'pios e pre'#231'os'
          Align = alTop
          Caption = 'Card'#225'pios e pre'#231'os'
          Color = $002D2316
          StyleElements = []
          TabOrder = 4
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavMenus: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 3
            ImageName = 'menus'
            Tag = 3
            Hint = 'Card'#225'pios e pre'#231'os'
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavMenus: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Card'#225'pios e pre'#231'os'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Tag = 3
            Cursor = crHandPoint
            Font.Color = $00E1D5CB
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
      end
      object PaintGroupManagement: TPaintBox
        AlignWithMargins = True
        Margins.Left = 10
        Margins.Top = 6
        Margins.Right = 10
        Margins.Bottom = 2
        Left = 10
        Top = 600
        Width = 212
        Height = 40
        Cursor = crHandPoint
        Align = alTop
        Tag = 3
        OnClick = GroupHeaderClick
        OnMouseEnter = GroupHeaderEnter
        OnMouseLeave = GroupHeaderLeave
        OnPaint = GroupHeaderPaint
      end
      object PanelGroupManagement: TPanel
        Left = 0
        Top = 700
        Width = 232
        Height = 180
        Align = alTop
        BevelOuter = bvNone
        Color = $002D2316
        Padding.Left = 8
        ParentBackground = False
        ShowCaption = False
        StyleElements = [seFont, seBorder]
        TabOrder = 13
        object NavCustomers: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 9
          Left = 10
          Top = 0
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Clientes'
          Align = alTop
          Caption = 'Clientes'
          Color = $002D2316
          StyleElements = []
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavCustomers: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 5
            ImageName = 'users'
            Tag = 9
            Hint = 'Clientes'
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavCustomers: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Clientes'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Tag = 9
            Cursor = crHandPoint
            Font.Color = $00E1D5CB
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
        object NavOrganization: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 4
          Left = 10
          Top = 40
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Organiza'#231#227'o'
          Align = alTop
          Caption = 'Organiza'#231#227'o'
          Color = $002D2316
          StyleElements = []
          TabOrder = 5
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavOrganization: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 4
            ImageName = 'organization'
            Tag = 4
            Hint = 'Organiza'#231#227'o'
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavOrganization: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Organiza'#231#227'o'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Tag = 4
            Cursor = crHandPoint
            Font.Color = $00E1D5CB
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
        object NavUsers: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 5
          Left = 10
          Top = 80
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Usu'#225'rios e perfis'
          Align = alTop
          Caption = 'Usu'#225'rios e perfis'
          Color = $002D2316
          StyleElements = []
          TabOrder = 6
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavUsers: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 5
            ImageName = 'users'
            Tag = 5
            Hint = 'Usu'#225'rios e perfis'
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavUsers: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Usu'#225'rios e perfis'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Tag = 5
            Cursor = crHandPoint
            Font.Color = $00E1D5CB
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
        object NavBackup: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 10
          Left = 10
          Top = 120
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Backup'
          Align = alTop
          Caption = 'Backup'
          Color = $002D2316
          StyleElements = []
          TabOrder = 40
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavBackup: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = -1
            ImageName = 'save'
            Hint = 'Backup'
            Tag = 10
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavBackup: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Backup'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = $00E1D5CB
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Cursor = crHandPoint
            Tag = 10
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
        object NavStock: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 13
          Left = 10
          Top = 120
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Estoque (abre no navegador)'
          Align = alTop
          Caption = 'Estoque'
          Color = $002D2316
          StyleElements = []
          TabOrder = 41
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavStock: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = -1
            ImageName = 'layers'
            Hint = 'Estoque (abre no navegador)'
            Tag = 13
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavStock: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Estoque'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = $00E1D5CB
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Cursor = crHandPoint
            Tag = 13
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
        object NavFinancial: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 14
          Left = 10
          Top = 120
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Financeiro (abre no navegador)'
          Align = alTop
          Caption = 'Financeiro'
          Color = $002D2316
          StyleElements = []
          TabOrder = 42
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavFinancial: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = -1
            ImageName = 'currency'
            Hint = 'Financeiro (abre no navegador)'
            Tag = 14
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavFinancial: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Financeiro'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = $00E1D5CB
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Cursor = crHandPoint
            Tag = 14
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
        object NavFiscal: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 15
          Left = 10
          Top = 120
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Fiscal (abre no navegador)'
          Align = alTop
          Caption = 'Fiscal'
          Color = $002D2316
          StyleElements = []
          TabOrder = 43
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavFiscal: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = -1
            ImageName = 'shield'
            Hint = 'Fiscal (abre no navegador)'
            Tag = 15
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavFiscal: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Fiscal'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = $00E1D5CB
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Cursor = crHandPoint
            Tag = 15
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
        object NavSupport: TPanel
          AlignWithMargins = True
          Margins.Left = 10
          Margins.Top = 0
          Margins.Right = 10
          Margins.Bottom = 0
          Tag = 11
          Left = 10
          Top = 160
          Width = 212
          Height = 36
          Cursor = crHandPoint
          Hint = 'Suporte'
          Align = alTop
          Caption = 'Suporte'
          Color = $002D2316
          StyleElements = []
          TabOrder = 40
          OnClick = NavigationItemClick
          OnMouseEnter = NavigationItemEnter
          OnMouseLeave = NavigationItemLeave
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageNavSupport: TVirtualImage
            Left = 12
            Top = 8
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionLight
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = -1
            ImageName = 'bell'
            Hint = 'Suporte'
            Tag = 11
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
          object LabelNavSupport: TLabel
            Left = 44
            Top = 9
            Width = 160
            Height = 19
            Caption = 'Suporte'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = $00E1D5CB
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            StyleElements = []
            Cursor = crHandPoint
            Tag = 11
            OnClick = NavigationItemClick
            OnMouseEnter = NavigationItemEnter
          end
        end
      end
    end
    object PanelNavThumb: TPanel
      Left = 226
      Top = 70
      Width = 3
      Height = 40
      BevelOuter = bvNone
      Color = $008B7464
      ParentBackground = False
      ShowCaption = False
      StyleElements = []
      TabOrder = 2
      Visible = False
    end
    object NavLogout: TPanel
      AlignWithMargins = True
      Margins.Left = 10
      Margins.Top = 0
      Margins.Right = 10
      Margins.Bottom = 6
      Left = 10
      Top = 700
      Width = 212
      Height = 36
      Cursor = crHandPoint
      Hint = 'Sair'
      Align = alBottom
      Caption = 'Sair'
      Color = $002D2316
      StyleElements = []
      TabOrder = 20
      OnClick = NavLogoutClick
      OnMouseEnter = NavigationItemEnter
      OnMouseLeave = NavigationItemLeave
      BevelOuter = bvNone
      ShowCaption = False
      ParentBackground = False
      StyleElements = [seFont, seBorder]
      object VirtualImageNavLogout: TVirtualImage
        Left = 12
        Top = 8
        Width = 20
        Height = 20
        ImageCollection = IconsModule.ImageCollectionLight
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = 7
        ImageName = 'logout'
        Hint = 'Sair'
        OnClick = NavLogoutClick
      end
      object LabelNavLogout: TLabel
        Left = 44
        Top = 9
        Width = 160
        Height = 19
        Caption = 'Sair'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -13
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        Cursor = crHandPoint
        Font.Color = $00E1D5CB
        OnClick = NavLogoutClick
      end
    end
    object NavCollapse: TPanel
      AlignWithMargins = True
      Margins.Left = 10
      Margins.Top = 0
      Margins.Right = 10
      Margins.Bottom = 0
      Left = 10
      Top = 656
      Width = 212
      Height = 36
      Cursor = crHandPoint
      Hint = 'Recolher menu'
      Align = alBottom
      Caption = 'Recolher menu'
      Color = $002D2316
      StyleElements = []
      TabOrder = 21
      OnClick = NavCollapseClick
      OnMouseEnter = NavigationItemEnter
      OnMouseLeave = NavigationItemLeave
      BevelOuter = bvNone
      ShowCaption = False
      ParentBackground = False
      StyleElements = [seFont, seBorder]
      object VirtualImageNavCollapse: TVirtualImage
        Left = 12
        Top = 8
        Width = 20
        Height = 20
        ImageCollection = IconsModule.ImageCollectionLight
        ImageWidth = 0
        ImageHeight = 0
        ImageIndex = 20
        ImageName = 'collapse'
        Hint = 'Recolher menu'
        OnClick = NavCollapseClick
      end
      object LabelNavCollapse: TLabel
        Left = 44
        Top = 9
        Width = 160
        Height = 19
        Caption = 'Recolher menu'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -13
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        StyleElements = []
        Cursor = crHandPoint
        Font.Color = $00E1D5CB
        OnClick = NavCollapseClick
      end
    end
  end
  object PanelContent: TPanel
    Left = 232
    Top = 0
    Width = 1048
    Height = 737
    Align = alClient
    TabOrder = 1
    BevelOuter = bvNone
    ShowCaption = False
    ParentBackground = False
    StyleElements = [seFont, seBorder]
    object PanelHeader: TPanel
      Left = 232
      Top = 0
      Width = 1048
      Height = 64
      Align = alTop
      TabOrder = 0
      BevelOuter = bvNone
      ShowCaption = False
      ParentBackground = False
      Padding.Left = 24
      Padding.Top = 10
      Padding.Right = 16
      Padding.Bottom = 10
      StyleElements = [seFont, seBorder]
      object PanelUser: TPanel
        Left = 856
        Top = 0
        Width = 176
        Height = 44
        Align = alRight
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        ParentColor = True
        StyleElements = [seFont, seBorder]
        Padding.Left = 8
        TabOrder = 5
        object VirtualImageUser: TVirtualImage
          Left = 0
          Top = 12
          Width = 20
          Height = 20
          ImageCollection = IconsModule.ImageCollectionAccent
          ImageWidth = 0
          ImageHeight = 0
          ImageName = 'user'
        end
        object LabelUserName: TLabel
          Left = 28
          Top = 2
          Width = 148
          Height = 19
          Anchors = [akLeft, akTop, akRight]
          AutoSize = False
          Caption = ''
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
          Caption = ''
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
        Left = 812
        Top = 0
        Width = 44
        Height = 44
        Align = alRight
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        ParentColor = True
        StyleElements = [seFont, seBorder]
        Cursor = crHandPoint
        Hint = 'Chamados das mesas'
        Caption = 'Chamados das mesas'
        TabOrder = 4
        OnClick = ButtonNotificationsClick
        object VirtualImageNotifications: TVirtualImage
          Left = 12
          Top = 12
          Width = 20
          Height = 20
          ImageCollection = IconsModule.ImageCollectionDark
          ImageWidth = 0
          ImageHeight = 0
          ImageName = 'bell'
          Cursor = crHandPoint
          Hint = 'Chamados das mesas'
          OnClick = ButtonNotificationsClick
        end
        object LabelNotificationCount: TLabel
          Left = 26
          Top = 4
          Width = 16
          Height = 16
          Alignment = taCenter
          AutoSize = False
          Caption = '0'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clRed
          Font.Height = -12
          Font.Name = 'Segoe UI'
          Font.Style = [fsBold]
          ParentFont = False
          Visible = False
          OnClick = ButtonNotificationsClick
        end
      end
      object PanelTheme: TPanel
        Left = 768
        Top = 0
        Width = 44
        Height = 44
        Align = alRight
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        ParentColor = True
        StyleElements = [seFont, seBorder]
        Cursor = crHandPoint
        Hint = 'Alternar tema claro/escuro'
        Caption = 'Alternar tema claro/escuro'
        TabOrder = 3
        OnClick = ButtonThemeClick
        object VirtualImageTheme: TVirtualImage
          Left = 12
          Top = 12
          Width = 20
          Height = 20
          ImageCollection = IconsModule.ImageCollectionDark
          ImageWidth = 0
          ImageHeight = 0
          ImageName = 'moon'
          Cursor = crHandPoint
          Hint = 'Alternar tema claro/escuro'
          OnClick = ButtonThemeClick
        end
      end
      object PanelEstablishment: TPanel
        Left = 424
        Top = 0
        Width = 192
        Height = 44
        Align = alRight
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        ParentColor = True
        StyleElements = [seFont, seBorder]
        Padding.Right = 12
        TabOrder = 1
        object LabelEstablishment: TLabel
          Left = 0
          Top = 0
          Width = 180
          Height = 15
          Align = alTop
          Caption = 'Estabelecimento'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -11
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
        end
        object ComboBoxEstablishment: TComboBox
          Left = 0
          Top = 17
          Width = 180
          Height = 25
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 2
          Margins.Right = 0
          Margins.Bottom = 0
          Hint = 'Estabelecimento (filial) em uso'
          Style = csDropDownList
          Enabled = False
          TabOrder = 0
          OnChange = ComboBoxEstablishmentChange
        end
      end
      object PanelCompany: TPanel
        Left = 232
        Top = 0
        Width = 192
        Height = 44
        Align = alRight
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        ParentColor = True
        StyleElements = [seFont, seBorder]
        Padding.Right = 12
        TabOrder = 0
        object LabelCompany: TLabel
          Left = 0
          Top = 0
          Width = 180
          Height = 15
          Align = alTop
          Caption = 'Empresa'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -11
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
        end
        object ComboBoxCompany: TComboBox
          Left = 0
          Top = 17
          Width = 180
          Height = 25
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 2
          Margins.Right = 0
          Margins.Bottom = 0
          Hint = 'Empresa em uso'
          Style = csDropDownList
          Enabled = False
          TabOrder = 0
          OnChange = ComboBoxCompanyChange
        end
      end
      object PanelHeaderTitle: TPanel
        Left = 24
        Top = 0
        Width = 200
        Height = 44
        Align = alClient
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        ParentColor = True
        StyleElements = [seFont, seBorder]
        TabOrder = 6
        object LabelPageTitle: TLabel
          Left = 0
          Top = 0
          Width = 200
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
        end
        object LabelPageContext: TLabel
          Left = 0
          Top = 22
          Width = 200
          Height = 18
          Align = alTop
          AutoSize = False
          Caption = ''
          EllipsisPosition = epEndEllipsis
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
        end
      end
    end
    object PanelHost: TPanel
      Left = 0
      Top = 64
      Width = 1048
      Height = 673
      Align = alClient
      TabOrder = 2
      BevelOuter = bvNone
      ShowCaption = False
      ParentBackground = False
      StyleElements = [seFont, seBorder]
      inline DashboardFrame: TDashboardFrame
        Left = 0
        Top = 0
        Width = 1048
        Height = 673
        Align = alClient
        TabOrder = 0
        Visible = True
      end
      inline FloorFrame: TFloorFrame
        Left = 0
        Top = 0
        Width = 1048
        Height = 673
        Align = alClient
        TabOrder = 1
        Visible = False
      end
      inline CatalogFrame: TCatalogFrame
        Left = 0
        Top = 0
        Width = 1048
        Height = 673
        Align = alClient
        TabOrder = 2
        Visible = False
      end
      inline MenusFrame: TMenusFrame
        Left = 0
        Top = 0
        Width = 1048
        Height = 673
        Align = alClient
        TabOrder = 3
        Visible = False
      end
      inline OrganizationFrame: TOrganizationFrame
        Left = 0
        Top = 0
        Width = 1048
        Height = 673
        Align = alClient
        TabOrder = 4
        Visible = False
      end
      inline UsersFrame: TUsersFrame
        Left = 0
        Top = 0
        Width = 1048
        Height = 673
        Align = alClient
        TabOrder = 5
        Visible = False
      end
      inline CashFrame: TCashFrame
        Left = 0
        Top = 0
        Width = 1048
        Height = 673
        Align = alClient
        TabOrder = 6
        Visible = False
      end
      inline OrdersFrame: TOrdersFrame
        Left = 0
        Top = 0
        Width = 1048
        Height = 673
        Align = alClient
        TabOrder = 7
        Visible = False
      end
      inline PrintingFrame: TPrintingFrame
        Left = 0
        Top = 0
        Width = 1048
        Height = 673
        Align = alClient
        TabOrder = 8
        Visible = False
      end
      inline CustomersFrame: TCustomersFrame
        Left = 0
        Top = 0
        Width = 1048
        Height = 673
        Align = alClient
        TabOrder = 9
        Visible = False
      end
      inline BackupFrame: TBackupFrame
        Left = 0
        Top = 0
        Width = 1048
        Height = 673
        Align = alClient
        TabOrder = 10
        Visible = False
      end
      inline AccessFrame: TAccessCenterFrame
        Left = 0
        Top = 0
        Width = 1048
        Height = 673
        Align = alClient
        TabOrder = 12
        Visible = False
      end
      inline SupportFrame: TSupportFrame
        Left = 0
        Top = 0
        Width = 1048
        Height = 673
        Align = alClient
        TabOrder = 10
        Visible = False
      end
    end
  end
  object StatusBarMain: TStatusBar
    Left = 232
    Top = 737
    Width = 1048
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
  end
  object CardRequestAlert: TRhemCard
    Left = 700
    Top = 500
    Width = 400
    Height = 132
    Anchors = [akRight, akBottom]
    Padding.Left = 16
    Padding.Top = 14
    Padding.Right = 16
    Padding.Bottom = 14
    Title = 'Chamado da mesa'
    TitleIcon = 'bell'
    Description = 'Mesa'
    Variant = cvElevated
    Visible = False
    object CardRequestAlertButtons: TRhemCard
      Left = 0
      Top = 4000
      Width = 368
      Height = 40
      Align = alBottom
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 10
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      object ButtonAlertOpen: TRhemButton
        Left = 1000
        Top = 0
        Width = 150
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkPrimary
        IconName = 'bell'
        Caption = 'Ver chamados'
        Hint = 'Abrir os chamados das mesas'
        OnClick = ButtonAlertOpenClick
      end
      object ButtonAlertDismiss: TRhemButton
        Left = 2000
        Top = 0
        Width = 120
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'x'
        Caption = 'Dispensar'
        Hint = 'Esconder este aviso at'#233' chegar um novo chamado'
        OnClick = ButtonAlertDismissClick
      end
    end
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
  object TimerRequests: TTimer
    Enabled = False
    Interval = 5000
    OnTimer = TimerRequestsTimer
    Left = 1100
    Top = 300
  end
  object TimerBlink: TTimer
    Enabled = False
    Interval = 500
    OnTimer = TimerBlinkTimer
    Left = 1100
    Top = 360
  end
end
