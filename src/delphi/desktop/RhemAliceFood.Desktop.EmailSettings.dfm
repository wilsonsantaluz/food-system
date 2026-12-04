object EmailSettingsForm: TEmailSettingsForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'E-mail e notifica'#231#245'es'
  ClientHeight = 650
  ClientWidth = 760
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
    Width = 760
    Height = 650
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 16
    Variant = cvPage
    object HeaderCard: TRhemCard
      Left = 0
      Top = 0
      Width = 712
      Height = 76
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'E-mail e notifica'#231#245'es'
      Description = 'Servidor SMTP para convites, recupera'#231#227'o de senha e avisos de backup. A senha fica cifrada no servidor.'
      Variant = cvTransparent
      TitleStyle = tsPage
    end
    object SettingsCard: TRhemCard
      Left = 0
      Top = 76
      Width = 712
      Height = 452
      Align = alTop
      Padding.Left = 16
      Padding.Top = 12
      Padding.Right = 16
      Padding.Bottom = 12
      Title = 'Servidor de sa'#237'da'
      TabOrder = 1
      object CheckEnabled: TCheckBox
        Left = 0
        Top = 0
        Width = 300
        Height = 24
        Caption = 'Habilitar envio de e-mail'
        TabOrder = 0
      end
      object FieldHost: TRhemFormField
        Left = 0
        Top = 30
        Width = 380
        Height = 58
        Caption = 'Servidor SMTP'
        TabOrder = 1
        object EditHost: TEdit
          Left = 0
          Top = 27
          Width = 360
          Height = 25
          TabOrder = 0
        end
      end
      object FieldPort: TRhemFormField
        Left = 400
        Top = 30
        Width = 110
        Height = 58
        Caption = 'Porta'
        TabOrder = 2
        object EditPort: TEdit
          Left = 0
          Top = 27
          Width = 90
          Height = 25
          TabOrder = 0
          Text = '587'
        end
      end
      object FieldSecurity: TRhemFormField
        Left = 520
        Top = 30
        Width = 180
        Height = 58
        Caption = 'Seguran'#231'a'
        TabOrder = 3
        object ComboSecurity: TComboBox
          Left = 0
          Top = 27
          Width = 170
          Height = 25
          Style = csDropDownList
          ItemIndex = 0
          TabOrder = 0
          Items.Strings = (
            'STARTTLS (587)'
            'TLS direto (465)'
            'Sem TLS (25)')
        end
      end
      object FieldUsername: TRhemFormField
        Left = 0
        Top = 98
        Width = 340
        Height = 58
        Caption = 'Usu'#225'rio'
        TabOrder = 4
        object EditUsername: TEdit
          Left = 0
          Top = 27
          Width = 320
          Height = 25
          TabOrder = 0
        end
      end
      object FieldPassword: TRhemFormField
        Left = 360
        Top = 98
        Width = 340
        Height = 58
        Caption = 'Senha ou senha de aplicativo'
        TabOrder = 5
        object EditPassword: TEdit
          Left = 0
          Top = 27
          Width = 320
          Height = 25
          PasswordChar = '*'
          TabOrder = 0
        end
      end
      object FieldFromName: TRhemFormField
        Left = 0
        Top = 166
        Width = 340
        Height = 58
        Caption = 'Nome do remetente'
        TabOrder = 6
        object EditFromName: TEdit
          Left = 0
          Top = 27
          Width = 320
          Height = 25
          TabOrder = 0
          Text = 'RhemAlice-Food'
        end
      end
      object FieldFromEmail: TRhemFormField
        Left = 360
        Top = 166
        Width = 340
        Height = 58
        Caption = 'E-mail do remetente'
        TabOrder = 7
        object EditFromEmail: TEdit
          Left = 0
          Top = 27
          Width = 320
          Height = 25
          TabOrder = 0
        end
      end
      object FieldNotify: TRhemFormField
        Left = 0
        Top = 234
        Width = 340
        Height = 58
        Caption = 'Receber avisos de falha em'
        TabOrder = 8
        object EditNotify: TEdit
          Left = 0
          Top = 27
          Width = 320
          Height = 25
          TabOrder = 0
        end
      end
      object LabelHint: TLabel
        Left = 0
        Top = 306
        Width = 680
        Height = 56
        AutoSize = False
        Caption = 'Gmail: smtp.gmail.com, porta 587 com STARTTLS, usu'#225'rio completo e senha de aplicativo. Para TLS direto use a porta 465. O teste usa a configura'#231#227'o j'#225' salva.'
        WordWrap = True
      end
    end
    object FooterCard: TRhemCard
      Left = 0
      Top = 538
      Width = 712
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
        Width = 400
        Height = 36
        Align = alClient
        AutoSize = False
        Layout = tlCenter
        WordWrap = True
      end
      object ButtonTest: TRhemButton
        Left = 500
        Top = 0
        Width = 130
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'bell'
        Caption = 'Enviar teste'
        Hint = 'Enviar uma mensagem de teste com a configura'#231#227'o salva'
        OnClick = ButtonTestClick
      end
      object ButtonSave: TRhemButton
        Left = 600
        Top = 0
        Width = 130
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkPrimary
        IconName = 'save'
        Caption = 'Salvar'
        OnClick = ButtonSaveClick
      end
      object ButtonClose: TRhemButton
        Left = 700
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
