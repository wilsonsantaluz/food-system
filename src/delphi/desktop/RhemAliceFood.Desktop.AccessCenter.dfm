object AccessCenterForm: TAccessCenterForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Central de acesso'
  ClientHeight = 760
  ClientWidth = 1080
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
  OnResize = FormResize
  OnShow = FormShow
  TextHeight = 17
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 1080
    Height = 760
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 16
    Variant = cvPage
    object HeaderCard: TRhemCard
      Left = 0
      Top = 0
      Width = 1032
      Height = 72
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Central de acesso'
      Description = 'Endere'#231'os reais deste servidor. Use o QR ou copie o endere'#231'o para abrir cada m'#243'dulo em outro dispositivo.'
      Variant = cvTransparent
      TitleStyle = tsPage
    end
    object FooterCard: TRhemCard
      Left = 0
      Top = 696
      Width = 1032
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
        Width = 600
        Height = 36
        Align = alClient
        AutoSize = False
        Layout = tlCenter
        WordWrap = True
      end
      object ButtonNetwork: TRhemButton
        Left = 700
        Top = 0
        Width = 170
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'tablet'
        Caption = 'Rede e tablets'
        Hint = 'Diagn'#243'stico de rede, certificado e pareamento'
        OnClick = ButtonNetworkClick
      end
      object ButtonRefresh: TRhemButton
        Left = 800
        Top = 0
        Width = 36
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        IconName = 'refresh'
        IconOnly = True
        Caption = 'Atualizar'
        Hint = 'Consultar os endere'#231'os do servidor novamente (F5)'
        OnClick = ButtonRefreshClick
      end
      object ButtonClose: TRhemButton
        Left = 900
        Top = 0
        Width = 110
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkPrimary
        IconName = 'check'
        Caption = 'Fechar'
        ModalResult = 2
      end
    end
    object ScrollCards: TScrollBox
      Left = 0
      Top = 72
      Width = 1032
      Height = 612
      Align = alClient
      BorderStyle = bsNone
      Color = clBtnFace
      ParentColor = False
      TabOrder = 0
    end
  end
end
