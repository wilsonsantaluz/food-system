object SetupForm: TSetupForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMinimize]
  BorderStyle = bsSingle
  Caption = 'RhemAlice-Food - Instala'#231#227'o e atualiza'#231#227'o'
  ClientHeight = 780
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
      Description = 'Servidor (servi'#231'o, HTTPS, firewall e tablets) ou Terminal (s'#243' o Desktop, usando o servidor da rede). Vers'#245'es assinadas, com backup.'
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
        object TabsMode: TRhemTabBar
          Left = 0
          Top = 0
          Width = 872
          Height = 40
          Align = alTop
          Style = tsSegmented
          TabOrder = 0
          Tabs.Strings = (
            'Servidor'
            'Terminal')
          Hint =
            'Servidor: o computador que guarda o banco e atende a rede. Termi' +
            'nal: s'#243' o Desktop, usando o servidor de outro computador.'
          OnChange = TabsModeChange
        end
        object LabelModeHint: TLabel
          Left = 0
          Top = 100
          Width = 872
          Height = 40
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 8
          Margins.Right = 0
          Margins.Bottom = 0
          AutoSize = False
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clGrayText
          Font.Height = -12
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
        object FieldTerminalServer: TRhemFormField
          Left = 0
          Top = 200
          Width = 872
          Height = 58
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 6
          Caption = 'Endere'#231'o do servidor da rede (o computador onde o servidor est'#225' instalado)'
          Visible = False
          object EditTerminalServer: TEdit
            Left = 0
            Top = 27
            Width = 400
            Height = 25
            TabOrder = 0
            TextHint = 'ex.: 192.168.10.113:8090 ou https://servidor:8443'
          end
        end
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
          Caption = 'IP do servidor na rede (escolha na lista; usado no certificado e no endere'#231'o HTTPS)'
          object EditServerIp: TComboBox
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
        object CheckLoadDemo: TCheckBox
          Left = 0
          Top = 7800
          Width = 400
          Height = 24
          Align = alTop
          Caption = 'Carregar restaurante de demonstra'#231#227'o (card'#225'pio, mesas e fotos de exemplo)'
          TabOrder = 8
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
        Height = 620
        Caption = 'Conclu'#237'do'
        CardIndex = 3
        TabOrder = 3
        object FinishMain: TPanel
          Left = 0
          Top = 0
          Width = 872
          Height = 584
          Align = alClient
          BevelOuter = bvNone
          TabOrder = 0
          object LabelFinishCheck: TLabel
            Left = 0
            Top = 0
            Width = 872
            Height = 42
            Align = alTop
            Alignment = taCenter
            AutoSize = False
            Caption = #10003
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clTeal
            Font.Height = -29
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            Layout = tlCenter
          end
          object LabelFinishTitle: TLabel
            Left = 0
            Top = 42
            Width = 872
            Height = 40
            Align = alTop
            Alignment = taCenter
            AutoSize = False
            Caption = 'Instala'#231#227'o conclu'#237'da!'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -24
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            Layout = tlCenter
          end
          object LabelFinishSubtitle: TLabel
            Left = 0
            Top = 82
            Width = 872
            Height = 24
            Align = alTop
            Alignment = taCenter
            AutoSize = False
            Caption = 'Seu sistema est'#225' pronto para uso.'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clGrayText
            Font.Height = -14
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            Layout = tlCenter
          end
          object LabelFinishConfigure: TLabel
            Left = 0
            Top = 106
            Width = 872
            Height = 34
            Align = alTop
            Alignment = taCenter
            AutoSize = False
            Caption = 'Configure seus tablets e celulares'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -17
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            Layout = tlCenter
          end
          object QrHost: TPanel
            Left = 0
            Top = 140
            Width = 872
            Height = 210
            Align = alTop
            BevelOuter = bvNone
            TabOrder = 0
            object ImageQr: TImage
              Left = 0
              Top = 0
              Width = 872
              Height = 210
              Align = alClient
              Center = True
              Proportional = True
              Stretch = True
            end
          end
          object LabelFinishUrl: TLabel
            Left = 0
            Top = 350
            Width = 872
            Height = 24
            Align = alTop
            Alignment = taCenter
            AutoSize = False
            Caption = 'http://'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clTeal
            Font.Height = -14
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            Layout = tlCenter
          end
          object LabelFinishScan: TLabel
            Left = 0
            Top = 374
            Width = 872
            Height = 24
            Align = alTop
            Alignment = taCenter
            AutoSize = False
            Caption = 'Escaneie com a c'#226'mera do celular'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -14
            Font.Name = 'Segoe UI'
            Font.Style = [fsBold]
            ParentFont = False
            Layout = tlCenter
          end
          object LabelFinishWifi: TLabel
            Left = 0
            Top = 398
            Width = 872
            Height = 22
            Align = alTop
            Alignment = taCenter
            AutoSize = False
            Caption = 'Conecte o aparelho ao mesmo Wi-Fi do restaurante.'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clGrayText
            Font.Height = -12
            Font.Name = 'Segoe UI'
            Font.Style = []
            ParentFont = False
            Layout = tlCenter
          end
          object CardsHost: TPanel
            Left = 0
            Top = 420
            Width = 872
            Height = 94
            Align = alTop
            BevelOuter = bvNone
            TabOrder = 1
            object CardFinishAndroid: TRhemCard
              Left = 36
              Top = 0
              Width = 396
              Height = 88
              Align = alLeft
              AlignWithMargins = True
              Margins.Left = 36
              Margins.Top = 0
              Margins.Right = 8
              Margins.Bottom = 0
              Padding.Left = 14
              Padding.Top = 8
              Padding.Right = 14
              Padding.Bottom = 8
              Variant = cvSubtle
              TabOrder = 0
              object LabelAndroidTitle: TLabel
                Left = 14
                Top = 10
                Width = 368
                Height = 20
                Caption = 'Android'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clTeal
                Font.Height = -13
                Font.Name = 'Segoe UI'
                Font.Style = [fsBold]
                ParentFont = False
              end
              object LabelAndroidText: TLabel
                Left = 14
                Top = 32
                Width = 368
                Height = 46
                Caption =
                  'Escaneie o c'#243'digo, instale o certificado e siga as instru'#231#245'es pa' +
                  'ra instalar o aplicativo.'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                WordWrap = True
              end
            end
            object CardFinishIos: TRhemCard
              Left = 440
              Top = 0
              Width = 396
              Height = 88
              Align = alClient
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 36
              Margins.Bottom = 0
              Padding.Left = 14
              Padding.Top = 8
              Padding.Right = 14
              Padding.Bottom = 8
              Variant = cvSubtle
              TabOrder = 1
              object LabelIosTitle: TLabel
                Left = 14
                Top = 10
                Width = 368
                Height = 20
                Caption = 'iPhone / iPad'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clTeal
                Font.Height = -13
                Font.Name = 'Segoe UI'
                Font.Style = [fsBold]
                ParentFont = False
              end
              object LabelIosText: TLabel
                Left = 14
                Top = 32
                Width = 368
                Height = 46
                Caption =
                  'Escaneie o c'#243'digo e siga as instru'#231#245'es de configura'#231#227'o do aparelh' +
                  'o.'
                Font.Charset = DEFAULT_CHARSET
                Font.Color = clWindowText
                Font.Height = -12
                Font.Name = 'Segoe UI'
                Font.Style = []
                ParentFont = False
                WordWrap = True
              end
            end
          end
          object CheckFinishOpen: TCheckBox
            Left = 36
            Top = 528
            Width = 360
            Height = 28
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 36
            Margins.Top = 10
            Margins.Right = 0
            Margins.Bottom = 0
            Caption = 'Abrir RhemAlice-Food ao concluir'
            Checked = True
            State = cbChecked
            TabOrder = 2
          end
          object CheckFinishShortcut: TCheckBox
            Left = 36
            Top = 566
            Width = 360
            Height = 28
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 36
            Margins.Top = 4
            Margins.Right = 0
            Margins.Bottom = 0
            Caption = 'Criar atalho na '#193'rea de Trabalho'
            Checked = True
            State = cbChecked
            TabOrder = 3
          end
        end
        object MemoTechnical: TMemo
          Left = 0
          Top = 0
          Width = 872
          Height = 584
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
          Top = 584
          Width = 872
          Height = 36
          Align = alBottom
          Kind = bkGhost
          IconName = 'info'
          Caption = 'Detalhes da instala'#231#227'o'
          OnClick = ButtonTechnicalClick
        end
      end
    end
  end
end
