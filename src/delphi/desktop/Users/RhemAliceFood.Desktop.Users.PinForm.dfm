object PinDisplayForm: TPinDisplayForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'PIN de atendimento'
  ClientHeight = 400
  ClientWidth = 480
  Color = clBtnFace
  Constraints.MinHeight = 400
  Constraints.MinWidth = 480
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 480
    Height = 400
    Align = alClient
    Padding.Left = 16
    Padding.Top = 16
    Padding.Right = 16
    Padding.Bottom = 16
    Variant = cvPage
    TabOrder = 0
    object PinCard: TRhemCard
      Left = 16
      Top = 16
      Width = 448
      Height = 368
      Align = alClient
      Padding.Left = 20
      Padding.Top = 20
      Padding.Right = 20
      Padding.Bottom = 16
      Title = 'PIN de atendimento'
      TitleIcon = 'key'
      Description = 'Mostrado uma '#250'nica vez. Anote e entregue ao funcion'#225'rio.'
      Variant = cvElevated
      TabOrder = 0
      object LabelUser: TLabel
        Left = 20
        Top = 64
        Width = 408
        Height = 24
        Align = alTop
        AutoSize = False
        Caption = 'Funcion'#225'rio:'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Segoe UI'
        Font.Style = [fsBold]
        ParentFont = False
        Layout = tlCenter
      end
      object CardPinValue: TRhemCard
        Left = 20
        Top = 96
        Width = 408
        Height = 92
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        Padding.Left = 12
        Padding.Top = 0
        Padding.Right = 12
        Padding.Bottom = 0
        Variant = cvSubtle
        TabOrder = 1
        object LabelPin: TLabel
          Left = 0
          Top = 0
          Width = 408
          Height = 92
          Align = alClient
          Alignment = taCenter
          AutoSize = False
          Caption = '000000'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -40
          Font.Name = 'Consolas'
          Font.Style = [fsBold]
          ParentFont = False
          Layout = tlCenter
        end
      end
      object LabelHint: TLabel
        Left = 20
        Top = 196
        Width = 408
        Height = 56
        Align = alTop
        AutoSize = False
        Caption = 'No tablet, o gar'#231'om informa este PIN e o c'#243'digo da mesa para iniciar o atendimento. Este valor n'#227'o pode ser consultado novamente.'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -11
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        WordWrap = True
      end
      object Actions: TRhemCard
        Left = 20
        Top = 228
        Width = 408
        Height = 40
        Align = alBottom
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        Padding.Left = 12
        Padding.Top = 4
        Padding.Right = 12
        Padding.Bottom = 4
        Variant = cvSubtle
        TabOrder = 3
        object ButtonClose: TRhemButton
          Left = 288
          Top = 0
          Width = 120
          Height = 40
          Align = alRight
          Kind = bkPrimary
          IconName = 'check'
          Caption = 'Fechar'
          ModalResult = 1
          TabOrder = 0
        end
      end
    end
  end
end
