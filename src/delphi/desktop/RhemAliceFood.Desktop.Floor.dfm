object FloorFrame: TFloorFrame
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
      Caption = 'Sal'#227'o e mesas'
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
      Caption = 'Ambientes e mesas do estabelecimento selecionado (cadastro f'#237'sico, sem estados de atendimento).'
      WordWrap = True
    end
  end
  object PanelFooter: TPanel
    Left = 0
    Top = 781
    Width = 1000
    Height = 32
    Align = alBottom
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 2
    object LabelMessage: TLabel
      AlignWithMargins = True
      Left = 16
      Top = 3
      Width = 968
      Height = 26
      Margins.Left = 16
      Margins.Right = 16
      Align = alClient
      AutoSize = False
      Caption = 'Entre na tela Acesso para consultar os cadastros.'
      Layout = tlCenter
    end
  end
  object PageControlMain: TPageControl
    AlignWithMargins = True
    Left = 16
    Top = 96
    Width = 968
    Height = 685
    Margins.Left = 16
    Margins.Top = 0
    Margins.Right = 16
    Margins.Bottom = 0
    ActivePage = TabRoom
    Align = alClient
    TabOrder = 1
    OnChange = PageControlMainChange
    object TabRoom: TTabSheet
      Caption = 'Ambientes'
      object PanelRoomToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonRoomNew: TButton
          Tag = 0
          Left = 12
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Criar um novo registro (Ctrl+N)'
          Caption = 'Novo'
          TabOrder = 0
          OnClick = ButtonNewClick
        end
        object ButtonRoomSave: TButton
          Tag = 0
          Left = 108
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Gravar as altera'#231#245'es na API'
          Caption = 'Salvar'
          Enabled = False
          TabOrder = 1
          OnClick = ButtonSaveClick
        end
        object ButtonRoomCancel: TButton
          Tag = 0
          Left = 204
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Descartar as altera'#231#245'es do editor'
          Caption = 'Cancelar'
          Enabled = False
          TabOrder = 2
          OnClick = ButtonCancelClick
        end
        object ButtonRoomRefresh: TButton
          Tag = 0
          Left = 300
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Recarregar a lista da API'
          Caption = 'Atualizar'
          TabOrder = 3
          OnClick = ButtonRefreshClick
        end
        object EditRoomSearch: TEdit
          Tag = 0
          Left = 408
          Top = 16
          Width = 240
          Height = 25
          Hint = 'Digite e pressione Enter para pesquisar'
          TabOrder = 4
          TextHint = 'Pesquisar...'
          OnKeyPress = EditSearchKeyPress
        end
        object CheckRoomActiveOnly: TCheckBox
          Tag = 0
          Left = 664
          Top = 19
          Width = 140
          Height = 19
          Hint = 'Ocultar registros inativos'
          Caption = 'Somente ativos'
          TabOrder = 5
          OnClick = ButtonRefreshClick
        end
      end
      object GroupBoxRoomEditor: TGroupBox
        AlignWithMargins = True
        Left = 584
        Top = 64
        Width = 400
        Height = 560
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alRight
        Caption = 'Dados do ambiente'
        Enabled = False
        TabOrder = 1
        object LabelEditRoomName: TLabel
          Left = 16
          Top = 28
          Width = 300
          Height = 17
          Caption = 'Nome do ambiente'
          FocusControl = EditRoomName
        end
        object EditRoomName: TEdit
          Left = 16
          Top = 48
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          MaxLength = 80
          TabOrder = 0
          TextHint = 'Sal'#227'o, Varanda, Mezanino'
        end
        object LabelEditRoomPosition: TLabel
          Left = 16
          Top = 84
          Width = 300
          Height = 17
          Caption = 'Ordem de exibi'#231#227'o'
          FocusControl = EditRoomPosition
        end
        object EditRoomPosition: TEdit
          Left = 16
          Top = 104
          Width = 100
          Height = 25
          Tag = 0
          MaxLength = 4
          NumbersOnly = True
          TabOrder = 1
        end
        object CheckRoomActive: TCheckBox
          Left = 16
          Top = 140
          Width = 360
          Height = 19
          Caption = 'Ativo'
          TabOrder = 2
        end
      end
      object ListViewRoom: TListView
        Tag = 0
        AlignWithMargins = True
        Left = 8
        Top = 64
        Width = 560
        Height = 560
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alClient
        Columns = <
      item
        Caption = 'Nome'
        Width = 320
      end
      item
        Caption = 'Ordem'
        Width = 70
      end
      item
        Caption = 'Situa'#231#227'o'
        Width = 90
      end>
        GridLines = True
        HideSelection = False
        ReadOnly = True
        RowSelect = True
        TabOrder = 2
        ViewStyle = vsReport
        OnSelectItem = ListViewSelectItem
      end
    end
    object TabTable: TTabSheet
      Caption = 'Mesas'
      object PanelTableToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonTableNew: TButton
          Tag = 1
          Left = 12
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Criar um novo registro (Ctrl+N)'
          Caption = 'Novo'
          TabOrder = 0
          OnClick = ButtonNewClick
        end
        object ButtonTableSave: TButton
          Tag = 1
          Left = 108
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Gravar as altera'#231#245'es na API'
          Caption = 'Salvar'
          Enabled = False
          TabOrder = 1
          OnClick = ButtonSaveClick
        end
        object ButtonTableCancel: TButton
          Tag = 1
          Left = 204
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Descartar as altera'#231#245'es do editor'
          Caption = 'Cancelar'
          Enabled = False
          TabOrder = 2
          OnClick = ButtonCancelClick
        end
        object ButtonTableRefresh: TButton
          Tag = 1
          Left = 300
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Recarregar a lista da API'
          Caption = 'Atualizar'
          TabOrder = 3
          OnClick = ButtonRefreshClick
        end
        object EditTableSearch: TEdit
          Tag = 1
          Left = 408
          Top = 16
          Width = 240
          Height = 25
          Hint = 'Digite e pressione Enter para pesquisar'
          TabOrder = 4
          TextHint = 'Pesquisar...'
          OnKeyPress = EditSearchKeyPress
        end
        object CheckTableActiveOnly: TCheckBox
          Tag = 1
          Left = 664
          Top = 19
          Width = 140
          Height = 19
          Hint = 'Ocultar registros inativos'
          Caption = 'Somente ativos'
          TabOrder = 5
          OnClick = ButtonRefreshClick
        end
      end
      object GroupBoxTableEditor: TGroupBox
        AlignWithMargins = True
        Left = 584
        Top = 64
        Width = 400
        Height = 560
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alRight
        Caption = 'Dados da mesa'
        Enabled = False
        TabOrder = 1
        object LabelComboTableRoom: TLabel
          Left = 16
          Top = 28
          Width = 300
          Height = 17
          Caption = 'Ambiente'
          FocusControl = ComboTableRoom
        end
        object ComboTableRoom: TComboBox
          Left = 16
          Top = 48
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          Style = csDropDownList
          TabOrder = 0
        end
        object LabelEditTableIdentification: TLabel
          Left = 16
          Top = 84
          Width = 300
          Height = 17
          Caption = 'Identifica'#231#227'o ('#250'nica no ambiente)'
          FocusControl = EditTableIdentification
        end
        object EditTableIdentification: TEdit
          Left = 16
          Top = 104
          Width = 160
          Height = 25
          Tag = 0
          MaxLength = 20
          TabOrder = 1
          TextHint = 'M01'
        end
        object LabelEditTableCapacity: TLabel
          Left = 16
          Top = 140
          Width = 300
          Height = 17
          Caption = 'Lugares (opcional)'
          FocusControl = EditTableCapacity
        end
        object EditTableCapacity: TEdit
          Left = 16
          Top = 160
          Width = 100
          Height = 25
          Tag = 0
          MaxLength = 3
          NumbersOnly = True
          TabOrder = 2
        end
        object LabelEditTablePosition: TLabel
          Left = 16
          Top = 196
          Width = 300
          Height = 17
          Caption = 'Ordem de exibi'#231#227'o'
          FocusControl = EditTablePosition
        end
        object EditTablePosition: TEdit
          Left = 16
          Top = 216
          Width = 100
          Height = 25
          Tag = 0
          MaxLength = 4
          NumbersOnly = True
          TabOrder = 3
        end
        object CheckTableActive: TCheckBox
          Left = 16
          Top = 252
          Width = 360
          Height = 19
          Caption = 'Ativa'
          TabOrder = 4
        end
      end
      object ListViewTable: TListView
        Tag = 1
        AlignWithMargins = True
        Left = 8
        Top = 64
        Width = 560
        Height = 560
        Margins.Left = 8
        Margins.Top = 8
        Margins.Right = 8
        Margins.Bottom = 8
        Align = alClient
        Columns = <
      item
        Caption = 'Ambiente'
        Width = 180
      end
      item
        Caption = 'Identifica'#231#227'o'
        Width = 120
      end
      item
        Caption = 'Lugares'
        Width = 70
      end
      item
        Caption = 'Ordem'
        Width = 60
      end
      item
        Caption = 'Situa'#231#227'o'
        Width = 80
      end>
        GridLines = True
        HideSelection = False
        ReadOnly = True
        RowSelect = True
        TabOrder = 2
        ViewStyle = vsReport
        OnSelectItem = ListViewSelectItem
      end
    end
    object TabMap: TTabSheet
      Caption = 'Mapa do sal'#227'o'
      object PanelMapToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonMapRefresh: TButton
          Left = 12
          Top = 10
          Width = 120
          Height = 36
          Hint = 'Recarregar ambientes e mesas'
          Caption = 'Atualizar'
          TabOrder = 0
          OnClick = ButtonMapRefreshClick
        end
        object LabelMapInfo: TLabel
          Left = 148
          Top = 20
          Width = 600
          Height = 17
          Caption = 'Organiza'#231#227'o f'#237'sica cadastrada. N'#227'o mostra ocupa'#231#227'o: atendimento ainda n'#227'o existe.'
        end
      end
      object ScrollBoxMap: TScrollBox
        Left = 0
        Top = 56
        Width = 992
        Height = 600
        VertScrollBar.Tracking = True
        Align = alClient
        BorderStyle = bsNone
        TabOrder = 1
      end
    end
  end
end
