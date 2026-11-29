object DashboardFrame: TDashboardFrame
  Left = 0
  Top = 0
  Width = 1048
  Height = 673
  TabOrder = 0
  object PanelPage: TPanel
    Left = 0
    Top = 0
    Width = 1048
    Height = 673
    Align = alClient
    TabOrder = 0
    BevelOuter = bvNone
    ShowCaption = False
    ParentBackground = False
    StyleElements = [seFont, seBorder]
    object PanelHead: TPanel
      AlignWithMargins = True
      Margins.Left = 16
      Margins.Top = 12
      Margins.Right = 16
      Margins.Bottom = 0
      Left = 16
      Top = 12
      Width = 1016
      Height = 52
      Align = alTop
      TabOrder = 0
      BevelOuter = bvNone
      ShowCaption = False
      ParentBackground = False
      StyleElements = [seFont, seBorder]
      object LabelTitle: TLabel
        Left = 6
        Top = 0
        Width = 300
        Height = 30
        Caption = 'Vis'#227'o geral'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -21
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
      end
      object LabelSubtitle: TLabel
        Left = 6
        Top = 32
        Width = 500
        Height = 17
        Caption = 'Resumo da opera'#231#227'o'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
      end
      object LabelDemoBadge: TLabel
        Left = 520
        Top = 8
        Width = 220
        Height = 17
        Anchors = [akTop, akRight]
        Alignment = taRightJustify
        AutoSize = False
        Caption = 'DEMONSTRA'#199#195'O '#183' valores fict'#237'cios'
        Visible = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
      end
      object CheckBoxDemo: TCheckBox
        Left = 752
        Top = 16
        Width = 150
        Height = 19
        Anchors = [akTop, akRight]
        Hint = 'Exibe dados fict'#237'cios para apresenta'#231#227'o. Nunca grava nada.'
        Caption = 'Modo demonstra'#231#227'o'
        TabOrder = 0
        OnClick = CheckBoxDemoClick
      end
      object ComboBoxPeriod: TComboBox
        Left = 908
        Top = 12
        Width = 108
        Height = 25
        Hint = 'Per'#237'odo dos indicadores'
        Style = csDropDownList
        Anchors = [akTop, akRight]
        ItemIndex = 0
        TabOrder = 1
        Text = 'Hoje'
        OnChange = ComboBoxPeriodChange
        Items.Strings = (
          'Hoje'
          #218'ltimos 7 dias'
          #218'ltimos 30 dias')
      end
    end
    object PanelShortcuts: TPanel
      AlignWithMargins = True
      Margins.Left = 16
      Margins.Top = 0
      Margins.Right = 16
      Margins.Bottom = 12
      Left = 16
      Top = 600
      Width = 1016
      Height = 56
      Align = alBottom
      TabOrder = 2
      BevelOuter = bvNone
      ShowCaption = False
      ParentBackground = False
      StyleElements = [seFont, seBorder]
      object LabelShortcuts: TLabel
        Left = 6
        Top = 18
        Width = 120
        Height = 20
        Caption = 'Acesso r'#225'pido'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -14
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
      end
      object PanelShortcutProduct: TPanel
        Tag = 0
        Left = 140
        Top = 8
        Width = 184
        Height = 42
        Cursor = crHandPoint
        Hint = 'Abrir novo produto'
        Caption = 'Novo produto'
        TabOrder = 0
        OnClick = ButtonShortcutClick
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        object PanelShortcutProductBody: TPanel
          AlignWithMargins = True
          Margins.Left = 1
          Margins.Top = 1
          Margins.Right = 1
          Margins.Bottom = 1
          Tag = 0
          Left = 1
          Top = 1
          Width = 182
          Height = 40
          Align = alClient
          Cursor = crHandPoint
          Caption = 'Novo produto'
          TabOrder = 0
          OnClick = ButtonShortcutClick
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageShortcutProduct: TVirtualImage
            Left = 14
            Top = 10
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionAccent
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 2
            ImageName = 'catalog'
            Tag = 0
            Cursor = crHandPoint
            OnClick = ButtonShortcutClick
          end
          object LabelShortcutProduct: TLabel
            Left = 44
            Top = 11
            Width = 130
            Height = 19
            Caption = 'Novo produto'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            Tag = 0
            Cursor = crHandPoint
            OnClick = ButtonShortcutClick
          end
        end
      end
      object PanelShortcutTable: TPanel
        Tag = 1
        Left = 336
        Top = 8
        Width = 184
        Height = 42
        Cursor = crHandPoint
        Hint = 'Abrir nova mesa'
        Caption = 'Nova mesa'
        TabOrder = 1
        OnClick = ButtonShortcutClick
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        object PanelShortcutTableBody: TPanel
          AlignWithMargins = True
          Margins.Left = 1
          Margins.Top = 1
          Margins.Right = 1
          Margins.Bottom = 1
          Tag = 1
          Left = 1
          Top = 1
          Width = 182
          Height = 40
          Align = alClient
          Cursor = crHandPoint
          Caption = 'Nova mesa'
          TabOrder = 0
          OnClick = ButtonShortcutClick
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageShortcutTable: TVirtualImage
            Left = 14
            Top = 10
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionAccent
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 1
            ImageName = 'floor'
            Tag = 1
            Cursor = crHandPoint
            OnClick = ButtonShortcutClick
          end
          object LabelShortcutTable: TLabel
            Left = 44
            Top = 11
            Width = 130
            Height = 19
            Caption = 'Nova mesa'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            Tag = 1
            Cursor = crHandPoint
            OnClick = ButtonShortcutClick
          end
        end
      end
      object PanelShortcutMenu: TPanel
        Tag = 2
        Left = 532
        Top = 8
        Width = 184
        Height = 42
        Cursor = crHandPoint
        Hint = 'Abrir novo card'#225'pio'
        Caption = 'Novo card'#225'pio'
        TabOrder = 2
        OnClick = ButtonShortcutClick
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        object PanelShortcutMenuBody: TPanel
          AlignWithMargins = True
          Margins.Left = 1
          Margins.Top = 1
          Margins.Right = 1
          Margins.Bottom = 1
          Tag = 2
          Left = 1
          Top = 1
          Width = 182
          Height = 40
          Align = alClient
          Cursor = crHandPoint
          Caption = 'Novo card'#225'pio'
          TabOrder = 0
          OnClick = ButtonShortcutClick
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageShortcutMenu: TVirtualImage
            Left = 14
            Top = 10
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionAccent
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 3
            ImageName = 'menus'
            Tag = 2
            Cursor = crHandPoint
            OnClick = ButtonShortcutClick
          end
          object LabelShortcutMenu: TLabel
            Left = 44
            Top = 11
            Width = 130
            Height = 19
            Caption = 'Novo card'#225'pio'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            Tag = 2
            Cursor = crHandPoint
            OnClick = ButtonShortcutClick
          end
        end
      end
      object PanelShortcutUser: TPanel
        Tag = 3
        Left = 728
        Top = 8
        Width = 184
        Height = 42
        Cursor = crHandPoint
        Hint = 'Abrir novo usu'#225'rio'
        Caption = 'Novo usu'#225'rio'
        TabOrder = 3
        OnClick = ButtonShortcutClick
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        object PanelShortcutUserBody: TPanel
          AlignWithMargins = True
          Margins.Left = 1
          Margins.Top = 1
          Margins.Right = 1
          Margins.Bottom = 1
          Tag = 3
          Left = 1
          Top = 1
          Width = 182
          Height = 40
          Align = alClient
          Cursor = crHandPoint
          Caption = 'Novo usu'#225'rio'
          TabOrder = 0
          OnClick = ButtonShortcutClick
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object VirtualImageShortcutUser: TVirtualImage
            Left = 14
            Top = 10
            Width = 20
            Height = 20
            ImageCollection = IconsModule.ImageCollectionAccent
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 5
            ImageName = 'users'
            Tag = 3
            Cursor = crHandPoint
            OnClick = ButtonShortcutClick
          end
          object LabelShortcutUser: TLabel
            Left = 44
            Top = 11
            Width = 130
            Height = 19
            Caption = 'Novo usu'#225'rio'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            Tag = 3
            Cursor = crHandPoint
            OnClick = ButtonShortcutClick
          end
        end
      end
    end
    object GridPanelKpis: TGridPanel
      AlignWithMargins = True
      Margins.Left = 10
      Margins.Top = 6
      Margins.Right = 10
      Margins.Bottom = 0
      Left = 10
      Top = 70
      Width = 1028
      Height = 108
      Align = alTop
      TabOrder = 1
      BevelOuter = bvNone
      ColumnCollection = <
      item
        Value = 25.000000000000000000
      end
      item
        Value = 25.000000000000000000
      end
      item
        Value = 25.000000000000000000
      end
      item
        Value = 25.000000000000000000
      end>
      ControlCollection = <
      item
        Column = 0
        Control = PanelCardKpiRevenue
        Row = 0
      end
      item
        Column = 1
        Control = PanelCardKpiOrders
        Row = 0
      end
      item
        Column = 2
        Control = PanelCardKpiOccupancy
        Row = 0
      end
      item
        Column = 3
        Control = PanelCardKpiTicket
        Row = 0
      end>
      RowCollection = <
      item
        Value = 100.000000000000000000
      end>
      ShowCaption = False
      ParentBackground = False
      StyleElements = [seFont, seBorder]
      object PanelCardKpiRevenue: TPanel
        AlignWithMargins = True
        Margins.Left = 6
        Margins.Top = 6
        Margins.Right = 6
        Margins.Bottom = 6
        Left = 6
        Top = 6
        Width = 240
        Height = 100
        Align = alClient
        TabOrder = 0
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        object PanelCardKpiRevenueBody: TPanel
          AlignWithMargins = True
          Margins.Left = 1
          Margins.Top = 1
          Margins.Right = 1
          Margins.Bottom = 1
          Left = 1
          Top = 1
          Width = 100
          Height = 100
          Align = alClient
          TabOrder = 0
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object LabelKpiRevenueTitle: TLabel
            Left = 16
            Top = 12
            Width = 160
            Height = 19
            Caption = 'Faturamento'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
          end
          object VirtualImageKpiRevenue: TVirtualImage
            Left = 200
            Top = 12
            Width = 22
            Height = 22
            ImageCollection = IconsModule.ImageCollectionAccent
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 14
            ImageName = 'revenue'
            Anchors = [akTop, akRight]
          end
          object LabelKpiRevenueValue: TLabel
            Left = 16
            Top = 36
            Width = 220
            Height = 32
            Caption = #8212
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -24
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
          end
          object LabelKpiRevenueDetail: TLabel
            Left = 16
            Top = 72
            Width = 220
            Height = 17
            Caption = ''
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -12
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            Anchors = [akLeft, akTop, akRight]
            AutoSize = False
            EllipsisPosition = epEndEllipsis
          end
        end
      end
      object PanelCardKpiOrders: TPanel
        AlignWithMargins = True
        Margins.Left = 6
        Margins.Top = 6
        Margins.Right = 6
        Margins.Bottom = 6
        Left = 16
        Top = 6
        Width = 240
        Height = 100
        Align = alClient
        TabOrder = 1
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        object PanelCardKpiOrdersBody: TPanel
          AlignWithMargins = True
          Margins.Left = 1
          Margins.Top = 1
          Margins.Right = 1
          Margins.Bottom = 1
          Left = 1
          Top = 1
          Width = 100
          Height = 100
          Align = alClient
          TabOrder = 0
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object LabelKpiOrdersTitle: TLabel
            Left = 16
            Top = 12
            Width = 160
            Height = 19
            Caption = 'Pedidos'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
          end
          object VirtualImageKpiOrders: TVirtualImage
            Left = 200
            Top = 12
            Width = 22
            Height = 22
            ImageCollection = IconsModule.ImageCollectionAccent
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 15
            ImageName = 'orders'
            Anchors = [akTop, akRight]
          end
          object LabelKpiOrdersValue: TLabel
            Left = 16
            Top = 36
            Width = 220
            Height = 32
            Caption = #8212
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -24
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
          end
          object LabelKpiOrdersDetail: TLabel
            Left = 16
            Top = 72
            Width = 220
            Height = 17
            Caption = ''
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -12
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            Anchors = [akLeft, akTop, akRight]
            AutoSize = False
            EllipsisPosition = epEndEllipsis
          end
        end
      end
      object PanelCardKpiOccupancy: TPanel
        AlignWithMargins = True
        Margins.Left = 6
        Margins.Top = 6
        Margins.Right = 6
        Margins.Bottom = 6
        Left = 26
        Top = 6
        Width = 240
        Height = 100
        Align = alClient
        TabOrder = 2
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        object PanelCardKpiOccupancyBody: TPanel
          AlignWithMargins = True
          Margins.Left = 1
          Margins.Top = 1
          Margins.Right = 1
          Margins.Bottom = 1
          Left = 1
          Top = 1
          Width = 100
          Height = 100
          Align = alClient
          TabOrder = 0
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object LabelKpiOccupancyTitle: TLabel
            Left = 16
            Top = 12
            Width = 160
            Height = 19
            Caption = 'Ocupa'#231#227'o do sal'#227'o'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
          end
          object VirtualImageKpiOccupancy: TVirtualImage
            Left = 200
            Top = 12
            Width = 22
            Height = 22
            ImageCollection = IconsModule.ImageCollectionAccent
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 16
            ImageName = 'occupancy'
            Anchors = [akTop, akRight]
          end
          object LabelKpiOccupancyValue: TLabel
            Left = 16
            Top = 36
            Width = 220
            Height = 32
            Caption = #8212
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -24
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
          end
          object LabelKpiOccupancyDetail: TLabel
            Left = 16
            Top = 72
            Width = 220
            Height = 17
            Caption = ''
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -12
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            Anchors = [akLeft, akTop, akRight]
            AutoSize = False
            EllipsisPosition = epEndEllipsis
          end
        end
      end
      object PanelCardKpiTicket: TPanel
        AlignWithMargins = True
        Margins.Left = 6
        Margins.Top = 6
        Margins.Right = 6
        Margins.Bottom = 6
        Left = 36
        Top = 6
        Width = 240
        Height = 100
        Align = alClient
        TabOrder = 3
        BevelOuter = bvNone
        ShowCaption = False
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        object PanelCardKpiTicketBody: TPanel
          AlignWithMargins = True
          Margins.Left = 1
          Margins.Top = 1
          Margins.Right = 1
          Margins.Bottom = 1
          Left = 1
          Top = 1
          Width = 100
          Height = 100
          Align = alClient
          TabOrder = 0
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object LabelKpiTicketTitle: TLabel
            Left = 16
            Top = 12
            Width = 160
            Height = 19
            Caption = 'Ticket m'#233'dio'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
          end
          object VirtualImageKpiTicket: TVirtualImage
            Left = 200
            Top = 12
            Width = 22
            Height = 22
            ImageCollection = IconsModule.ImageCollectionAccent
            ImageWidth = 0
            ImageHeight = 0
            ImageIndex = 17
            ImageName = 'ticket'
            Anchors = [akTop, akRight]
          end
          object LabelKpiTicketValue: TLabel
            Left = 16
            Top = 36
            Width = 220
            Height = 32
            Caption = #8212
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -24
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
          end
          object LabelKpiTicketDetail: TLabel
            Left = 16
            Top = 72
            Width = 220
            Height = 17
            Caption = ''
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -12
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            Anchors = [akLeft, akTop, akRight]
            AutoSize = False
            EllipsisPosition = epEndEllipsis
          end
        end
      end
    end
    object GridPanelBody: TGridPanel
      AlignWithMargins = True
      Margins.Left = 10
      Margins.Top = 0
      Margins.Right = 10
      Margins.Bottom = 0
      Left = 10
      Top = 178
      Width = 1028
      Height = 410
      Align = alClient
      TabOrder = 3
      BevelOuter = bvNone
      ColumnCollection = <
      item
        Value = 100.000000000000000000
      end>
      ControlCollection = <
      item
        Column = 0
        Control = GridPanelCharts
        Row = 0
      end
      item
        Column = 0
        Control = GridPanelOperations
        Row = 1
      end>
      RowCollection = <
      item
        Value = 50.000000000000000000
      end
      item
        Value = 50.000000000000000000
      end>
      ShowCaption = False
      ParentBackground = False
      StyleElements = [seFont, seBorder]
      object GridPanelCharts: TGridPanel
        Left = 0
        Top = 0
        Width = 1028
        Height = 205
        Align = alClient
        TabOrder = 0
        BevelOuter = bvNone
        ColumnCollection = <
      item
        Value = 62.000000000000000000
      end
      item
        Value = 38.000000000000000000
      end>
        ControlCollection = <
      item
        Column = 0
        Control = PanelCardSales
        Row = 0
      end
      item
        Column = 1
        Control = PanelCardChannels
        Row = 0
      end>
        RowCollection = <
      item
        Value = 100.000000000000000000
      end>
        ShowCaption = False
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        object PanelCardSales: TPanel
          AlignWithMargins = True
          Margins.Left = 6
          Margins.Top = 6
          Margins.Right = 6
          Margins.Bottom = 6
          Left = 6
          Top = 6
          Width = 240
          Height = 100
          Align = alClient
          TabOrder = 0
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object PanelCardSalesBody: TPanel
            AlignWithMargins = True
            Margins.Left = 1
            Margins.Top = 1
            Margins.Right = 1
            Margins.Bottom = 1
            Left = 1
            Top = 1
            Width = 100
            Height = 100
            Align = alClient
            TabOrder = 0
            BevelOuter = bvNone
            ShowCaption = False
            ParentBackground = False
            StyleElements = [seFont, seBorder]
            object PanelCardSalesHead: TPanel
              Left = 0
              Top = 0
              Width = 300
              Height = 40
              Align = alTop
              TabOrder = 1
              BevelOuter = bvNone
              ShowCaption = False
              ParentBackground = False
              StyleElements = [seFont, seBorder]
              object VirtualImageCardSales: TVirtualImage
                Left = 16
                Top = 10
                Width = 20
                Height = 20
                ImageCollection = IconsModule.ImageCollectionAccent
                ImageWidth = 0
                ImageHeight = 0
                ImageIndex = 22
                ImageName = 'chart'
              end
              object LabelCardSalesTitle: TLabel
                Left = 44
                Top = 10
                Width = 220
                Height = 21
                Caption = 'Movimento de vendas'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -15
                Font.Name = 'Segoe UI'
                Font.Style = [fsBold]
                ParentFont = False
              end
              object LabelCardSalesNote: TLabel
                Left = 120
                Top = 12
                Width = 170
                Height = 17
                Caption = ''
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                Alignment = taRightJustify
                Anchors = [akTop, akRight]
                AutoSize = False
              end
            end
            object ChartSales: TChart
              AlignWithMargins = True
              Margins.Left = 8
              Margins.Top = 4
              Margins.Right = 8
              Margins.Bottom = 8
              Left = 8
              Top = 40
              Width = 300
              Height = 150
              Legend.Visible = False
              Legend.Alignment = laRight
              Legend.Frame.Visible = False
              Legend.Shadow.Visible = False
              Legend.Transparent = True
              Title.Visible = False
              BottomAxis.Grid.Visible = False
              LeftAxis.Grid.Style = psDot
              View3D = False
              Align = alClient
              BevelOuter = bvNone
              TabOrder = 0
              DefaultCanvas = 'TGDIPlusCanvas'
              ColorPaletteIndex = 13
              object SeriesSales: TBarSeries
                Marks.Visible = False
                BarWidthPercent = 55
                XValues.Name = 'X'
                XValues.Order = loAscending
                YValues.Name = 'Bar'
                YValues.Order = loNone
              end
            end
            object LabelSalesEmpty: TLabel
              Left = 0
              Top = 0
              Width = 10
              Height = 10
              Caption = ''
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -13
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              Align = alClient
              Alignment = taCenter
              AutoSize = False
              Layout = tlCenter
              WordWrap = True
              Visible = False
            end
          end
        end
        object PanelCardChannels: TPanel
          AlignWithMargins = True
          Margins.Left = 6
          Margins.Top = 6
          Margins.Right = 6
          Margins.Bottom = 6
          Left = 16
          Top = 6
          Width = 240
          Height = 100
          Align = alClient
          TabOrder = 1
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object PanelCardChannelsBody: TPanel
            AlignWithMargins = True
            Margins.Left = 1
            Margins.Top = 1
            Margins.Right = 1
            Margins.Bottom = 1
            Left = 1
            Top = 1
            Width = 100
            Height = 100
            Align = alClient
            TabOrder = 0
            BevelOuter = bvNone
            ShowCaption = False
            ParentBackground = False
            StyleElements = [seFont, seBorder]
            object PanelCardChannelsHead: TPanel
              Left = 0
              Top = 0
              Width = 300
              Height = 40
              Align = alTop
              TabOrder = 1
              BevelOuter = bvNone
              ShowCaption = False
              ParentBackground = False
              StyleElements = [seFont, seBorder]
              object VirtualImageCardChannels: TVirtualImage
                Left = 16
                Top = 10
                Width = 20
                Height = 20
                ImageCollection = IconsModule.ImageCollectionAccent
                ImageWidth = 0
                ImageHeight = 0
                ImageIndex = 23
                ImageName = 'pie'
              end
              object LabelCardChannelsTitle: TLabel
                Left = 44
                Top = 10
                Width = 220
                Height = 21
                Caption = 'Vendas por canal'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -15
                Font.Name = 'Segoe UI'
                Font.Style = [fsBold]
                ParentFont = False
              end
              object LabelCardChannelsNote: TLabel
                Left = 120
                Top = 12
                Width = 170
                Height = 17
                Caption = ''
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                Alignment = taRightJustify
                Anchors = [akTop, akRight]
                AutoSize = False
              end
            end
            object ChartChannels: TChart
              AlignWithMargins = True
              Margins.Left = 8
              Margins.Top = 4
              Margins.Right = 8
              Margins.Bottom = 8
              Left = 8
              Top = 40
              Width = 300
              Height = 150
              Legend.Visible = True
              Legend.Alignment = laRight
              Legend.Frame.Visible = False
              Legend.Shadow.Visible = False
              Legend.Transparent = True
              Title.Visible = False
              BottomAxis.Grid.Visible = False
              LeftAxis.Grid.Style = psDot
              View3D = False
              Align = alClient
              BevelOuter = bvNone
              TabOrder = 0
              DefaultCanvas = 'TGDIPlusCanvas'
              ColorPaletteIndex = 13
              object SeriesChannels: TPieSeries
                Marks.Visible = False
                XValues.Order = loAscending
                YValues.Name = 'Pie'
                YValues.Order = loNone
              end
            end
            object LabelChannelsEmpty: TLabel
              Left = 0
              Top = 0
              Width = 10
              Height = 10
              Caption = ''
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -13
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              Align = alClient
              Alignment = taCenter
              AutoSize = False
              Layout = tlCenter
              WordWrap = True
              Visible = False
            end
          end
        end
      end
      object GridPanelOperations: TGridPanel
        Left = 0
        Top = 205
        Width = 1028
        Height = 205
        Align = alClient
        TabOrder = 1
        BevelOuter = bvNone
        ColumnCollection = <
      item
        Value = 55.000000000000000000
      end
      item
        Value = 45.000000000000000000
      end>
        ControlCollection = <
      item
        Column = 0
        Control = PanelCardTables
        Row = 0
      end
      item
        Column = 1
        Control = PanelCardOrders
        Row = 0
      end>
        RowCollection = <
      item
        Value = 100.000000000000000000
      end>
        ShowCaption = False
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        object PanelCardTables: TPanel
          AlignWithMargins = True
          Margins.Left = 6
          Margins.Top = 6
          Margins.Right = 6
          Margins.Bottom = 6
          Left = 6
          Top = 6
          Width = 240
          Height = 100
          Align = alClient
          TabOrder = 0
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object PanelCardTablesBody: TPanel
            AlignWithMargins = True
            Margins.Left = 1
            Margins.Top = 1
            Margins.Right = 1
            Margins.Bottom = 1
            Left = 1
            Top = 1
            Width = 100
            Height = 100
            Align = alClient
            TabOrder = 0
            BevelOuter = bvNone
            ShowCaption = False
            ParentBackground = False
            StyleElements = [seFont, seBorder]
            object PanelCardTablesHead: TPanel
              Left = 0
              Top = 0
              Width = 300
              Height = 40
              Align = alTop
              TabOrder = 1
              BevelOuter = bvNone
              ShowCaption = False
              ParentBackground = False
              StyleElements = [seFont, seBorder]
              object VirtualImageCardTables: TVirtualImage
                Left = 16
                Top = 10
                Width = 20
                Height = 20
                ImageCollection = IconsModule.ImageCollectionAccent
                ImageWidth = 0
                ImageHeight = 0
                ImageIndex = 16
                ImageName = 'occupancy'
              end
              object LabelCardTablesTitle: TLabel
                Left = 44
                Top = 10
                Width = 220
                Height = 21
                Caption = 'Ocupa'#231#227'o do sal'#227'o'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -15
                Font.Name = 'Segoe UI'
                Font.Style = [fsBold]
                ParentFont = False
              end
              object LabelCardTablesNote: TLabel
                Left = 120
                Top = 12
                Width = 170
                Height = 17
                Caption = ''
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                Alignment = taRightJustify
                Anchors = [akTop, akRight]
                AutoSize = False
              end
            end
            object ScrollBoxTables: TScrollBox
              AlignWithMargins = True
              Margins.Left = 12
              Margins.Top = 4
              Margins.Right = 12
              Margins.Bottom = 4
              Left = 12
              Top = 44
              Width = 300
              Height = 120
              VertScrollBar.Tracking = True
              Align = alClient
              BorderStyle = bsNone
              ParentBackground = True
              TabOrder = 0
              object FlowPanelTables: TFlowPanel
                Left = 0
                Top = 0
                Width = 280
                Height = 40
                Align = alTop
                AutoSize = True
                BevelOuter = bvNone
                ShowCaption = False
                ParentBackground = True
                TabOrder = 0
              end
            end
            object LabelTablesLegend: TLabel
              Left = 12
              Top = 0
              Width = 300
              Height = 20
              Caption = ''
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -12
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              AlignWithMargins = True
              Margins.Left = 14
              Margins.Top = 0
              Margins.Right = 12
              Margins.Bottom = 8
              Align = alBottom
              AutoSize = False
            end
          end
        end
        object PanelCardOrders: TPanel
          AlignWithMargins = True
          Margins.Left = 6
          Margins.Top = 6
          Margins.Right = 6
          Margins.Bottom = 6
          Left = 16
          Top = 6
          Width = 240
          Height = 100
          Align = alClient
          TabOrder = 1
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          object PanelCardOrdersBody: TPanel
            AlignWithMargins = True
            Margins.Left = 1
            Margins.Top = 1
            Margins.Right = 1
            Margins.Bottom = 1
            Left = 1
            Top = 1
            Width = 100
            Height = 100
            Align = alClient
            TabOrder = 0
            BevelOuter = bvNone
            ShowCaption = False
            ParentBackground = False
            StyleElements = [seFont, seBorder]
            object PanelCardOrdersHead: TPanel
              Left = 0
              Top = 0
              Width = 300
              Height = 40
              Align = alTop
              TabOrder = 1
              BevelOuter = bvNone
              ShowCaption = False
              ParentBackground = False
              StyleElements = [seFont, seBorder]
              object VirtualImageCardOrders: TVirtualImage
                Left = 16
                Top = 10
                Width = 20
                Height = 20
                ImageCollection = IconsModule.ImageCollectionAccent
                ImageWidth = 0
                ImageHeight = 0
                ImageIndex = 24
                ImageName = 'list'
              end
              object LabelCardOrdersTitle: TLabel
                Left = 44
                Top = 10
                Width = 220
                Height = 21
                Caption = 'Pedidos recentes'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -15
                Font.Name = 'Segoe UI'
                Font.Style = [fsBold]
                ParentFont = False
              end
              object LabelCardOrdersNote: TLabel
                Left = 120
                Top = 12
                Width = 170
                Height = 17
                Caption = ''
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                Alignment = taRightJustify
                Anchors = [akTop, akRight]
                AutoSize = False
              end
            end
            object ListViewOrders: TListView
              AlignWithMargins = True
              Margins.Left = 12
              Margins.Top = 4
              Margins.Right = 12
              Margins.Bottom = 12
              Left = 12
              Top = 44
              Width = 300
              Height = 120
              Align = alClient
              BorderStyle = bsNone
              Columns = <
      item
        Caption = 'Pedido'
        Width = 90
      end
      item
        Caption = 'Origem'
        Width = 110
      end
      item
        Caption = 'Situa'#231#227'o'
        Width = 120
      end
      item
        Caption = 'Valor'
        Width = 90
      end>
              ReadOnly = True
              RowSelect = True
              TabOrder = 0
              ViewStyle = vsReport
            end
            object LabelOrdersEmpty: TLabel
              Left = 0
              Top = 0
              Width = 10
              Height = 10
              Caption = ''
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -13
              Font.Name = 'Segoe UI'
              Font.Style = []
              ParentFont = False
              Align = alClient
              Alignment = taCenter
              AutoSize = False
              Layout = tlCenter
              WordWrap = True
              Visible = False
            end
          end
        end
      end
    end
  end
end
