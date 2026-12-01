object PaymentEntryForm: TPaymentEntryForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Pagamento'
  ClientHeight = 600
  ClientWidth = 820
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poMainFormCenter
  ShowHint = True
  OnKeyDown = FormKeyDown
  OnKeyPress = FormKeyPress
  OnShow = FormShow
  TextHeight = 17
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 300
    Height = 40
    Align = alClient
    Padding.Left = 20
    Padding.Top = 16
    Padding.Right = 20
    Padding.Bottom = 12
    Variant = cvPage
    object FooterCard: TRhemCard
      Left = 0
      Top = 1000
      Width = 300
      Height = 48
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
      object LabelMessage: TLabel
        Left = 0
        Top = 0
        Width = 200
        Height = 24
        Align = alClient
        AutoSize = False
        Layout = tlCenter
        WordWrap = True
      end
      object ButtonBack: TRhemButton
        Left = 2000
        Top = 0
        Width = 120
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'arrow-left'
        Caption = 'Voltar'
        Hint = 'Voltar sem lan'#231'ar (Esc)'
        ModalResult = 2
      end
      object ButtonSave: TRhemButton
        Left = 3000
        Top = 0
        Width = 130
        Height = 36
        Align = alRight
        Kind = bkPrimary
        IconName = 'check'
        Caption = 'Salvar'
        Hint = 'Lan'#231'ar o pagamento (Enter)'
        OnClick = ButtonSaveClick
      end
    end
    object ValueCard: TRhemCard
      Left = 2000
      Top = 0
      Width = 380
      Height = 40
      Align = alLeft
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      object FieldAmount: TRhemFormField
        Left = 0
        Top = 1000
        Width = 200
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'Valor recebido (R$)'
        Required = True
        object EditAmount: TEdit
          Left = 12
          Top = 31
          Width = 176
          Height = 21
          Alignment = taCenter
          TabOrder = 0
        end
      end
      object ButtonBalance: TRhemButton
        Left = 0
        Top = 2000
        Width = 120
        Height = 36
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = '[A] Faltando'
        Hint = 'Preencher com o que falta pagar (tecla A)'
        OnClick = ButtonBalanceClick
      end
      object BillsRow1: TRhemCard
        Left = 0
        Top = 3000
        Width = 300
        Height = 40
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        object ButtonBill2: TRhemButton
          Tag = 2
          Left = 1000
          Top = 0
          Width = 168
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          Caption = '2,00'
          OnClick = ButtonBillClick
        end
        object ButtonBill5: TRhemButton
          Tag = 5
          Left = 0
          Top = 0
          Width = 150
          Height = 36
          Align = alClient
          Caption = '5,00'
          OnClick = ButtonBillClick
        end
      end
      object BillsRow2: TRhemCard
        Left = 0
        Top = 4000
        Width = 300
        Height = 40
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        object ButtonBill10: TRhemButton
          Tag = 10
          Left = 1000
          Top = 0
          Width = 168
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          Caption = '10,00'
          OnClick = ButtonBillClick
        end
        object ButtonBill20: TRhemButton
          Tag = 20
          Left = 0
          Top = 0
          Width = 150
          Height = 36
          Align = alClient
          Caption = '20,00'
          OnClick = ButtonBillClick
        end
      end
      object BillsRow3: TRhemCard
        Left = 0
        Top = 5000
        Width = 300
        Height = 40
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        object ButtonBill50: TRhemButton
          Tag = 50
          Left = 1000
          Top = 0
          Width = 168
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          Caption = '50,00'
          OnClick = ButtonBillClick
        end
        object ButtonBill100: TRhemButton
          Tag = 100
          Left = 0
          Top = 0
          Width = 150
          Height = 36
          Align = alClient
          Caption = '100,00'
          OnClick = ButtonBillClick
        end
      end
      object LabelBillsHint: TLabel
        Left = 0
        Top = 6000
        Width = 200
        Height = 22
        Align = alTop
        AutoSize = False
        Caption = 'Clique preenche; Shift+clique soma.'
        Layout = tlCenter
        WordWrap = True
      end
      object ButtonClear: TRhemButton
        Left = 0
        Top = 7000
        Width = 120
        Height = 36
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 4
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'trash'
        Caption = 'Limpar'
        Hint = 'Zera o valor'
        OnClick = ButtonClearClick
      end
      object FieldNote: TRhemFormField
        Left = 0
        Top = 8000
        Width = 200
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        Caption = 'Observa'#231#227'o'
        object EditNote: TEdit
          Left = 12
          Top = 31
          Width = 176
          Height = 21
          MaxLength = 200
        end
      end
    end
    object DetailCard: TRhemCard
      Left = 0
      Top = 0
      Width = 300
      Height = 40
      Align = alClient
      AlignWithMargins = True
      Margins.Left = 16
      Margins.Top = 0
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 16
      Padding.Top = 12
      Padding.Right = 16
      Padding.Bottom = 12
      Title = 'Selecione a bandeira'
      object BrandCard: TRhemCard
        Left = 0
        Top = 1000
        Width = 300
        Height = 40
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        object ButtonVisa: TRhemButton
          Left = 0
          Top = 1000
          Width = 120
          Height = 36
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 6
          Caption = '[V] Visa'
          Hint = 'Visa'
          OnClick = ButtonBrandClick
        end
        object ButtonMaster: TRhemButton
          Left = 0
          Top = 2000
          Width = 120
          Height = 36
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 6
          Caption = '[M] Master'
          Hint = 'Master'
          OnClick = ButtonBrandClick
        end
        object ButtonAmex: TRhemButton
          Left = 0
          Top = 3000
          Width = 120
          Height = 36
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 6
          Caption = '[X] Amex'
          Hint = 'Amex'
          OnClick = ButtonBrandClick
        end
        object ButtonOtherBrand: TRhemButton
          Left = 0
          Top = 4000
          Width = 120
          Height = 36
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 6
          Caption = '[S] Outra'
          Hint = 'Outra'
          OnClick = ButtonBrandClick
        end
      end
      object FieldAuthorization: TRhemFormField
        Left = 0
        Top = 2000
        Width = 200
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'N'#186' de autoriza'#231#227'o'
        object EditAuthorization: TEdit
          Left = 12
          Top = 31
          Width = 176
          Height = 21
          MaxLength = 30
        end
      end
      object FieldNsu: TRhemFormField
        Left = 0
        Top = 3000
        Width = 200
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'NSU'
        object EditNsu: TEdit
          Left = 12
          Top = 31
          Width = 176
          Height = 21
          MaxLength = 30
        end
      end
      object FieldReference: TRhemFormField
        Left = 0
        Top = 4000
        Width = 200
        Height = 58
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        Caption = 'Refer'#234'ncia'
        object EditReference: TEdit
          Left = 12
          Top = 31
          Width = 176
          Height = 21
          MaxLength = 60
        end
      end
      object GridOthers: TRhemDataGrid
        Left = 0
        Top = 0
        Width = 300
        Height = 200
        Align = alClient
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        Header.AutoSizeIndex = 0
        Header.Height = 36
        Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
        KeyField = 'id'
        Dense = True
        EmptyTitle = 'Sem outras formas'
        EmptyDescription = 'Ative as formas no cadastro.'
        Header.Columns = <
          item
            Position = 0
            Text = 'Forma'
            Width = 200
            FieldName = 'description'
          end
          item
            Position = 1
            Text = 'C'#243'digo'
            Width = 80
            FieldName = 'code'
          end>
      end
    end
  end
end
