object CustomersForm: TCustomersForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  BorderStyle = bsSizeable
  Caption = 'Clientes'
  ClientHeight = 620
  ClientWidth = 1100
  Color = clBtnFace
  Constraints.MinHeight = 620
  Constraints.MinWidth = 980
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
    Width = 1100
    Height = 620
    Align = alClient
    Padding.Left = 20
    Padding.Top = 14
    Padding.Right = 20
    Padding.Bottom = 12
    Variant = cvPage
    object HeaderCard: TRhemCard
      Left = 20
      Top = 14
      Width = 1060
      Height = 60
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Clientes'
      Description = 'Nome, CPF/CNPJ, telefones e endere'#231'os. O CPF '#233' opcional e '#250'nico na empresa.'
      Variant = cvTransparent
      TitleStyle = tsPage
    end
    object Toolbar: TRhemCard
      Left = 20
      Top = 74
      Width = 1060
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
        Width = 210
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
        Left = 1020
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
        Left = 902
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
        TabOrder = 1
        OnClick = ButtonDeleteClick
      end
      object ButtonRefresh: TRhemButton
        Left = 858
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
        TabOrder = 2
        OnClick = ButtonRefreshClick
      end
    end
    object LabelMessage: TLabel
      Left = 20
      Top = 574
      Width = 1060
      Height = 34
      Align = alBottom
      AutoSize = False
      Layout = tlCenter
      WordWrap = False
    end
    object Editor: TRhemCard
      Left = 680
      Top = 122
      Width = 380
      Height = 520
      Align = alRight
      AlignWithMargins = True
      Margins.Left = 16
      Margins.Top = 0
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 16
      Padding.Top = 14
      Padding.Right = 16
      Padding.Bottom = 12
      Title = 'Novo cliente'
      Description = 'CPF/CNPJ '#233' opcional.'
      object FieldName: TRhemFormField
        Left = 16
        Top = 110
        Width = 348
        Height = 58
        Caption = 'Nome'
        Required = True
        object EditName: TEdit
          Left = 12
          Top = 31
          Width = 324
          Height = 25
          MaxLength = 160
          TabOrder = 0
        end
      end
      object FieldDocument: TRhemFormField
        Left = 16
        Top = 176
        Width = 348
        Height = 58
        Caption = 'CPF/CNPJ (somente d'#237'gitos)'
        object EditDocument: TEdit
          Left = 12
          Top = 31
          Width = 324
          Height = 25
          MaxLength = 18
          TabOrder = 0
        end
      end
      object PhoneRow: TRhemCard
        Left = 16
        Top = 242
        Width = 348
        Height = 58
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        object FieldPhone: TRhemFormField
          Left = 0
          Top = 0
          Width = 180
          Height = 58
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          Caption = 'Telefone'
          object EditPhone: TEdit
            Left = 12
            Top = 31
            Width = 156
            Height = 25
            MaxLength = 13
            TabOrder = 0
          end
        end
        object FieldPhone2: TRhemFormField
          Left = 188
          Top = 0
          Width = 180
          Height = 58
          Align = alRight
          AlignWithMargins = True
          Margins.Left = 8
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 0
          Caption = 'Telefone 2'
          object EditPhone2: TEdit
            Left = 12
            Top = 31
            Width = 156
            Height = 25
            MaxLength = 13
            TabOrder = 0
          end
        end
      end
      object FieldCredit: TRhemFormField
        Left = 16
        Top = 322
        Width = 348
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
          Width = 324
          Height = 25
          TabOrder = 0
        end
      end
      object CheckActive: TCheckBox
        Left = 16
        Top = 374
        Width = 348
        Height = 24
        Caption = 'Cliente ativo'
        TabOrder = 0
      end
      object EditorActions: TRhemCard
        Left = 16
        Top = 468
        Width = 348
        Height = 40
        Align = alBottom
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        object ButtonSave: TRhemButton
          Left = 228
          Top = 0
          Width = 140
          Height = 40
          Align = alRight
          Kind = bkPrimary
          IconName = 'save'
          Caption = 'Salvar'
          TabOrder = 0
          OnClick = ButtonSaveClick
        end
        object ButtonCancel: TRhemButton
          Left = 88
          Top = 0
          Width = 132
          Height = 40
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
      object AddressCard: TRhemCard
        Left = 16
        Top = 364
        Width = 348
        Height = 104
        Align = alBottom
        Padding.Left = 0
        Padding.Top = 6
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        object LabelAddress: TLabel
          Left = 0
          Top = 6
          Width = 348
          Height = 22
          Align = alTop
          AutoSize = False
          Caption = 'Endere'#231'os'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -13
          Font.Name = 'Segoe UI'
          Font.Style = [fsBold]
          ParentFont = False
          Layout = tlCenter
        end
        object ButtonAddressAdd: TRhemButton
          Left = 246
          Top = 34
          Width = 122
          Height = 32
          Kind = bkGhost
          IconName = 'plus'
          Caption = 'Endere'#231'o'
          TabOrder = 0
          OnClick = ButtonAddressAddClick
        end
        object ButtonAddressRemove: TRhemButton
          Left = 0
          Top = 34
          Width = 120
          Height = 32
          Kind = bkGhost
          IconName = 'x'
          Caption = 'Remover'
          TabOrder = 1
          OnClick = ButtonAddressRemoveClick
        end
        object GridAddress: TRhemDataGrid
          Left = 0
          Top = 72
          Width = 348
          Height = 74
          Align = alClient
          Header.Height = 30
          Header.Options = [hoAutoResize, hoColumnResize, hoHotTrack, hoOwnerDraw, hoVisible]
          KeyField = 'id'
          EmptyTitle = 'Sem endere'#231'os'
          Header.Columns = <
            item
              Position = 0
              Text = 'Rua'
              Width = 170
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
              Width = 120
              FieldName = 'city'
            end>
        end
      end
    end
    object GridCustomer: TRhemDataGrid
      Left = 20
      Top = 122
      Width = 724
      Height = 552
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
          Width = 160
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
  end
end
