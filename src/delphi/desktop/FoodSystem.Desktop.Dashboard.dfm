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
    Height = 96
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 0
    object LabelTitle: TLabel
      Left = 24
      Top = 12
      Width = 600
      Height = 37
      AutoSize = False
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
      Top = 54
      Width = 952
      Height = 36
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      Caption = 'Indicadores dos cadastros da empresa selecionada. Sem sess'#227'o, o gr'#225'fico mostra um exemplo ilustrativo.'
      WordWrap = True
    end
  end
  object GridPanelKpis: TGridPanel
    AlignWithMargins = True
    Left = 16
    Top = 104
    Width = 968
    Height = 128
    Margins.Left = 16
    Margins.Top = 8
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
        Control = PanelKpiCompanies
        Row = 0
      end
      item
        Column = 1
        Control = PanelKpiEstablishments
        Row = 0
      end
      item
        Column = 2
        Control = PanelKpiProducts
        Row = 0
      end
      item
        Column = 3
        Control = PanelKpiTables
        Row = 0
      end>
    RowCollection = <
      item
        Value = 100.000000000000000000
      end>
    ShowCaption = False
    TabOrder = 1
    object PanelKpiCompanies: TPanel
      AlignWithMargins = True
      Left = 8
      Top = 8
      Width = 226
      Height = 112
      Margins.Left = 8
      Margins.Top = 8
      Margins.Right = 8
      Margins.Bottom = 8
      Align = alClient
      BevelKind = bkFlat
      BevelOuter = bvNone
      ShowCaption = False
      TabOrder = 0
      object LabelKpiCompaniesTitle: TLabel
        Left = 16
        Top = 10
        Width = 200
        Height = 17
        Caption = 'Empresas'
      end
      object LabelKpiCompaniesValue: TLabel
        Left = 16
        Top = 32
        Width = 200
        Height = 40
        Caption = #8212
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -29
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
      end
      object LabelKpiCompaniesDetail: TLabel
        Left = 16
        Top = 78
        Width = 200
        Height = 28
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = 'Entre para consultar'
        WordWrap = True
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
      end
    end
    object PanelKpiEstablishments: TPanel
      AlignWithMargins = True
      Left = 250
      Top = 8
      Width = 226
      Height = 112
      Margins.Left = 8
      Margins.Top = 8
      Margins.Right = 8
      Margins.Bottom = 8
      Align = alClient
      BevelKind = bkFlat
      BevelOuter = bvNone
      ShowCaption = False
      TabOrder = 1
      object LabelKpiEstablishmentsTitle: TLabel
        Left = 16
        Top = 10
        Width = 200
        Height = 17
        Caption = 'Estabelecimentos'
      end
      object LabelKpiEstablishmentsValue: TLabel
        Left = 16
        Top = 32
        Width = 200
        Height = 40
        Caption = #8212
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -29
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
      end
      object LabelKpiEstablishmentsDetail: TLabel
        Left = 16
        Top = 78
        Width = 200
        Height = 28
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = 'Entre para consultar'
        WordWrap = True
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
      end
    end
    object PanelKpiProducts: TPanel
      AlignWithMargins = True
      Left = 492
      Top = 8
      Width = 226
      Height = 112
      Margins.Left = 8
      Margins.Top = 8
      Margins.Right = 8
      Margins.Bottom = 8
      Align = alClient
      BevelKind = bkFlat
      BevelOuter = bvNone
      ShowCaption = False
      TabOrder = 2
      object LabelKpiProductsTitle: TLabel
        Left = 16
        Top = 10
        Width = 200
        Height = 17
        Caption = 'Produtos ativos'
      end
      object LabelKpiProductsValue: TLabel
        Left = 16
        Top = 32
        Width = 200
        Height = 40
        Caption = #8212
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -29
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
      end
      object LabelKpiProductsDetail: TLabel
        Left = 16
        Top = 78
        Width = 200
        Height = 28
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = 'Entre para consultar'
        WordWrap = True
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
      end
    end
    object PanelKpiTables: TPanel
      AlignWithMargins = True
      Left = 734
      Top = 8
      Width = 226
      Height = 112
      Margins.Left = 8
      Margins.Top = 8
      Margins.Right = 8
      Margins.Bottom = 8
      Align = alClient
      BevelKind = bkFlat
      BevelOuter = bvNone
      ShowCaption = False
      TabOrder = 3
      object LabelKpiTablesTitle: TLabel
        Left = 16
        Top = 10
        Width = 200
        Height = 17
        Caption = 'Mesas ativas'
      end
      object LabelKpiTablesValue: TLabel
        Left = 16
        Top = 32
        Width = 200
        Height = 40
        Caption = #8212
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -29
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
      end
      object LabelKpiTablesDetail: TLabel
        Left = 16
        Top = 78
        Width = 200
        Height = 28
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = 'Entre para consultar'
        WordWrap = True
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
      end
    end
  end
  object ChartMain: TChart
    AlignWithMargins = True
    Left = 16
    Top = 248
    Width = 968
    Height = 549
    Margins.Left = 16
    Margins.Top = 8
    Margins.Right = 16
    Margins.Bottom = 16
    Legend.Visible = False
    Title.Font.Height = -16
    Title.Text.Strings = (
      'Exemplo ilustrativo')
    BottomAxis.LabelsFont.Height = -12
    LeftAxis.LabelsFont.Height = -12
    LeftAxis.Title.Caption = 'Quantidade'
    View3D = False
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    DefaultCanvas = 'TGDIPlusCanvas'
    ColorPaletteIndex = 13
    object SeriesMain: TBarSeries
      Marks.Visible = True
      BarWidthPercent = 50
      XValues.Name = 'X'
      XValues.Order = loAscending
      YValues.Name = 'Bar'
      YValues.Order = loNone
    end
  end
end
