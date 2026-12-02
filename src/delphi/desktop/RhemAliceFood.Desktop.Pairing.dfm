object PairingForm: TPairingForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Parear terminal'
  ClientHeight = 420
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
    Height = 420
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 16
    Variant = cvPage
    object HeaderCard: TRhemCard
      Left = 0
      Top = 0
      Width = 512
      Height = 64
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'C'#243'digo de pareamento'
      Description = 'Informe o c'#243'digo no tablet. Vale 10 minutos e s'#243' pode ser usado uma vez.'
      Variant = cvTransparent
    end
    object LabelTerminal: TLabel
      Left = 0
      Top = 64
      Width = 512
      Height = 24
      Align = alTop
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object LabelCode: TLabel
      Left = 0
      Top = 88
      Width = 512
      Height = 90
      Align = alTop
      Alignment = taCenter
      AutoSize = False
      Caption = #8212
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clTeal
      Font.Height = -45
      Font.Name = 'Consolas'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
    end
    object LabelExpiry: TLabel
      Left = 0
      Top = 178
      Width = 512
      Height = 24
      Align = alTop
      Alignment = taCenter
      AutoSize = False
    end
    object LabelInstructions: TLabel
      Left = 0
      Top = 202
      Width = 512
      Height = 120
      Align = alTop
      AutoSize = False
      Caption =
        'No tablet: abra o aplicativo, toque em Vincular tablet e digite o c'#243'digo. Se o aparelho j' +
        #225' estiver pareado, este c'#243'digo o repareia (o anterior deixa de valer).'
      WordWrap = True
    end
    object FooterCard: TRhemCard
      Left = 0
      Top = 368
      Width = 512
      Height = 36
      Align = alBottom
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      object LabelError: TLabel
        Left = 0
        Top = 0
        Width = 512
        Height = 22
        Align = alTop
        AutoSize = False
      end
      object ButtonClose: TRhemButton
        Left = 402
        Top = 0
        Width = 110
        Height = 36
        Align = alRight
        Kind = bkPrimary
        IconName = 'check'
        Caption = 'Fechar'
        ModalResult = 2
        TabOrder = 0
      end
      object ButtonCopy: TRhemButton
        Left = 250
        Top = 0
        Width = 144
        Height = 36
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
        Left = 100
        Top = 0
        Width = 142
        Height = 36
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
  end
end
