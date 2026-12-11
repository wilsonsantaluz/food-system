object AccessCenterFrame: TAccessCenterFrame
  Left = 0
  Top = 0
  Width = 1120
  Height = 760
  TabOrder = 0
  OnResize = FrameResize
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 1120
    Height = 760
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 16
    Variant = cvPage
    TabOrder = 0
    object HeaderCard: TRhemCard
      Left = 0
      Top = 0
      Width = 1072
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
      TabOrder = 0
    end
    object FooterCard: TRhemCard
      Left = 0
      Top = 696
      Width = 1072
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
      TabOrder = 2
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
        Hint = 'Consultar os endere'#231'os do servidor novamente'
        OnClick = ButtonRefreshClick
      end
    end
    object ScrollCards: TScrollBox
      Left = 0
      Top = 72
      Width = 1072
      Height = 612
      Align = alClient
      BorderStyle = bsNone
      HorzScrollBar.Visible = False
      VertScrollBar.Tracking = True
      Color = clBtnFace
      ParentColor = False
      TabOrder = 1
    end
  end
end
