object ListingFrame: TListingFrame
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
      Caption = 'Listagem de demonstra'#231#227'o'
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
      Caption = 'Dados fict'#237'cios. Filtro somente em mem'#243'ria; nenhum cadastro '#233' consultado ou alterado.'
      WordWrap = True
    end
  end
  object PanelFilter: TPanel
    Left = 0
    Top = 106
    Width = 1000
    Height = 80
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 1
    object LabelFilter: TLabel
      Left = 24
      Top = 8
      Width = 160
      Height = 17
      Caption = 'Filtrar exemplos fict'#237'cios'
      FocusControl = EditFilter
    end
    object LabelCount: TLabel
      Left = 360
      Top = 40
      Width = 80
      Height = 17
      Caption = '0 exemplos'
    end
    object EditFilter: TEdit
      Left = 24
      Top = 34
      Width = 320
      Height = 25
      Hint = 'Filtra por c'#243'digo, descri'#231#227'o ou observa'#231#227'o'
      TabOrder = 0
      TextHint = 'Digite para filtrar exemplos'
      OnChange = EditFilterChange
    end
  end
  object LabelEmpty: TLabel
    AlignWithMargins = True
    Left = 24
    Top = 186
    Width = 952
    Height = 32
    Margins.Left = 24
    Margins.Top = 0
    Margins.Right = 24
    Margins.Bottom = 0
    Align = alTop
    AutoSize = False
    Caption = 'Nenhum exemplo encontrado. Ajuste o filtro.'
    Layout = tlCenter
    Visible = False
  end
  object ListViewItems: TListView
    AlignWithMargins = True
    Left = 24
    Top = 222
    Width = 952
    Height = 575
    Margins.Left = 24
    Margins.Top = 4
    Margins.Right = 24
    Margins.Bottom = 16
    Align = alClient
    Columns = <
      item
        Caption = 'C'#243'digo ilustrativo'
        Width = 150
      end
      item
        Caption = 'Descri'#231#227'o de exemplo'
        Width = 300
      end
      item
        Caption = 'Observa'#231#227'o'
        Width = 320
      end>
    GridLines = True
    ReadOnly = True
    RowSelect = True
    TabOrder = 2
    ViewStyle = vsReport
  end
end
