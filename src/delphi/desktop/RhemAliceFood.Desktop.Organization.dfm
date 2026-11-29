object OrganizationFrame: TOrganizationFrame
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
      Caption = 'Organiza'#231#227'o'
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
      Caption = 'Grupos econ'#244'micos, empresas e estabelecimentos (filiais). Requer perfil de instala'#231#227'o.'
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
    ActivePage = TabGroup
    Align = alClient
    TabOrder = 1
    OnChange = PageControlMainChange
    object TabGroup: TTabSheet
      Caption = 'Grupos econ'#244'micos'
      object PanelGroupToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonGroupNew: TButton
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
        object ButtonGroupSave: TButton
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
        object ButtonGroupCancel: TButton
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
        object ButtonGroupRefresh: TButton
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
        object EditGroupSearch: TEdit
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
        object CheckGroupActiveOnly: TCheckBox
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
      object GroupBoxGroupEditor: TGroupBox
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
        Caption = 'Dados do grupo'
        Enabled = False
        TabOrder = 1
        object LabelEditGroupName: TLabel
          Left = 16
          Top = 28
          Width = 300
          Height = 17
          Caption = 'Nome do grupo'
          FocusControl = EditGroupName
        end
        object EditGroupName: TEdit
          Left = 16
          Top = 48
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          MaxLength = 160
          TabOrder = 0
        end
        object CheckGroupActive: TCheckBox
          Left = 16
          Top = 84
          Width = 360
          Height = 19
          Caption = 'Ativo'
          TabOrder = 1
          Hint = 'Desmarque para inativar (somente em altera'#231#227'o)'
        end
      end
      object ListViewGroup: TListView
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
        Width = 420
      end
      item
        Caption = 'Situa'#231#227'o'
        Width = 100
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
    object TabCompany: TTabSheet
      Caption = 'Empresas'
      object PanelCompanyToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonCompanyNew: TButton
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
        object ButtonCompanySave: TButton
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
        object ButtonCompanyCancel: TButton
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
        object ButtonCompanyRefresh: TButton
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
        object EditCompanySearch: TEdit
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
        object CheckCompanyActiveOnly: TCheckBox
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
      object GroupBoxCompanyEditor: TGroupBox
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
        Caption = 'Dados da empresa'
        Enabled = False
        TabOrder = 1
        object LabelEditCompanyName: TLabel
          Left = 16
          Top = 28
          Width = 300
          Height = 17
          Caption = 'Nome da empresa'
          FocusControl = EditCompanyName
        end
        object EditCompanyName: TEdit
          Left = 16
          Top = 48
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          MaxLength = 160
          TabOrder = 0
        end
        object LabelComboCompanyGroup: TLabel
          Left = 16
          Top = 84
          Width = 300
          Height = 17
          Caption = 'Grupo econ'#244'mico'
          FocusControl = ComboCompanyGroup
        end
        object ComboCompanyGroup: TComboBox
          Left = 16
          Top = 104
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          Style = csDropDownList
          TabOrder = 1
          Hint = 'Definido na cria'#231#227'o; n'#227'o pode ser transferido'
        end
        object CheckCompanyActive: TCheckBox
          Left = 16
          Top = 140
          Width = 360
          Height = 19
          Caption = 'Ativa'
          TabOrder = 2
        end
      end
      object ListViewCompany: TListView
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
        Caption = 'Nome'
        Width = 240
      end
      item
        Caption = 'Grupo econ'#244'mico'
        Width = 200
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
    object TabEstablishment: TTabSheet
      Caption = 'Estabelecimentos'
      object PanelEstablishmentToolbar: TPanel
        Left = 0
        Top = 0
        Width = 992
        Height = 56
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object ButtonEstablishmentNew: TButton
          Tag = 2
          Left = 12
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Criar um novo registro (Ctrl+N)'
          Caption = 'Novo'
          TabOrder = 0
          OnClick = ButtonNewClick
        end
        object ButtonEstablishmentSave: TButton
          Tag = 2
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
        object ButtonEstablishmentCancel: TButton
          Tag = 2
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
        object ButtonEstablishmentRefresh: TButton
          Tag = 2
          Left = 300
          Top = 10
          Width = 90
          Height = 36
          Hint = 'Recarregar a lista da API'
          Caption = 'Atualizar'
          TabOrder = 3
          OnClick = ButtonRefreshClick
        end
        object EditEstablishmentSearch: TEdit
          Tag = 2
          Left = 408
          Top = 16
          Width = 240
          Height = 25
          Hint = 'Digite e pressione Enter para pesquisar'
          TabOrder = 4
          TextHint = 'Pesquisar...'
          OnKeyPress = EditSearchKeyPress
        end
        object CheckEstablishmentActiveOnly: TCheckBox
          Tag = 2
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
      object GroupBoxEstablishmentEditor: TGroupBox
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
        Caption = 'Dados do estabelecimento'
        Enabled = False
        TabOrder = 1
        object LabelEditEstablishmentName: TLabel
          Left = 16
          Top = 28
          Width = 300
          Height = 17
          Caption = 'Nome do estabelecimento'
          FocusControl = EditEstablishmentName
        end
        object EditEstablishmentName: TEdit
          Left = 16
          Top = 48
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          MaxLength = 160
          TabOrder = 0
        end
        object LabelComboEstablishmentCompany: TLabel
          Left = 16
          Top = 84
          Width = 300
          Height = 17
          Caption = 'Empresa'
          FocusControl = ComboEstablishmentCompany
        end
        object ComboEstablishmentCompany: TComboBox
          Left = 16
          Top = 104
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          Style = csDropDownList
          TabOrder = 1
          Hint = 'Definida na cria'#231#227'o; n'#227'o pode ser transferida'
        end
        object LabelEditEstablishmentCnpj: TLabel
          Left = 16
          Top = 140
          Width = 300
          Height = 17
          Caption = 'CNPJ (opcional, num'#233'rico ou alfanum'#233'rico)'
          FocusControl = EditEstablishmentCnpj
        end
        object EditEstablishmentCnpj: TEdit
          Left = 16
          Top = 160
          Width = 360
          Height = 25
          Anchors = [akLeft, akTop, akRight]
          MaxLength = 18
          TabOrder = 2
          TextHint = '00.000.000/0000-00'
        end
        object CheckEstablishmentActive: TCheckBox
          Left = 16
          Top = 196
          Width = 360
          Height = 19
          Caption = 'Ativo'
          TabOrder = 3
        end
      end
      object ListViewEstablishment: TListView
        Tag = 2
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
        Width = 180
      end
      item
        Caption = 'Empresa'
        Width = 150
      end
      item
        Caption = 'CNPJ'
        Width = 120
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
  end
end
