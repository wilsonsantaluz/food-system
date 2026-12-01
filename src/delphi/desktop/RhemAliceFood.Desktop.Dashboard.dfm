object DashboardFrame: TDashboardFrame
  Left = 0
  Top = 0
  Width = 1120
  Height = 760
  TabOrder = 0
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 300
    Height = 40
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 16
    Variant = cvPage
    object HeaderCard: TRhemCard
      Left = 0
      Top = 1000
      Width = 300
      Height = 64
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Dashboard'
      Description = 'Resumo de hoje'
      Variant = cvTransparent
      TitleStyle = tsPage
      TitleInline = True
      object ButtonRefresh: TRhemButton
        Left = 1000
        Top = 0
        Width = 36
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 10
        Margins.Right = 0
        Margins.Bottom = 10
        IconName = 'refresh'
        IconOnly = True
        Caption = 'Atualizar'
        Hint = 'Atualizar o resumo'
        OnClick = ButtonRefreshClick
      end
    end
    object MetricsRow: TRhemCard
      Left = 0
      Top = 2000
      Width = 300
      Height = 92
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 16
      Variant = cvTransparent
      object MetricSales: TRhemCard
        Left = 1000
        Top = 0
        Width = 250
        Height = 76
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 16
        Margins.Bottom = 0
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Title = #8212
        TitleIcon = 'revenue'
        Description = 'Vendas de hoje (pagas)'
        TitleStyle = tsMetric
      end
      object MetricTables: TRhemCard
        Left = 2000
        Top = 0
        Width = 250
        Height = 76
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 16
        Margins.Bottom = 0
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Title = #8212
        TitleIcon = 'floor'
        Description = 'Mesas ocupadas'
        TitleStyle = tsMetric
      end
      object MetricOrders: TRhemCard
        Left = 3000
        Top = 0
        Width = 250
        Height = 76
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 16
        Margins.Bottom = 0
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Title = #8212
        TitleIcon = 'orders'
        Description = 'Pedidos de hoje'
        TitleStyle = tsMetric
      end
      object MetricTicket: TRhemCard
        Left = 4000
        Top = 0
        Width = 250
        Height = 76
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Title = #8212
        TitleIcon = 'ticket'
        Description = 'Ticket m'#233'dio'
        TitleStyle = tsMetric
      end
    end
    object ShortcutsRow: TRhemCard
      Left = 0
      Top = 3000
      Width = 300
      Height = 52
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 16
      Variant = cvTransparent
      object ButtonShortcutOrders: TRhemButton
        Tag = 4
        Left = 1000
        Top = 0
        Width = 120
        Height = 36
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        Kind = bkPrimary
        IconName = 'orders'
        Caption = 'Pedidos'
        Hint = 'Abrir a tela de pedidos'
        OnClick = ButtonShortcutClick
      end
      object ButtonShortcutCash: TRhemButton
        Tag = 5
        Left = 2000
        Top = 0
        Width = 150
        Height = 36
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        IconName = 'currency'
        Caption = 'Caixa'
        Hint = 'Abrir, movimentar ou fechar o caixa'
        OnClick = ButtonShortcutClick
      end
      object ButtonShortcutProduct: TRhemButton
        Tag = 0
        Left = 3000
        Top = 0
        Width = 150
        Height = 36
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        IconName = 'plus'
        Caption = 'Novo produto'
        OnClick = ButtonShortcutClick
      end
      object ButtonShortcutTable: TRhemButton
        Tag = 1
        Left = 4000
        Top = 0
        Width = 130
        Height = 36
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        IconName = 'plus'
        Caption = 'Nova mesa'
        OnClick = ButtonShortcutClick
      end
      object ButtonShortcutMenu: TRhemButton
        Tag = 2
        Left = 5000
        Top = 0
        Width = 160
        Height = 36
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        IconName = 'plus'
        Caption = 'Novo card'#225'pio'
        OnClick = ButtonShortcutClick
      end
      object ButtonShortcutUser: TRhemButton
        Tag = 3
        Left = 6000
        Top = 0
        Width = 150
        Height = 36
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        IconName = 'plus'
        Caption = 'Novo usu'#225'rio'
        OnClick = ButtonShortcutClick
      end
    end
    object TablesCard: TRhemCard
      Left = 0
      Top = 0
      Width = 300
      Height = 40
      Align = alClient
      Padding.Left = 16
      Padding.Top = 0
      Padding.Right = 16
      Padding.Bottom = 12
      Title = 'Mesas'
      TitleIcon = 'floor'
      Description = 'Livres e ocupadas'
      object ScrollBoxTables: TScrollBox
        Left = 0
        Top = 0
        Width = 300
        Height = 120
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 4
        Margins.Right = 0
        Margins.Bottom = 0
        VertScrollBar.Tracking = True
        Align = alClient
        BorderStyle = bsNone
        ParentBackground = True
        object FlowPanelTables: TFlowPanel
          Left = 0
          Top = 1000
          Width = 280
          Height = 40
          Align = alTop
          AutoSize = True
          BevelOuter = bvNone
          ShowCaption = False
          ParentBackground = True
        end
      end
    end
    object ChartsColumn: TRhemCard
      Left = 5000
      Top = 0
      Width = 460
      Height = 40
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
      OnResize = ChartsColumnResize
      object SalesCard: TRhemCard
        Left = 0
        Top = 1000
        Width = 300
        Height = 300
        Align = alTop
        Padding.Left = 16
        Padding.Top = 0
        Padding.Right = 16
        Padding.Bottom = 12
        Title = 'Vendas de hoje por hora'
        TitleIcon = 'chart'
        Description = 'Total'
        object ChartSales: TChart
          Left = 0
          Top = 0
          Width = 300
          Height = 150
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 0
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
      end
      object ChannelsCard: TRhemCard
        Left = 0
        Top = 0
        Width = 300
        Height = 40
        Align = alClient
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 16
        Margins.Right = 0
        Margins.Bottom = 0
        Padding.Left = 16
        Padding.Top = 0
        Padding.Right = 16
        Padding.Bottom = 12
        Title = 'Vendas por canal'
        TitleIcon = 'pie'
        Description = 'Hoje'
        object ChartChannels: TChart
          Left = 0
          Top = 0
          Width = 300
          Height = 150
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 0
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
          DefaultCanvas = 'TGDIPlusCanvas'
          ColorPaletteIndex = 13
          object SeriesChannels: TPieSeries
            Marks.Visible = False
            XValues.Order = loAscending
            YValues.Name = 'Pie'
            YValues.Order = loNone
          end
        end
      end
    end
  end
end
