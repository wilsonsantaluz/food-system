object StationForm: TStationForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Configurar esta'#231#227'o'
  ClientHeight = 400
  ClientWidth = 560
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
    Width = 300
    Height = 40
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 16
    Variant = cvPage
    object HeaderCard: TRhemCard
      Left = 0
      Top = 1000
      Width = 300
      Height = 64
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Configurar esta'#231#227'o'
      Description = 'Configura'#231#227'o deste computador. O caixa continua sendo do operador.'
      Variant = cvTransparent
    end
    object FieldServer: TRhemFormField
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
      Caption = 'Servidor (vazio = este computador)'
      object EditServer: TEdit
        Left = 12
        Top = 31
        Width = 176
        Height = 21
        MaxLength = 200
        TextHint = 'ex.: 192.168.0.10 ou servidor-pdv:8090'
        OnChange = EditorChanged
      end
    end
    object ButtonTest: TRhemButton
      Left = 0
      Top = 3000
      Width = 120
      Height = 36
      Align = alTop
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 0
      Margins.Right = 0
      Margins.Bottom = 12
      IconName = 'refresh'
      Caption = 'Testar conex'#227'o'
      Hint = 'Verifica se o servidor responde nesse endere'#231'o'
      OnClick = ButtonTestClick
    end
    object FieldPrinter: TRhemFormField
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
      Caption = 'Impressora do caixa (cupom, pr'#233'-conta, resumo do caixa)'
      object ComboPrinter: TComboBox
        Left = 0
        Top = 27
        Width = 300
        Height = 25
        Style = csDropDownList
        OnChange = EditorChanged
      end
    end
    object FooterCard: TRhemCard
      Left = 0
      Top = 5000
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
      object ButtonCancel: TRhemButton
        Left = 2000
        Top = 0
        Width = 120
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 12
        Margins.Bottom = 0
        Kind = bkSecondary
        IconName = 'x'
        Caption = 'Cancelar'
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
        OnClick = ButtonSaveClick
      end
    end
  end
end
