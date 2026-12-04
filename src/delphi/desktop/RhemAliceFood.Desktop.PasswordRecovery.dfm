object PasswordRecoveryForm: TPasswordRecoveryForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Recuperar senha'
  ClientHeight = 560
  ClientWidth = 720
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
  TextHeight = 17
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 720
    Height = 560
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 16
    Variant = cvPage
    object HeaderCard: TRhemCard
      Left = 0
      Top = 0
      Width = 672
      Height = 82
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Recuperar senha'
      Description = 'Receba um c'#243'digo por e-mail e defina uma nova senha. O c'#243'digo vale 30 minutos e s'#243' pode ser usado uma vez.'
      Variant = cvTransparent
      TitleStyle = tsPage
    end
    object RequestCard: TRhemCard
      Left = 0
      Top = 82
      Width = 672
      Height = 116
      Align = alTop
      Padding.Left = 16
      Padding.Top = 12
      Padding.Right = 16
      Padding.Bottom = 12
      Title = '1. Receber o c'#243'digo'
      TabOrder = 1
      object FieldLogin: TRhemFormField
        Left = 16
        Top = 46
        Width = 420
        Height = 58
        Caption = 'Login'
        TabOrder = 0
        object EditLogin: TEdit
          Left = 0
          Top = 27
          Width = 400
          Height = 25
          TabOrder = 0
        end
      end
      object ButtonRequest: TRhemButton
        Left = 476
        Top = 68
        Width = 180
        Height = 36
        Kind = bkPrimary
        IconName = 'bell'
        Caption = 'Enviar c'#243'digo'
        Hint = 'Enviar o c'#243'digo para o e-mail cadastrado'
        OnClick = ButtonRequestClick
      end
    end
    object ResetCard: TRhemCard
      Left = 0
      Top = 198
      Width = 672
      Height = 230
      Align = alTop
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 16
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 16
      Padding.Top = 12
      Padding.Right = 16
      Padding.Bottom = 12
      Title = '2. Definir a nova senha'
      TabOrder = 2
      object FieldToken: TRhemFormField
        Left = 16
        Top = 46
        Width = 640
        Height = 58
        Caption = 'C'#243'digo recebido por e-mail'
        TabOrder = 0
        object EditToken: TEdit
          Left = 0
          Top = 27
          Width = 620
          Height = 25
          TabOrder = 0
        end
      end
      object FieldPassword: TRhemFormField
        Left = 16
        Top = 112
        Width = 306
        Height = 58
        Caption = 'Nova senha'
        TabOrder = 1
        object EditPassword: TEdit
          Left = 0
          Top = 27
          Width = 286
          Height = 25
          PasswordChar = '*'
          TabOrder = 0
        end
      end
      object FieldConfirm: TRhemFormField
        Left = 342
        Top = 112
        Width = 306
        Height = 58
        Caption = 'Confirmar a nova senha'
        TabOrder = 2
        object EditConfirm: TEdit
          Left = 0
          Top = 27
          Width = 286
          Height = 25
          PasswordChar = '*'
          TabOrder = 0
        end
      end
      object ButtonReset: TRhemButton
        Left = 16
        Top = 182
        Width = 190
        Height = 36
        Kind = bkPrimary
        IconName = 'key'
        Caption = 'Alterar senha'
        OnClick = ButtonResetClick
      end
    end
    object FooterCard: TRhemCard
      Left = 0
      Top = 484
      Width = 672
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
        Width = 564
        Height = 36
        Align = alClient
        AutoSize = False
        Layout = tlCenter
        WordWrap = True
      end
      object ButtonClose: TRhemButton
        Left = 572
        Top = 0
        Width = 100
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
