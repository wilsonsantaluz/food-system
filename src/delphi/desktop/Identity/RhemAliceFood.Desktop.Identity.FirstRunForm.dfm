object FirstAdminForm: TFirstAdminForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'RhemAlice-Food - primeira execu'#231#227'o'
  ClientHeight = 470
  ClientWidth = 520
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poScreenCenter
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
      Title = 'Bem-vindo ao RhemAlice-Food'
      Description = 'Primeira execu'#231#227'o: crie o administrador. Ele cadastra empresas, filiais e os demais usu'#225'rios.'
      Variant = cvTransparent
    end
    object FieldLogin: TRhemFormField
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
      Caption = 'Login'
      Required = True
      object EditLogin: TEdit
        Left = 12
        Top = 31
        Width = 176
        Height = 21
        MaxLength = 60
      end
    end
    object FieldName: TRhemFormField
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
      Caption = 'Nome'
      Required = True
      object EditName: TEdit
        Left = 12
        Top = 31
        Width = 176
        Height = 21
        MaxLength = 160
      end
    end
    object FieldPassword: TRhemFormField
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
      Caption = 'Senha (m'#237'nimo 6 caracteres)'
      Required = True
      object EditPassword: TEdit
        Left = 12
        Top = 31
        Width = 176
        Height = 21
        MaxLength = 200
        PasswordChar = '*'
      end
    end
    object FieldRepeat: TRhemFormField
      Left = 0
      Top = 5000
      Width = 200
      Height = 58
      Align = alTop
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 0
      Margins.Right = 0
      Margins.Bottom = 8
      Caption = 'Repita a senha'
      Required = True
      object EditRepeat: TEdit
        Left = 12
        Top = 31
        Width = 176
        Height = 21
        MaxLength = 200
        PasswordChar = '*'
      end
    end
    object FooterCard: TRhemCard
      Left = 0
      Top = 6000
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
        Margins.Right = 8
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'x'
        Caption = 'Agora n'#227'o'
        ModalResult = 2
      end
      object ButtonCreate: TRhemButton
        Left = 3000
        Top = 0
        Width = 200
        Height = 36
        Align = alRight
        Kind = bkPrimary
        IconName = 'check'
        Caption = 'Criar administrador'
        OnClick = ButtonCreateClick
      end
    end
  end
end
