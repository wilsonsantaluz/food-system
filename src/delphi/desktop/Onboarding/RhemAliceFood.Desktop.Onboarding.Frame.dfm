object OnboardingFrame: TOnboardingFrame
  Left = 0
  Top = 0
  Width = 1120
  Height = 760
  TabOrder = 0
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
      Title = 'Assistente inicial'
      Description = 'Passo 1 de 7'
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
      object ButtonDemo: TRhemButton
        Left = 1000
        Top = 0
        Width = 300
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'catalog'
        Caption = 'Carregar restaurante de demonstra'#231#227'o'
        OnClick = ButtonDemoClick
      end
      object ButtonBack: TRhemButton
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
        IconName = 'arrow-left'
        Caption = 'Voltar'
        OnClick = ButtonBackClick
      end
      object ButtonNext: TRhemButton
        Left = 3000
        Top = 0
        Width = 190
        Height = 36
        Align = alRight
        Kind = bkPrimary
        IconName = 'arrow-right'
        Caption = 'Vamos l'#225
        OnClick = ButtonNextClick
      end
    end
    object BodyCard: TRhemCard
      Left = 0
      Top = 72
      Width = 1072
      Height = 612
      Align = alClient
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      TabOrder = 1
      object ArtCard: TRhemCard
        Left = 0
        Top = 0
        Width = 300
        Height = 612
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 24
        Margins.Bottom = 0
        Variant = cvElevated
        TabOrder = 0
        object PaintArt: TPaintBox
          Left = 0
          Top = 0
          Width = 300
          Height = 612
          Align = alClient
          OnPaint = PaintArtPaint
        end
      end
      object StepsHost: TRhemCard
        Left = 300
        Top = 0
        Width = 772
        Height = 612
        Align = alClient
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        TabOrder = 1
      object CardWelcome: TRhemCard
        Left = 0
        Top = 0
        Width = 700
        Height = 500
        Align = alClient
        Padding.Left = 28
        Padding.Top = 20
        Padding.Right = 28
        Padding.Bottom = 20
        Title = 'Bem-vindo ao RhemAlice-Food'
        Description = 'Em poucos passos o sistema fica pronto para vender.'
        TitleIcon = 'store'
        TabOrder = 0
        Visible = False
        object LabelWelcome: TLabel
          Left = 0
          Top = 1000
          Width = 600
          Height = 300
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 12
          AutoSize = False
          Caption = 'Vamos criar a estrutura b'#225'sica do seu restaurante:'#13#10#13#10'  '#8226'  Grupo econ'#244'mico: re'#250'ne as empresas do mesmo dono.'#13#10'  '#8226'  Empresa: quem recebe os pagamentos e emite os documentos.'#13#10'  '#8226'  Filial: o restaurante onde as vendas acontecem.'#13#10'  '#8226'  Sal'#227'o e mesas: onde os tablets abrem os pedidos.'#13#10'  '#8226'  Cart'#245'es-comanda: um c'#243'digo com QR Code para cada comanda.'#13#10#13#10'Cada passo explica o que pede, e tudo pode ser alterado depois nos menus. Nada '#233' criado antes da confer'#234'ncia final.'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -15
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
      end
      object CardGroup: TRhemCard
        Left = 0
        Top = 0
        Width = 700
        Height = 500
        Align = alClient
        Padding.Left = 28
        Padding.Top = 20
        Padding.Right = 28
        Padding.Bottom = 20
        Title = 'Grupo econ'#244'mico'
        Description = 'Re'#250'ne as empresas do mesmo propriet'#225'rio.'
        TitleIcon = 'organization'
        TabOrder = 1
        Visible = False
        object LabelGroup: TLabel
          Left = 0
          Top = 1000
          Width = 600
          Height = 56
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 12
          AutoSize = False
          Caption = 'Se voc'#234' tem uma s'#243' empresa, use o nome dela ou o do neg'#243'cio. Exemplo: Fam'#237'lia Silva.'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -15
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
        object FieldGroup: TRhemFormField
          Left = 0
          Top = 2000
          Width = 600
          Height = 82
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 8
          Caption = 'Nome do grupo'
          Description = 'Aparece nos relat'#243'rios que re'#250'nem mais de uma empresa.'
          Required = True
          object EditGroup: TEdit
            Left = 12
            Top = 31
            Width = 576
            Height = 21
            MaxLength = 120
            Text = ''
          end
        end
      end
      object CardCompany: TRhemCard
        Left = 0
        Top = 0
        Width = 700
        Height = 500
        Align = alClient
        Padding.Left = 28
        Padding.Top = 20
        Padding.Right = 28
        Padding.Bottom = 20
        Title = 'Empresa'
        Description = 'Quem recebe os pagamentos e emite os documentos.'
        TitleIcon = 'catalog'
        TabOrder = 2
        Visible = False
        object LabelCompany: TLabel
          Left = 0
          Top = 1000
          Width = 600
          Height = 56
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 12
          AutoSize = False
          Caption = 'Informe o nome fantasia ou a raz'#227'o social. O CNPJ e os dados fiscais ficam em Organiza'#231#227'o, depois.'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -15
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
        object FieldCompany: TRhemFormField
          Left = 0
          Top = 2000
          Width = 600
          Height = 82
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 8
          Caption = 'Nome da empresa'
          Description = 'Exemplo: Silva Alimentos Ltda.'
          Required = True
          object EditCompany: TEdit
            Left = 12
            Top = 31
            Width = 576
            Height = 21
            MaxLength = 120
            Text = ''
          end
        end
      end
      object CardEstablishment: TRhemCard
        Left = 0
        Top = 0
        Width = 700
        Height = 500
        Align = alClient
        Padding.Left = 28
        Padding.Top = 20
        Padding.Right = 28
        Padding.Bottom = 20
        Title = 'Filial'
        Description = 'O restaurante onde as vendas acontecem.'
        TitleIcon = 'store'
        TabOrder = 3
        Visible = False
        object LabelEstablishment: TLabel
          Left = 0
          Top = 1000
          Width = 600
          Height = 56
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 12
          AutoSize = False
          Caption = #201' o nome que o cliente v'#234' no tablet e nos comprovantes. Exemplo: Pizzaria Bom Gosto - Centro.'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -15
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
        object FieldEstablishment: TRhemFormField
          Left = 0
          Top = 2000
          Width = 600
          Height = 82
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 8
          Caption = 'Nome da filial'
          Description = 'Cada loja f'#237'sica '#233' uma filial.'
          Required = True
          object EditEstablishment: TEdit
            Left = 12
            Top = 31
            Width = 576
            Height = 21
            MaxLength = 120
            Text = ''
          end
        end
      end
      object CardFloor: TRhemCard
        Left = 0
        Top = 0
        Width = 700
        Height = 500
        Align = alClient
        Padding.Left = 28
        Padding.Top = 20
        Padding.Right = 28
        Padding.Bottom = 20
        Title = 'Sal'#227'o e mesas'
        Description = 'Onde os tablets abrem os pedidos.'
        TitleIcon = 'floor'
        TabOrder = 4
        Visible = False
        object LabelFloor: TLabel
          Left = 0
          Top = 1000
          Width = 600
          Height = 56
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 12
          AutoSize = False
          Caption = 'Cria um ambiente e as mesas numeradas de 1 at'#233' a quantidade informada. Informe 0 para n'#227'o criar mesas agora.'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -15
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
        object FieldRoom: TRhemFormField
          Left = 0
          Top = 2000
          Width = 600
          Height = 82
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 8
          Caption = 'Nome do ambiente'
          Description = 'Exemplo: Sal'#227'o, Varanda, '#193'rea externa.'
          Required = True
          object EditRoom: TEdit
            Left = 12
            Top = 31
            Width = 576
            Height = 21
            MaxLength = 60
            Text = 'Sal'#227'o'
          end
        end
        object FieldTables: TRhemFormField
          Left = 0
          Top = 3000
          Width = 600
          Height = 82
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 8
          Caption = 'Quantidade de mesas'
          Description = 'De 0 a 99.'
          Required = True
          object EditTables: TEdit
            Left = 12
            Top = 31
            Width = 576
            Height = 21
            MaxLength = 2
            Text = '10'
            NumbersOnly = True
          end
        end
      end
      object CardCards: TRhemCard
        Left = 0
        Top = 0
        Width = 700
        Height = 500
        Align = alClient
        Padding.Left = 28
        Padding.Top = 20
        Padding.Right = 28
        Padding.Bottom = 20
        Title = 'Cart'#245'es-comanda'
        Description = 'Um c'#243'digo com QR Code para cada comanda.'
        TitleIcon = 'ticket'
        TabOrder = 5
        Visible = False
        object LabelCards: TLabel
          Left = 0
          Top = 1000
          Width = 600
          Height = 72
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 12
          AutoSize = False
          Caption = 'O cliente l'#234' o QR Code do cart'#227'o no tablet, e o PDV usa o mesmo c'#243'digo. Informe 0 para gerar depois em Sal'#227'o > Cart'#245'es de comanda, onde tamb'#233'm se imprime a s'#233'rie com QR Code.'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -15
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
        object FieldPrefix: TRhemFormField
          Left = 0
          Top = 2000
          Width = 600
          Height = 82
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 8
          Caption = 'Prefixo dos cart'#245'es'
          Description = 'Letras, n'#250'meros ou h'#237'fen. Exemplo: REST- gera REST-001, REST-002...'
          Required = True
          object EditPrefix: TEdit
            Left = 12
            Top = 31
            Width = 576
            Height = 21
            MaxLength = 12
            Text = 'REST-'
          end
        end
        object FieldCards: TRhemFormField
          Left = 0
          Top = 3000
          Width = 600
          Height = 82
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 8
          Caption = 'Quantidade de cart'#245'es'
          Description = 'De 0 a 500.'
          Required = True
          object EditCards: TEdit
            Left = 12
            Top = 31
            Width = 576
            Height = 21
            MaxLength = 3
            Text = '20'
            NumbersOnly = True
          end
        end
      end
      object CardTablet: TRhemCard
        Left = 0
        Top = 0
        Width = 700
        Height = 500
        Align = alClient
        Padding.Left = 28
        Padding.Top = 20
        Padding.Right = 28
        Padding.Bottom = 20
        Title = 'Parear tablet'
        Description = 'O tablet da mesa recebe um c'#243'digo para se conectar.'
        TitleIcon = 'floor'
        TabOrder = 8
        Visible = False
        object LabelTablet: TLabel
          Left = 0
          Top = 1000
          Width = 600
          Height = 72
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 12
          AutoSize = False
          Caption = 'Informe um nome para o tablet (ex.: Tablet mesa 1) e o c'#243'digo de pareamento aparece no fim do assistente. Deixe vazio para parear depois em Sal'#227'o > Terminais.'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -15
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
        object FieldTablet: TRhemFormField
          Left = 0
          Top = 2000
          Width = 600
          Height = 82
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 8
          Caption = 'Nome do tablet'
          Description = 'Opcional. At'#233' 120 letras.'
          object EditTablet: TEdit
            Left = 12
            Top = 31
            Width = 576
            Height = 21
            MaxLength = 120
            Text = 'Tablet 1'
          end
        end
      end
      object CardReview: TRhemCard
        Left = 0
        Top = 0
        Width = 700
        Height = 500
        Align = alClient
        Padding.Left = 28
        Padding.Top = 20
        Padding.Right = 28
        Padding.Bottom = 20
        Title = 'Conferir e criar'
        Description = 'Nada '#233' criado antes de voc'#234' confirmar.'
        TitleIcon = 'check'
        TabOrder = 6
        Visible = False
        object LabelSummary: TLabel
          Left = 0
          Top = 1000
          Width = 600
          Height = 140
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 12
          AutoSize = False
          Caption = ''
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -15
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
        object LabelReviewHint: TLabel
          Left = 0
          Top = 2000
          Width = 600
          Height = 48
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 12
          AutoSize = False
          Caption = 'Se algo falhar no meio, o que j'#225' foi criado fica e o bot'#227'o Criar tudo continua de onde parou.'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -15
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
      end
      object CardDone: TRhemCard
        Left = 0
        Top = 0
        Width = 700
        Height = 500
        Align = alClient
        Padding.Left = 28
        Padding.Top = 20
        Padding.Right = 28
        Padding.Bottom = 20
        Title = 'Tudo pronto!'
        Description = 'A estrutura b'#225'sica foi criada.'
        TitleIcon = 'check'
        TabOrder = 7
        Visible = False
        object LabelDone: TLabel
          Left = 0
          Top = 1000
          Width = 600
          Height = 200
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 12
          AutoSize = False
          Caption = 'Pr'#243'ximos passos:'#13#10#13#10'  '#8226'  Cadastre os produtos em Cat'#225'logo > Montar card'#225'pio (console web).'#13#10'  '#8226'  Pareie o tablet em Sal'#227'o > Terminais.'#13#10'  '#8226'  Imprima os cart'#245'es-comanda em Sal'#227'o > Cart'#245'es de comanda.'#13#10'  '#8226'  Os tutoriais em v'#237'deo est'#227'o no menu Docs do console web.'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -15
          Font.Name = 'Segoe UI'
          Font.Style = []
          ParentFont = False
          WordWrap = True
        end
      end
      end
    end
  end
end
