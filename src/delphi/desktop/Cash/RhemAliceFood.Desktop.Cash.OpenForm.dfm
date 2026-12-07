object CashOpenForm: TCashOpenForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Abrir caixa'
  ClientHeight = 330
  ClientWidth = 460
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
  OnShow = FormShow
  TextHeight = 17
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 460
    Height = 330
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 16
    Variant = cvPage
    TabOrder = 0
    object HeaderCard: TRhemCard
      Left = 24
      Top = 16
      Width = 412
      Height = 64
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Title = 'Abrir caixa'
      Description = 'Informe o dinheiro que est'#225' na gaveta para come'#231'ar a receber.'
      Variant = cvTransparent
      TabOrder = 0
    end
    object FieldOpening: TRhemFormField
      Left = 24
      Top = 92
      Width = 412
      Height = 58
      Align = alTop
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 12
      Margins.Right = 0
      Margins.Bottom = 0
      Caption = 'Saldo inicial (R$)'
      Required = True
      TabOrder = 1
      object EditOpening: TEdit
        Left = 12
        Top = 31
        Width = 388
        Height = 21
        TabOrder = 0
        Text = '0,00'
      end
    end
    object FieldNote: TRhemFormField
      Left = 24
      Top = 162
      Width = 412
      Height = 58
      Align = alTop
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 12
      Margins.Right = 0
      Margins.Bottom = 0
      Caption = 'Observa'#231#227'o'
      TabOrder = 2
      object EditNote: TEdit
        Left = 12
        Top = 31
        Width = 388
        Height = 21
        MaxLength = 200
        TabOrder = 0
      end
    end
    object FooterCard: TRhemCard
      Left = 24
      Top = 270
      Width = 412
      Height = 44
      Align = alBottom
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      TabOrder = 3
      object LabelMessage: TLabel
        Left = 0
        Top = 0
        Width = 140
        Height = 44
        Align = alClient
        AutoSize = False
        Layout = tlCenter
        WordWrap = True
      end
      object ButtonCancel: TRhemButton
        Left = 172
        Top = 4
        Width = 112
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 4
        Margins.Right = 12
        Margins.Bottom = 4
        Kind = bkSecondary
        IconName = 'x'
        Caption = 'Cancelar'
        ModalResult = 2
        TabOrder = 1
      end
      object ButtonOpen: TRhemButton
        Left = 292
        Top = 4
        Width = 120
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 4
        Margins.Right = 0
        Margins.Bottom = 4
        Kind = bkPrimary
        IconName = 'check'
        Caption = 'Abrir caixa'
        Hint = 'Abrir o caixa (Enter)'
        TabOrder = 0
        OnClick = ButtonOpenClick
      end
    end
  end
end
