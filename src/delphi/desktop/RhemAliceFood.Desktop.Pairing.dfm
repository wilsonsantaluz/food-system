object PairingForm: TPairingForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Parear terminal'
  ClientHeight = 520
  ClientWidth = 560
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
    Width = 560
    Height = 520
    Align = alClient
    Padding.Left = 20
    Padding.Top = 14
    Padding.Right = 20
    Padding.Bottom = 14
    Variant = cvPage
    object HeaderCard: TRhemCard
      Left = 20
      Top = 14
      Width = 520
      Height = 56
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 6
      Title = 'C'#243'digo de pareamento'
      Description = 'Vale 10 minutos e s'#243' pode ser usado uma vez.'
      Variant = cvTransparent
    end
    object LabelTerminal: TLabel
      Left = 20
      Top = 120
      Width = 520
      Height = 22
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
    end
    object LabelCode: TLabel
      Left = 20
      Top = 142
      Width = 520
      Height = 82
      Alignment = taCenter
      AutoSize = False
      Caption = #8212
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clTeal
      Font.Height = -40
      Font.Name = 'Consolas'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
    end
    object LabelExpiry: TLabel
      Left = 20
      Top = 224
      Width = 520
      Height = 24
      Alignment = taCenter
      AutoSize = False
      Layout = tlCenter
    end
    object LabelInstructions: TLabel
      Left = 20
      Top = 248
      Width = 520
      Height = 120
      AutoSize = False
      Caption =
        'No tablet, abra o aplicativo, toque em Vincular tablet e digite o c'#243'digo. Se o aparelho j' +
        #225' estiver pareado, este c'#243'digo o repareia e a credencial anterior deixa de valer.'
      WordWrap = True
    end
    object FooterCard: TRhemCard
      Left = 20
      Top = 466
      Width = 520
      Height = 40
      Align = alBottom
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      object ButtonClose: TRhemButton
        Left = 410
        Top = 0
        Width = 110
        Height = 40
        Align = alRight
        Kind = bkPrimary
        IconName = 'check'
        Caption = 'Fechar'
        ModalResult = 2
        TabOrder = 0
      end
      object ButtonCopy: TRhemButton
        Left = 258
        Top = 0
        Width = 144
        Height = 40
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'copy'
        Caption = 'Copiar c'#243'digo'
        TabOrder = 1
        OnClick = ButtonCopyClick
      end
      object ButtonRegenerate: TRhemButton
        Left = 108
        Top = 0
        Width = 142
        Height = 40
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'key'
        Caption = 'Gerar outro'
        TabOrder = 2
        OnClick = ButtonRegenerateClick
      end
    end
    object LabelError: TLabel
      Left = 20
      Top = 426
      Width = 520
      Height = 24
      Align = alBottom
      AutoSize = False
      Layout = tlCenter
    end
  end
end
