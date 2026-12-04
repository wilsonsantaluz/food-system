object PublicPanelForm: TPublicPanelForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsSizeable
  Caption = 'Painel p'#250'blico'
  ClientHeight = 780
  ClientWidth = 1060
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poMainFormCenter
  ShowHint = True
  OnKeyDown = FormKeyDown
  OnShow = FormShow
  TextHeight = 15
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 1060
    Height = 780
    Align = alClient
    Padding.Left = 24
    Padding.Top = 16
    Padding.Right = 24
    Padding.Bottom = 16
    Variant = cvPage
    TabOrder = 0
    object HeaderCard: TRhemCard
      Left = 24
      Top = 16
      Width = 1012
      Height = 56
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Painel p'#250'blico'
      Description = 'TVs e navegadores da filial. O painel '#233' somente leitura e usa a credencial de um terminal de exibi'#231#227'o.'
      Variant = cvTransparent
      TabOrder = 0
    end
    object FooterCard: TRhemCard
      Left = 24
      Top = 716
      Width = 1012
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
        Width = 732
        Height = 48
        Align = alClient
        AutoSize = False
        Layout = tlCenter
        WordWrap = True
      end
      object ButtonSave: TRhemButton
        Left = 872
        Top = 0
        Width = 140
        Height = 48
        Align = alRight
        Kind = bkPrimary
        IconName = 'save'
        Caption = 'Salvar'
        Enabled = False
        Hint = 'Gravar a configura'#231#227'o na API (F9)'
        TabOrder = 0
        OnClick = ButtonSaveClick
      end
      object ButtonClose: TRhemButton
        Left = 732
        Top = 0
        Width = 128
        Height = 48
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 12
        Margins.Bottom = 0
        Kind = bkSecondary
        IconName = 'x'
        Caption = 'Fechar'
        ModalResult = 2
        TabOrder = 1
      end
    end
    object ContentScroll: TScrollBox
      Left = 24
      Top = 72
      Width = 1012
      Height = 632
      VertScrollBar.Tracking = True
      Align = alClient
      BorderStyle = bsNone
      TabOrder = 1
      object SettingsCard: TRhemCard
        Left = 0
        Top = 0
        Width = 1000
        Height = 300
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 12
        Padding.Left = 16
        Padding.Top = 0
        Padding.Right = 16
        Padding.Bottom = 16
        Title = 'Exibi'#231#227'o'
        Description = 'Nome, modo e apar'#234'ncia usados na TV e no link de acompanhamento.'
        Variant = cvCard
        TabOrder = 0
        object FieldDisplayName: TRhemFormField
          Left = 16
          Top = 68
          Width = 962
          Height = 58
          Anchors = [akLeft, akTop, akRight]
          Caption = 'Nome de exibi'#231#227'o'
          Required = True
          TabOrder = 0
          object EditDisplayName: TEdit
            Left = 12
            Top = 31
            Width = 938
            Height = 21
            MaxLength = 80
            TabOrder = 0
            TextHint = 'Ex.: Pedidos prontos'
            OnChange = EditorChanged
          end
        end
        object FieldMode: TRhemFormField
          Left = 16
          Top = 138
          Width = 460
          Height = 58
          Caption = 'Modo de exibi'#231#227'o'
          TabOrder = 1
          object ComboMode: TComboBox
            Left = 12
            Top = 31
            Width = 436
            Height = 23
            Style = csDropDownList
            TabOrder = 0
            OnChange = EditorChanged
          end
        end
        object FieldTheme: TRhemFormField
          Left = 518
          Top = 138
          Width = 460
          Height = 58
          Anchors = [akTop, akRight]
          Caption = 'Tema'
          TabOrder = 2
          object ComboTheme: TComboBox
            Left = 12
            Top = 31
            Width = 436
            Height = 23
            Style = csDropDownList
            TabOrder = 0
            OnChange = EditorChanged
          end
        end
        object FieldMessage: TRhemFormField
          Left = 16
          Top = 208
          Width = 962
          Height = 58
          Anchors = [akLeft, akTop, akRight]
          Caption = 'Mensagem institucional'
          Description = 'At'#233' 160 caracteres; aparece no rodap'#233' do painel.'
          TabOrder = 3
          object EditMessage: TEdit
            Left = 12
            Top = 31
            Width = 938
            Height = 21
            MaxLength = 160
            TabOrder = 0
            TextHint = 'Ex.: Obrigado pela prefer'#234'ncia!'
            OnChange = EditorChanged
          end
        end
      end
      object ChannelsCard: TRhemCard
        Left = 0
        Top = 312
        Width = 1000
        Height = 190
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 12
        Padding.Left = 16
        Padding.Top = 0
        Padding.Right = 16
        Padding.Bottom = 16
        Title = 'Canais e ritmo'
        Description = 'Quais pedidos aparecem e por quanto tempo cada situa'#231#227'o fica destacada.'
        Variant = cvCard
        TabOrder = 1
        object CheckCounter: TCheckBox
          Left = 16
          Top = 68
          Width = 180
          Height = 24
          Caption = 'Balc'#227'o'
          TabOrder = 0
          OnClick = EditorChanged
        end
        object CheckPickup: TCheckBox
          Left = 204
          Top = 68
          Width = 180
          Height = 24
          Caption = 'Retirada'
          TabOrder = 1
          OnClick = EditorChanged
        end
        object CheckDelivery: TCheckBox
          Left = 392
          Top = 68
          Width = 180
          Height = 24
          Caption = 'Entrega'
          TabOrder = 2
          OnClick = EditorChanged
        end
        object CheckAudio: TCheckBox
          Left = 580
          Top = 68
          Width = 260
          Height = 24
          Caption = 'Permitir alerta sonoro quando ficar pronto'
          TabOrder = 3
          OnClick = EditorChanged
        end
        object FieldRefresh: TRhemFormField
          Left = 16
          Top = 108
          Width = 250
          Height = 58
          Caption = 'Atualiza'#231#227'o (segundos)'
          TabOrder = 4
          object EditRefresh: TEdit
            Left = 12
            Top = 31
            Width = 226
            Height = 21
            MaxLength = 2
            TabOrder = 0
            TextHint = '4'
            OnChange = EditorChanged
          end
        end
        object FieldHighlight: TRhemFormField
          Left = 282
          Top = 108
          Width = 250
          Height = 58
          Caption = 'Destaque ao ficar pronto (segundos)'
          TabOrder = 5
          object EditHighlight: TEdit
            Left = 12
            Top = 31
            Width = 226
            Height = 21
            MaxLength = 3
            TabOrder = 0
            TextHint = '15'
            OnChange = EditorChanged
          end
        end
        object FieldRemain: TRhemFormField
          Left = 548
          Top = 108
          Width = 250
          Height = 58
          Caption = 'Perman'#234'ncia ap'#243's a entrega (segundos)'
          TabOrder = 6
          object EditRemain: TEdit
            Left = 12
            Top = 31
            Width = 226
            Height = 21
            MaxLength = 3
            TabOrder = 0
            TextHint = '30'
            OnChange = EditorChanged
          end
        end
      end
      object TrackingCard: TRhemCard
        Left = 0
        Top = 514
        Width = 1000
        Height = 142
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 12
        Padding.Left = 16
        Padding.Top = 0
        Padding.Right = 16
        Padding.Bottom = 16
        Title = 'Acompanhamento e credencial'
        Description = 'Validade da TV pareada e do link individual enviado ao consumidor.'
        Variant = cvCard
        TabOrder = 2
        object FieldCredential: TRhemFormField
          Left = 16
          Top = 68
          Width = 250
          Height = 58
          Caption = 'Credencial da TV (dias)'
          TabOrder = 0
          object EditCredential: TEdit
            Left = 12
            Top = 31
            Width = 226
            Height = 21
            MaxLength = 3
            TabOrder = 0
            TextHint = '90'
            OnChange = EditorChanged
          end
        end
        object FieldAfter: TRhemFormField
          Left = 282
          Top = 68
          Width = 250
          Height = 58
          Caption = 'Link ap'#243's a entrega (horas)'
          TabOrder = 1
          object EditAfter: TEdit
            Left = 12
            Top = 31
            Width = 226
            Height = 21
            MaxLength = 3
            TabOrder = 0
            TextHint = '24'
            OnChange = EditorChanged
          end
        end
        object FieldAbsolute: TRhemFormField
          Left = 548
          Top = 68
          Width = 250
          Height = 58
          Caption = 'Validade absoluta do link (horas)'
          TabOrder = 2
          object EditAbsolute: TEdit
            Left = 12
            Top = 31
            Width = 226
            Height = 21
            MaxLength = 3
            TabOrder = 0
            TextHint = '168'
            OnChange = EditorChanged
          end
        end
      end
      object DisplayCard: TRhemCard
        Left = 0
        Top = 668
        Width = 1000
        Height = 364
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 12
        Padding.Left = 16
        Padding.Top = 0
        Padding.Right = 16
        Padding.Bottom = 16
        Title = 'TV e endere'#231'o do painel'
        Description = 'Pareie, renove ou revogue a credencial do terminal de exibi'#231#227'o.'
        Variant = cvCard
        TabOrder = 3
        object FieldDisplay: TRhemFormField
          Left = 16
          Top = 68
          Width = 600
          Height = 58
          Caption = 'Terminal de exibi'#231#227'o'
          TabOrder = 0
          object ComboDisplay: TComboBox
            Left = 12
            Top = 31
            Width = 576
            Height = 23
            Style = csDropDownList
            TabOrder = 0
            OnChange = ComboDisplayChange
          end
        end
        object LabelDisplayStatus: TLabel
          Left = 16
          Top = 132
          Width = 600
          Height = 28
          AutoSize = False
          Layout = tlCenter
          WordWrap = True
        end
        object ButtonDisplayNew: TRhemButton
          Left = 16
          Top = 168
          Width = 140
          Height = 38
          Kind = bkGhost
          IconName = 'plus'
          Caption = 'Novo painel'
          TabOrder = 1
          OnClick = ButtonDisplayNewClick
        end
        object ButtonDisplayActivate: TRhemButton
          Left = 164
          Top = 168
          Width = 120
          Height = 38
          Kind = bkGhost
          IconName = 'check'
          Caption = 'Ativar'
          TabOrder = 2
          OnClick = ButtonDisplayActivateClick
        end
        object ButtonDisplayPair: TRhemButton
          Left = 292
          Top = 168
          Width = 150
          Height = 38
          Kind = bkSecondary
          IconName = 'key'
          Caption = 'Parear / renovar'
          TabOrder = 3
          OnClick = ButtonDisplayPairClick
        end
        object ButtonDisplayRevoke: TRhemButton
          Left = 450
          Top = 168
          Width = 120
          Height = 38
          Kind = bkDangerGhost
          IconName = 'ban'
          Caption = 'Revogar'
          TabOrder = 4
          OnClick = ButtonDisplayRevokeClick
        end
        object ButtonDisplayRefresh: TRhemButton
          Left = 578
          Top = 168
          Width = 38
          Height = 38
          IconOnly = True
          IconName = 'refresh'
          Caption = 'Atualizar'
          Hint = 'Recarregar terminais e configura'#231#227'o (F5)'
          TabOrder = 5
          OnClick = ButtonDisplayRefreshClick
        end
        object ImageLogo: TImage
          Left = 800
          Top = 68
          Width = 180
          Height = 90
          Center = True
          Proportional = True
          Stretch = True
        end
        object LabelLogo: TLabel
          Left = 700
          Top = 164
          Width = 280
          Height = 48
          AutoSize = False
          Layout = tlCenter
          WordWrap = True
        end
        object LabelPanelUrl: TLabel
          Left = 16
          Top = 220
          Width = 600
          Height = 30
          AutoSize = False
          Layout = tlCenter
          WordWrap = True
        end
        object ButtonPanelCopy: TRhemButton
          Left = 16
          Top = 258
          Width = 160
          Height = 38
          Kind = bkSecondary
          IconName = 'copy'
          Caption = 'Copiar endere'#231'o'
          TabOrder = 6
          OnClick = ButtonPanelCopyClick
        end
        object ButtonPanelPreview: TRhemButton
          Left = 184
          Top = 258
          Width = 180
          Height = 38
          Kind = bkGhost
          IconName = 'tablet'
          Caption = 'Abrir no navegador'
          TabOrder = 7
          OnClick = ButtonPanelPreviewClick
        end
      end
    end
  end
end
