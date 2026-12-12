object NewOrderForm: TNewOrderForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Novo pedido'
  ClientHeight = 600
  ClientWidth = 900
  Color = clBtnFace
  Constraints.MinHeight = 520
  Constraints.MinWidth = 760
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poMainFormCenter
  ShowHint = True
  OnKeyDown = FormKeyDown
  OnShow = FormShow
  TextHeight = 17
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 900
    Height = 600
    Align = alClient
    Padding.Left = 20
    Padding.Top = 12
    Padding.Right = 20
    Padding.Bottom = 12
    Variant = cvPage
    TabOrder = 0
    object HeaderCard: TRhemCard
      Left = 20
      Top = 12
      Width = 860
      Height = 56
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Title = 'Novo pedido'
      Description = 'Escolha o tipo e, se quiser, o cliente. F11 abre o pedido; Esc cancela.'
      Variant = cvTransparent
      TabOrder = 0
    end
    object OrderRow: TRhemCard
      Left = 20
      Top = 68
      Width = 860
      Height = 58
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      TabOrder = 1
      object FieldChannel: TRhemFormField
        Left = 0
        Top = 0
        Width = 200
        Height = 58
        Align = alLeft
        Caption = 'Tipo'
        Required = True
        TabOrder = 0
        object ComboChannel: TComboBox
          Left = 0
          Top = 27
          Width = 200
          Height = 25
          Style = csDropDownList
          TabOrder = 0
          OnChange = ComboChannelChange
          Items.Strings = (
            'Sal'#227'o (mesa)'
            'Balc'#227'o'
            'Retirada'
            'Entrega')
        end
      end
      object FieldTable: TRhemFormField
        Left = 212
        Top = 0
        Width = 200
        Height = 58
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 12
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Caption = 'Mesa'
        Required = True
        TabOrder = 1
        object ComboTable: TComboBox
          Left = 0
          Top = 27
          Width = 200
          Height = 25
          Style = csDropDownList
          TabOrder = 0
        end
      end
      object FieldZone: TRhemFormField
        Left = 424
        Top = 0
        Width = 280
        Height = 58
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 12
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Caption = 'Regi'#227'o de entrega'
        TabOrder = 2
        object ComboZone: TComboBox
          Left = 0
          Top = 27
          Width = 280
          Height = 25
          Style = csDropDownList
          TabOrder = 0
        end
      end
    end
    object CustomerCard: TRhemCard
      Left = 20
      Top = 138
      Width = 860
      Height = 270
      Align = alClient
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 12
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 1
      Padding.Top = 0
      Padding.Right = 1
      Padding.Bottom = 1
      Title = 'Cliente'
      TitleIcon = 'user'
      Description = 'Opcional (obrigat'#243'rio para fiado). Pesquise por nome ou telefone.'
      TabOrder = 2
      object SearchCustomers: TRhemSearchBox
        Left = 13
        Top = 70
        Width = 834
        Height = 36
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 12
        Margins.Top = 4
        Margins.Right = 12
        Margins.Bottom = 8
        TextHint = 'Nome ou telefone do cliente...'
        TabOrder = 0
        OnSearch = SearchCustomersSearch
      end
      object GridCustomers: TRhemDataGrid
        Left = 1
        Top = 114
        Width = 858
        Height = 155
        Align = alClient
        Header.AutoSizeIndex = 0
        Header.Height = 36
        Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
        KeyField = 'id'
        Dense = True
        EmptyTitle = 'Nenhum cliente'
        EmptyDescription = 'Digite o nome ou telefone e tecle Enter.'
        TabOrder = 1
        OnSelectionChanged = GridCustomersSelectionChanged
        Header.Columns = <
          item
            Position = 0
            Text = 'Nome'
            Width = 300
            FieldName = 'name'
          end
          item
            Position = 1
            Text = 'Telefone'
            Width = 150
            FieldName = 'phone'
          end
          item
            Position = 2
            Text = 'CPF/CNPJ'
            Width = 160
            FieldName = 'document'
          end>
      end
    end
    object DetailsRow: TRhemCard
      Left = 20
      Top = 420
      Width = 860
      Height = 112
      Align = alBottom
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 12
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      TabOrder = 3
      object FieldAddress: TRhemFormField
        Left = 0
        Top = 0
        Width = 860
        Height = 58
        Align = alTop
        Caption = 'Endere'#231'o de entrega'
        TabOrder = 0
        object ComboAddress: TComboBox
          Left = 0
          Top = 27
          Width = 860
          Height = 25
          Style = csDropDownList
          TabOrder = 0
        end
      end
      object FieldNote: TRhemFormField
        Left = 0
        Top = 58
        Width = 600
        Height = 58
        Align = alClient
        Caption = 'Observa'#231#227'o do pedido'
        TabOrder = 1
        object EditNote: TEdit
          Left = 12
          Top = 31
          Width = 576
          Height = 21
          MaxLength = 200
          TabOrder = 0
        end
      end
      object CheckFinishOnPayment: TCheckBox
        Left = 612
        Top = 58
        Width = 248
        Height = 54
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 12
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Caption = 'Finalizar ao pagar'
        TabOrder = 2
      end
    end
    object FooterCard: TRhemCard
      Left = 20
      Top = 540
      Width = 860
      Height = 48
      Align = alBottom
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      TabOrder = 4
      object LabelMessage: TLabel
        Left = 0
        Top = 0
        Width = 580
        Height = 48
        Align = alClient
        AutoSize = False
        Layout = tlCenter
        WordWrap = True
      end
      object ButtonCancel: TRhemButton
        Left = 600
        Top = 6
        Width = 112
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 6
        Margins.Right = 12
        Margins.Bottom = 6
        Kind = bkSecondary
        IconName = 'x'
        Caption = 'Cancelar'
        ModalResult = 2
        TabOrder = 1
      end
      object ButtonCreate: TRhemButton
        Left = 720
        Top = 6
        Width = 140
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 6
        Margins.Right = 0
        Margins.Bottom = 6
        Kind = bkPrimary
        IconName = 'check'
        Caption = 'Abrir pedido'
        Hint = 'Abrir o pedido (F11)'
        TabOrder = 0
        OnClick = ButtonCreateClick
      end
    end
  end
end
