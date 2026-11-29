object DashboardFrame: TDashboardFrame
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
      Caption = 'Vis'#227'o geral'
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
      Caption = 'DEMONSTRA'#199#195'O - Todos os valores s'#227'o fict'#237'cios. Sem opera'#231#245'es ou dados comerciais persistidos.'
      WordWrap = True
    end
  end
  object ScrollBoxContent: TScrollBox
    Left = 0
    Top = 106
    Width = 1000
    Height = 707
    VertScrollBar.Tracking = True
    Align = alClient
    BorderStyle = bsNone
    TabOrder = 1
    object GridPanelKpis: TGridPanel
      AlignWithMargins = True
      Left = 16
      Top = 16
      Width = 968
      Height = 136
      Margins.Left = 16
      Margins.Top = 16
      Margins.Right = 16
      Margins.Bottom = 8
      Align = alTop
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
          Control = PanelKpiSales
          Row = 0
        end
        item
          Column = 1
          Control = PanelKpiTables
          Row = 0
        end
        item
          Column = 2
          Control = PanelKpiOrders
          Row = 0
        end
        item
          Column = 3
          Control = PanelKpiTicket
          Row = 0
        end>
      RowCollection = <
        item
          Value = 100.000000000000000000
        end>
      ShowCaption = False
      TabOrder = 0
      object PanelKpiSales: TPanel
        AlignWithMargins = True
        Left = 8
        Top = 8
        Width = 226
        Height = 120
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alClient
        BevelKind = bkFlat
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object LabelKpiSalesTitle: TLabel
          Left = 16
          Top = 12
          Width = 200
          Height = 17
          Caption = 'Vendas ilustrativas'
        end
        object LabelKpiSalesValue: TLabel
          Left = 16
          Top = 36
          Width = 200
          Height = 40
          Caption = 'R$ 8.450'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -29
          Font.Name = 'Segoe UI'
          Font.Style = [fsBold]
          ParentFont = False
        end
        object LabelKpiSalesDetail: TLabel
          Left = 16
          Top = 84
          Width = 200
          Height = 30
          Anchors = [akLeft, akTop, akRight]
          AutoSize = False
          Caption = 'Valor fict'#237'cio - sem vendas realizadas'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
      end
      object PanelKpiTables: TPanel
        AlignWithMargins = True
        Left = 250
        Top = 8
        Width = 226
        Height = 120
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alClient
        BevelKind = bkFlat
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 1
        object LabelKpiTablesTitle: TLabel
          Left = 16
          Top = 12
          Width = 200
          Height = 17
          Caption = 'Mesas ilustrativas'
        end
        object LabelKpiTablesValue: TLabel
          Left = 16
          Top = 36
          Width = 200
          Height = 40
          Caption = '5 / 15'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -29
          Font.Name = 'Segoe UI'
          Font.Style = [fsBold]
          ParentFont = False
        end
        object LabelKpiTablesDetail: TLabel
          Left = 16
          Top = 84
          Width = 200
          Height = 30
          Anchors = [akLeft, akTop, akRight]
          AutoSize = False
          Caption = 'Mapa de demonstra'#231#227'o, sem ocupa'#231#227'o real'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
      end
      object PanelKpiOrders: TPanel
        AlignWithMargins = True
        Left = 492
        Top = 8
        Width = 226
        Height = 120
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alClient
        BevelKind = bkFlat
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 2
        object LabelKpiOrdersTitle: TLabel
          Left = 16
          Top = 12
          Width = 200
          Height = 17
          Caption = 'Pedidos ilustrativos'
        end
        object LabelKpiOrdersValue: TLabel
          Left = 16
          Top = 36
          Width = 200
          Height = 40
          Caption = '32'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -29
          Font.Name = 'Segoe UI'
          Font.Style = [fsBold]
          ParentFont = False
        end
        object LabelKpiOrdersDetail: TLabel
          Left = 16
          Top = 84
          Width = 200
          Height = 30
          Anchors = [akLeft, akTop, akRight]
          AutoSize = False
          Caption = 'N'#250'mero fict'#237'cio - nenhum pedido criado'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
      end
      object PanelKpiTicket: TPanel
        AlignWithMargins = True
        Left = 734
        Top = 8
        Width = 226
        Height = 120
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alClient
        BevelKind = bkFlat
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 3
        object LabelKpiTicketTitle: TLabel
          Left = 16
          Top = 12
          Width = 200
          Height = 17
          Caption = 'Ticket ilustrativo'
        end
        object LabelKpiTicketValue: TLabel
          Left = 16
          Top = 36
          Width = 200
          Height = 40
          Caption = 'R$ 112,50'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -29
          Font.Name = 'Segoe UI'
          Font.Style = [fsBold]
          ParentFont = False
        end
        object LabelKpiTicketDetail: TLabel
          Left = 16
          Top = 84
          Width = 200
          Height = 30
          Anchors = [akLeft, akTop, akRight]
          AutoSize = False
          Caption = 'Valor fict'#237'cio - sem c'#225'lculo operacional'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
      end
    end
    object GroupBoxNext: TGroupBox
      AlignWithMargins = True
      Left = 16
      Top = 168
      Width = 968
      Height = 110
      Margins.Left = 16
      Margins.Top = 8
      Margins.Right = 16
      Margins.Bottom = 16
      Align = alTop
      Caption = 'Pr'#243'ximas entregas'
      TabOrder = 1
      object LabelNext: TLabel
        AlignWithMargins = True
        Left = 14
        Top = 27
        Width = 940
        Height = 69
        Margins.Left = 12
        Margins.Top = 8
        Margins.Right = 12
        Margins.Bottom = 12
        Align = alClient
        AutoSize = False
        Caption = 'Gr'#225'fico de movimento e mapa de mesas ser'#227'o constru'#237'dos com dados reais nas fatias 3.4 e seguintes. Nenhum indicador desta p'#225'gina '#233' operacional.'
        WordWrap = True
      end
    end
  end
end
