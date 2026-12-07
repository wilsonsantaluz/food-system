object InviteUserForm: TInviteUserForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Convidar usu'#225'rio'
  ClientHeight = 390
  ClientWidth = 620
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poMainFormCenter
  OnKeyDown = FormKeyDown
  TextHeight = 17
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 620
    Height = 390
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 16
    Variant = cvPage
    object HeaderCard: TRhemCard
      Left = 0
      Top = 0
      Width = 572
      Height = 76
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Convidar usu'#225'rio'
      Description = 'O usu'#225'rio recebe um c'#243'digo por e-mail e define a pr'#243'pria senha no primeiro acesso.'
      Variant = cvTransparent
      TitleStyle = tsPage
    end
    object FormCard: TRhemCard
      Left = 0
      Top = 76
      Width = 572
      Height = 186
      Align = alTop
      Padding.Left = 16
      Padding.Top = 12
      Padding.Right = 16
      Padding.Bottom = 12
      Title = 'Dados do convite'
      TabOrder = 1
      object FieldLogin: TRhemFormField
        Left = 16
        Top = 46
        Width = 260
        Height = 58
        Caption = 'Login'
        TabOrder = 0
        object EditLogin: TEdit
          Left = 0
          Top = 27
          Width = 240
          Height = 25
          TabOrder = 0
        end
      end
      object FieldName: TRhemFormField
        Left = 296
        Top = 46
        Width = 260
        Height = 58
        Caption = 'Nome exibido'
        TabOrder = 1
        object EditName: TEdit
          Left = 0
          Top = 27
          Width = 240
          Height = 25
          TabOrder = 0
        end
      end
      object FieldEmail: TRhemFormField
        Left = 16
        Top = 116
        Width = 540
        Height = 58
        Caption = 'E-mail para o convite'
        TabOrder = 2
        object EditEmail: TEdit
          Left = 0
          Top = 27
          Width = 520
          Height = 25
          TabOrder = 0
        end
      end
    end
    object FooterCard: TRhemCard
      Left = 0
      Top = 314
      Width = 572
      Height = 44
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
        Width = 380
        Height = 36
        Align = alClient
        AutoSize = False
        Layout = tlCenter
        WordWrap = True
      end
      object ButtonInvite: TRhemButton
        Left = 400
        Top = 0
        Width = 140
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkPrimary
        IconName = 'users'
        Caption = 'Enviar convite'
        OnClick = ButtonInviteClick
      end
      object ButtonClose: TRhemButton
        Left = 480
        Top = 0
        Width = 90
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'check'
        Caption = 'Fechar'
        ModalResult = 2
      end
    end
  end
end
