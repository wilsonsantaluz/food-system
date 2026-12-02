object SetupForm: TSetupForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMinimize]
  BorderStyle = bsSingle
  Caption = 'RhemAlice-Food - Instala'#231#227'o e atualiza'#231#227'o'
  ClientHeight = 640
  ClientWidth = 920
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  ShowHint = True
  OnCloseQuery = FormCloseQuery
  OnShow = FormShow
  TextHeight = 17
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 920
    Height = 640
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
      Title = 'Instala'#231#227'o e atualiza'#231#227'o do RhemAlice-Food'
      Description = 'Servidor, HTTPS, firewall e aplicativo dos tablets neste computador. Vers'#245'es assinadas, com backup antes de atualizar.'
      Variant = cvTransparent
    end
    object FooterCard: TRhemCard
      Left = 0
      Top = 5000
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
        Height = 36
        Align = alClient
        AutoSize = False
        Layout = tlCenter
        WordWrap = True
      end
      object ButtonRefresh: TRhemButton
        Left = 1000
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
        Caption = 'Verificar de novo'
        Hint = 'Verificar este computador e a vers'#227'o publicada de novo'
        OnClick = ButtonRefreshClick
      end
      object ButtonRemove: TRhemButton
        Left = 2000
        Top = 0
        Width = 110
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkDangerGhost
        IconName = 'trash'
        Caption = 'Remover'
        Hint = 'Remover o RhemAlice-Food deste computador (o banco fica)'
        OnClick = ButtonRemoveClick
      end
      object ButtonOptions: TRhemButton
        Left = 3000
        Top = 0
        Width = 110
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'settings'
        Caption = 'Op'#231#245'es'
        Hint = 'Pastas, portas, nomes na rede e certificado'
        OnClick = ButtonOptionsClick
      end
      object ButtonClose: TRhemButton
        Left = 4000
        Top = 0
        Width = 110
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'x'
        Caption = 'Fechar'
        Hint = 'Fechar o assistente'
        OnClick = ButtonCloseClick
      end
      object ButtonMain: TRhemButton
        Left = 5000
        Top = 0
        Width = 200
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkPrimary
        IconName = 'check'
        Caption = 'Instalar'
        Hint = 'Executar a a'#231#227'o indicada na verifica'#231#227'o'
        OnClick = ButtonMainClick
      end
    end
    object Pages: TCardPanel
      Left = 0
      Top = 2000
      Width = 872
      Height = 440
      Align = alClient
      ActiveCard = CardCheck
      BevelOuter = bvNone
      Caption = 'Pages'
      TabOrder = 0
      object CardCheck: TCard
        Left = 0
        Top = 0
        Width = 872
        Height = 440
        Caption = 'Verifica'#231#227'o'
        CardIndex = 0
        TabOrder = 0
        object LabelSummary: TLabel
          Left = 0
          Top = 1000
          Width = 872
          Height = 56
          Align = alBottom
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 8
          Margins.Right = 0
          Margins.Bottom = 0
          AutoSize = False
          WordWrap = True
        end
        object GridChecks: TRhemDataGrid
          Left = 0
          Top = 0
          Width = 872
          Height = 370
          Align = alClient
          Header.AutoSizeIndex = 2
          Header.Height = 36
          Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
          KeyField = 'id'
          EmptyTitle = 'Verificando...'
          EmptyDescription = 'Conferindo este computador e a vers'#227'o publicada.'
          OnGetCellTone = GridChecksGetCellTone
          Header.Columns = <
            item
              Position = 0
              Text = 'Item'
              Width = 190
              FieldName = 'item'
            end
            item
              Position = 1
              Text = 'Situa'#231#227'o'
              Width = 160
              FieldName = 'status_label'
              Kind = ckStatus
            end
            item
              Position = 2
              Text = 'Detalhe'
              Width = 400
              FieldName = 'detail'
            end>
        end
      end
      object CardOptions: TCard
        Left = 0
        Top = 0
        Width = 872
        Height = 440
        Caption = 'Op'#231#245'es'
        CardIndex = 1
        TabOrder = 1
        object FieldEstablishmentName: TRhemFormField
          Left = 0
          Top = 500
          Width = 400
          Height = 58
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 6
          Caption = 'Nome do estabelecimento (certificado e p'#225'gina de configura'#231#227'o)'
          object EditEstablishmentName: TEdit
            Left = 0
            Top = 27
            Width = 400
            Height = 25
            TextHint = 'ex.: Restaurante Sabor da Casa'
          end
        end
        object FieldServerIp: TRhemFormField
          Left = 0
          Top = 750
          Width = 400
          Height = 58
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 6
          Caption = 'IP local do servidor (detectado; usado no certificado e no endere'#231'o HTTPS)'
          object EditServerIp: TEdit
            Left = 0
            Top = 27
            Width = 400
            Height = 25
            TextHint = 'ex.: 192.168.1.100'
          end
        end
        object FieldInstallDir: TRhemFormField
          Left = 0
          Top = 1000
          Width = 400
          Height = 58
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 6
          Caption = 'Pasta dos programas'
          object EditInstallDir: TEdit
            Left = 0
            Top = 27
            Width = 400
            Height = 25
            TextHint = ''
          end
        end
        object FieldDataDir: TRhemFormField
          Left = 0
          Top = 2000
          Width = 400
          Height = 58
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 6
          Caption = 'Pasta dos dados (banco, imagens, logs, configura'#231#227'o) - nunca '#233' apagada'
          object EditDataDir: TEdit
            Left = 0
            Top = 27
            Width = 400
            Height = 25
            TextHint = ''
          end
        end
        object FieldPorts: TRhemFormField
          Left = 0
          Top = 3000
          Width = 400
          Height = 58
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 6
          Caption = 'Portas HTTP e HTTPS'
          object EditPort: TEdit
            Left = 0
            Top = 27
            Width = 120
            Height = 25
            NumbersOnly = True
            TextHint = '8090'
          end
          object EditHttpsPort: TEdit
            Left = 132
            Top = 27
            Width = 120
            Height = 25
            NumbersOnly = True
            TextHint = '8443'
          end
        end
        object FieldHostNames: TRhemFormField
          Left = 0
          Top = 4000
          Width = 400
          Height = 58
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 6
          Caption = 'Nomes extras na rede (v'#237'rgulas; o nome do computador e os IPs entram sozinhos)'
          object EditHostNames: TEdit
            Left = 0
            Top = 27
            Width = 400
            Height = 25
            TextHint = 'ex.: pdv.restaurante.local'
          end
        end
        object FieldPublicHost: TRhemFormField
          Left = 0
          Top = 5000
          Width = 400
          Height = 58
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 6
          Caption = 'Endere'#231'o divulgado aos tablets (opcional)'
          object EditPublicHost: TEdit
            Left = 0
            Top = 27
            Width = 400
            Height = 25
            TextHint = 'ex.: pdv.restaurante.local ou 192.168.0.10'
          end
        end
        object FieldCertificate: TRhemFormField
          Left = 0
          Top = 6000
          Width = 400
          Height = 58
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 6
          Caption = 'Certificado de dom'#237'nio pr'#243'prio (impress'#227'o digital em LocalMachine\My; vazio = CA interna)'
          object EditCertificate: TEdit
            Left = 0
            Top = 27
            Width = 400
            Height = 25
            TextHint = ''
          end
        end
        object FieldSource: TRhemFormField
          Left = 0
          Top = 7000
          Width = 400
          Height = 58
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 6
          Caption = 'Origem das vers'#245'es (endere'#231'o ou pasta com latest.json)'
          object EditSource: TEdit
            Left = 0
            Top = 27
            Width = 400
            Height = 25
            TextHint = ''
          end
        end
        object CheckMigrateLocalCa: TCheckBox
          Left = 0
          Top = 7600
          Width = 400
          Height = 24
          Align = alTop
          Caption = 'Migrar para HTTPS local offline (gerar CA desta instala'#231#227'o)'
          TabOrder = 6
        end
        object CheckRemoveCertificates: TCheckBox
          Left = 0
          Top = 8000
          Width = 400
          Height = 24
          Align = alTop
          Caption = 'Ao remover, apagar tamb'#233'm a CA interna e o certificado do servidor'
          TabOrder = 7
        end
      end
      object CardProgress: TCard
        Left = 0
        Top = 0
        Width = 872
        Height = 440
        Caption = 'Execu'#231#227'o'
        CardIndex = 2
        TabOrder = 2
        object LabelStep: TLabel
          Left = 0
          Top = 0
          Width = 872
          Height = 24
          Align = alTop
          AutoSize = False
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -15
          Font.Name = 'Segoe UI'
          Font.Style = [fsBold]
          ParentFont = False
        end
        object ProgressBar: TProgressBar
          Left = 0
          Top = 1000
          Width = 872
          Height = 16
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 8
          Margins.Right = 0
          Margins.Bottom = 8
          TabOrder = 0
        end
        object MemoLog: TMemo
          Left = 0
          Top = 2000
          Width = 872
          Height = 380
          Align = alClient
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Consolas'
          Font.Style = []
          ParentFont = False
          ReadOnly = True
          ScrollBars = ssVertical
          TabOrder = 1
        end
      end
      object CardFinish: TCard
        Left = 0
        Top = 0
        Width = 872
        Height = 440
        Caption = 'Conclu'#237'do'
        CardIndex = 3
        TabOrder = 3
        object FinishMain: TPanel
          Left = 0
          Top = 0
          Width = 872
          Height = 396
          Align = alClient
          BevelOuter = bvNone
          TabOrder = 0
          object LabelFinishBrand: TLabel
            AutoSize = False
            Left = 0
            Top = 0
            Width = 872
            Height = 28
            Align = alTop
            Alignment = taCenter
            Caption = 'RhemAlice-Food'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clTeal
            Font.Height = -21
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            Layout = tlCenter
          end
          object LabelFinishTitle: TLabel
            AutoSize = False
            Left = 0
            Top = 28
            Width = 872
            Height = 30
            Align = alTop
            Alignment = taCenter
            Caption = 'Instala'#231#227'o conclu'#237'da'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -19
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            Layout = tlCenter
          end
          object LabelFinishOk: TLabel
            AutoSize = False
            Left = 0
            Top = 58
            Width = 872
            Height = 22
            Align = alTop
            Alignment = taCenter
            Caption = 'Seu sistema est'#225' pronto.'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clTeal
            Font.Height = -14
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            Layout = tlCenter
          end
          object ImageQr: TImage
            Left = 337
            Top = 84
            Width = 198
            Height = 198
            Center = True
            Proportional = True
            Stretch = True
          end
          object LabelFinishScan: TLabel
            AutoSize = False
            Left = 0
            Top = 286
            Width = 872
            Height = 20
            Alignment = taCenter
            Caption = 'Abra a c'#226'mera do celular e escaneie o QR Code'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
          end
          object LabelFinishWifi: TLabel
            AutoSize = False
            Left = 0
            Top = 306
            Width = 872
            Height = 20
            Alignment = taCenter
            Caption = 'Conecte o aparelho ao mesmo Wi-Fi do restaurante e siga as instru'#231#245'es.'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clGrayText
            Font.Height = -12
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
          end
          object LabelFinishPlatforms: TLabel
            AutoSize = False
            Left = 0
            Top = 334
            Width = 872
            Height = 44
            Alignment = taCenter
            Caption =
              'Android: escaneie, instale o certificado e instale o aplicativo.' +
              '   iPhone/iPad: escaneie, instale e confie no perfil e adicione '#224' tela de in'#237'cio.'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -12
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            WordWrap = True
          end
        end
        object MemoTechnical: TMemo
          Left = 0
          Top = 0
          Width = 872
          Height = 396
          Align = alClient
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Consolas'
          Font.Style = []
          ParentFont = False
          ReadOnly = True
          ScrollBars = ssVertical
          TabOrder = 1
          Visible = False
        end
        object ButtonTechnical: TRhemButton
          Left = 0
          Top = 396
          Width = 872
          Height = 36
          Align = alBottom
          Kind = bkGhost
          IconName = 'info'
          Caption = 'Informa'#231#245'es t'#233'cnicas'
          OnClick = ButtonTechnicalClick
        end
      end
    end
  end
end
