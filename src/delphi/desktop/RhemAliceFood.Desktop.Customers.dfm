object CustomersForm: TCustomersForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  BorderStyle = bsSizeable
  Caption = 'Clientes'
  ClientHeight = 760
  ClientWidth = 1200
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnShow = FormShow
  TextHeight = 17
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 1200
    Height = 760
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 16
    Variant = cvPage
    object HeaderCard: TRhemCard
      Left = 24
      Top = 16
      Width = 1152
      Height = 64
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Clientes'
      Description = 'Nome, CPF/CNPJ, telefones e endere'#231'os. CPF '#233' opcional e '#250'nico na empresa.'
      Variant = cvTransparent
      TitleStyle = tsPage
    end
    object LabelMessage: TLabel
      Left = 24
      Top = 710
      Width = 1152
      Height = 34
      Align = alBottom
      AutoSize = False
      Layout = tlCenter
    end
    object Editor: TRhemCard
      Left = 792
      Top = 80
      Width = 384
      Height = 630
      Align = alRight
      AlignWithMargins = True
      Margins.Left = 16
      Margins.Top = 0
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 16
      Padding.Top = 16
      Padding.Right = 16
      Padding.Bottom = 16
      Title = 'Novo cliente'
      Description = 'CPF/CNPJ '#233' opcional.'
      object FieldName: TRhemFormField
        Left = 16
        Top = 64
        Width = 352
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'Nome'
        Required = True
        object EditName: TEdit
          Left = 12
          Top = 31
          Width = 328
          Height = 25
          MaxLength = 160
          TabOrder = 0
        end
      end
      object FieldDocument: TRhemFormField
        Left = 16
        Top = 130
        Width = 352
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'CPF/CNPJ (somente d'#237'gitos)'
        object EditDocument: TEdit
          Left = 12
          Top = 31
          Width = 328
          Height = 25
          MaxLength = 18
          TabOrder = 0
        end
      end
      object FieldPhone: TRhemFormField
        Left = 16
        Top = 196
        Width = 172
        Height = 58
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 8
        Caption = 'Telefone'
        object EditPhone: TEdit
          Left = 12
          Top = 31
          Width = 148
          Height = 25
          MaxLength = 13
          TabOrder = 0
        end
      end
      object FieldPhone2: TRhemFormField
        Left = 196
        Top = 196
        Width = 172
        Height = 58
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'Telefone 2'
        object EditPhone2: TEdit
          Left = 12
          Top = 31
          Width = 148
          Height = 25
          MaxLength = 13
          TabOrder = 0
        end
      end
      object FieldEmail: TRhemFormField
        Left = 16
        Top = 262
        Width = 352
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'E-mail'
        object EditEmail: TEdit
          Left = 12
          Top = 31
          Width = 328
          Height = 25
          MaxLength = 120
          TabOrder = 0
        end
      end
      object FieldCredit: TRhemFormField
        Left = 16
        Top = 328
        Width = 352
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'Limite de fiado (centavos; 0 bloqueia)'
        object EditCredit: TEdit
          Left = 12
          Top = 31
          Width = 328
          Height = 25
          TabOrder = 0
        end
      end
      object FieldNote: TRhemFormField
        Left = 16
        Top = 394
        Width = 352
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'Observa'#231#227'o'
        object EditNote: TEdit
          Left = 12
          Top = 31
          Width = 328
          Height = 25
          MaxLength = 250
          TabOrder = 0
        end
      end
      object CheckActive: TCheckBox
        Left = 16
        Top = 460
        Width = 352
        Height = 24
        Caption = 'Cliente ativo'
        TabOrder = 0
      end
      object AddressCard: TRhemCard
        Left = 16
        Top = 490
        Width = 352
        Height = 104
        Align = alBottom
        Padding.Left = 0
        Padding.Top = 8
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        TabOrder = 1
        object GridAddress: TRhemDataGrid
          Left = 0
          Top = 44
          Width = 352
          Height = 60
          Align = alClient
          Header.Height = 30
          Header.Options = [hoAutoResize, hoColumnResize, hoHotTrack, hoOwnerDraw, hoVisible]
          KeyField = 'id'
          EmptyTitle = 'Sem endere'#231'os'
          Header.Columns = <
            item
              Position = 0
              Text = 'Rua'
              Width = 150
              FieldName = 'street'
            end
            item
              Position = 1
              Text = 'N'#186
              Width = 45
              FieldName = 'number'
            end
            item
              Position = 2
              Text = 'Cidade'
              Width = 110
              FieldName = 'city'
            end>
        end
        object ButtonAddressAdd: TRhemButton
          Left = 0
          Top = 8
          Width = 120
          Height = 32
          Align = alLeft
          Kind = bkGhost
          IconName = 'plus'
          Caption = 'Endere'#231'o'
          TabOrder = 0
          OnClick = ButtonAddressAddClick
        end
        object ButtonAddressRemove: TRhemButton
          Left = 234
          Top = 8
          Width = 118
          Height = 32
          Align = alRight
          Kind = bkGhost
          IconName = 'x'
          Caption = 'Remover'
          TabOrder = 1
          OnClick = ButtonAddressRemoveClick
        end
      end
      object EditorActions: TRhemCard
        Left = 16
        Top = 594
        Width = 352
        Height = 36
        Align = alBottom
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        object ButtonSave: TRhemButton
          Left = 212
          Top = 0
          Width = 140
          Height = 36
          Align = alRight
          Kind = bkPrimary
          IconName = 'save'
          Caption = 'Salvar'
          TabOrder = 0
          OnClick = ButtonSaveClick
        end
        object ButtonCancel: TRhemButton
          Left = 72
          Top = 0
          Width = 132
          Height = 36
          Align = alRight
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          Kind = bkGhost
          IconName = 'x'
          Caption = 'Cancelar'
          TabOrder = 1
          OnClick = ButtonCancelClick
        end
      end
    end
    object GridCustomer: TRhemDataGrid
      Left = 24
      Top = 128
      Width = 752
      Height = 582
      Align = alClient
      Header.Height = 42
      Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
      SearchBox = SearchCustomer
      StatusTabs = StatusCustomer
      EmptyTitle = 'Nenhum cliente cadastrado'
      EmptyDescription = 'Crie o primeiro cliente ou ajuste a pesquisa.'
      OnRowActivate = GridRowActivate
      Header.Columns = <
        item
          Position = 0
          Text = 'Nome'
          Width = 220
          FieldName = 'name'
        end
        item
          Position = 1
          Text = 'CPF/CNPJ'
          Width = 140
          FieldName = 'document'
        end
        item
          Position = 2
          Text = 'Telefone'
          Width = 120
          FieldName = 'phone'
        end
        item
          Position = 3
          Text = 'E-mail'
          Width = 180
          FieldName = 'email'
        end
        item
          Position = 4
          Text = 'Situa'#231#227'o'
          Width = 90
          FieldName = 'active'
          Kind = ckStatus
        end>
    end
    object Toolbar: TRhemCard
      Left = 24
      Top = 80
      Width = 752
      Height = 48
      Align = alTop
      Padding.Left = 0
      Padding.Top = 6
      Padding.Right = 0
      Padding.Bottom = 6
      Variant = cvTransparent
      object SearchCustomer: TRhemSearchBox
        Left = 0
        Top = 6
        Width = 320
        Height = 36
        Align = alLeft
        AlignWithMargins = True
        Margins.Top = 0
        Margins.Bottom = 0
        TextHint = 'Pesquisar por nome, CPF/CNPJ ou telefone...'
        OnSearch = SearchChange
      end
      object StatusCustomer: TRhemTabBar
        Left = 332
        Top = 6
        Width = 220
        Height = 36
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 12
        Margins.Top = 0
        Margins.Bottom = 0
        Tabs.Strings = (
            'Todos'
            'Ativos'
            'Inativos')
        Style = tsSegmented
        OnChange = StatusChange
      end
      object ButtonNew: TRhemButton
        Left = 632
        Top = 6
        Width = 120
        Height = 36
        Align = alRight
        Kind = bkPrimary
        IconName = 'plus'
        Caption = 'Novo'
        TabOrder = 0
        OnClick = ButtonNewClick
      end
      object ButtonDelete: TRhemButton
        Left = 510
        Top = 6
        Width = 110
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        Kind = bkDangerGhost
        IconName = 'trash'
        Caption = 'Excluir'
        TabOrder = 2
        OnClick = ButtonDeleteClick
      end
      object ButtonRefresh: TRhemButton
        Left = 588
        Top = 6
        Width = 36
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        IconName = 'refresh'
        IconOnly = True
        Caption = 'Atualizar'
        TabOrder = 1
        OnClick = ButtonRefreshClick
      end
    end
  end
end
