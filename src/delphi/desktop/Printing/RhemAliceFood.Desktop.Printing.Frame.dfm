object PrintingFrame: TPrintingFrame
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
    Padding.Bottom = 8
    Variant = cvPage
    TabOrder = 0
    object HeaderCard: TRhemCard
      Left = 0
      Top = 0
      Width = 1072
      Height = 64
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Impress'#227'o'
      Description = 'Fila da filial (produ'#231#227'o por setor, pr'#233'-conta e comprovante), setores e impressoras e NFC-e.'
      Variant = cvTransparent
      TitleStyle = tsPage
      TitleInline = True
      TabOrder = 0
      object ButtonHeaderNew: TRhemButton
        Left = 0
        Top = 0
        Width = 200
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 10
        Margins.Right = 0
        Margins.Bottom = 10
        Kind = bkPrimary
        IconName = 'plus'
        Caption = 'Novo setor'
        Hint = 'Criar um novo registro na aba atual'
        ShowHint = True
        OnClick = ButtonHeaderNewClick
      end
    end
    object TabsMain: TRhemTabBar
      Left = 24
      Top = 80
      Width = 1072
      Height = 44
      Align = alTop
      TabIcons.Strings = (
  'orders'
  'store'
  'tag'
  'ticket')
      CardPanel = CardPanelMain
      TabOrder = 1
      OnChange = TabsMainChange
    end
    object FooterBar: TRhemCard
      Left = 0
      Top = 0
      Width = 1072
      Height = 28
      Align = alBottom
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      TabOrder = 3
      object LabelMessage: TLabel
        Left = 0
        Top = 0
        Width = 1072
        Height = 28
        Align = alClient
        AutoSize = False
        Caption = 'Entre no sistema para consultar a impress'#227'o.'
        EllipsisPosition = epEndEllipsis
        Layout = tlCenter
      end
    end
    object CardPanelMain: TCardPanel
      Left = 24
      Top = 124
      Width = 1072
      Height = 600
      Align = alClient
      ActiveCard = CardQueue
      BevelOuter = bvNone
      Caption = 'CardPanelMain'
      TabOrder = 2
      object CardQueue: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Fila'
        CardIndex = 0
        TabOrder = 0
        object QueueBody: TRhemCard
          Left = 0
          Top = 0
          Width = 1072
          Height = 470
          Align = alClient
          Padding.Left = 0
          Padding.Top = 16
          Padding.Right = 0
          Padding.Bottom = 0
          Variant = cvPage
          TabOrder = 0
          object PreviewCard: TRhemCard
            Left = 0
            Top = 0
            Width = 440
            Height = 454
            Align = alRight
            AlignWithMargins = True
            Margins.Left = 16
            Margins.Top = 0
            Margins.Right = 0
            Margins.Bottom = 0
            Padding.Left = 20
            Padding.Top = 20
            Padding.Right = 20
            Padding.Bottom = 16
            Title = 'Pr'#233'via'
            Description = 'Selecione um trabalho na lista.'
            TabOrder = 1
            object MemoPreview: TMemo
              Left = 20
              Top = 80
              Width = 400
              Height = 300
              Align = alClient
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 12
              Font.Charset = DEFAULT_CHARSET
              Font.Color = clWindowText
              Font.Height = -13
              Font.Name = 'Consolas'
              Font.Style = []
              ParentFont = False
              ReadOnly = True
              ScrollBars = ssVertical
              TabOrder = 0
              WordWrap = False
            end
            object PreviewActions: TRhemCard
              Left = 0
              Top = 0
              Width = 400
              Height = 40
              Align = alBottom
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 8
              Margins.Right = 0
              Margins.Bottom = 0
              Padding.Left = 12
              Padding.Top = 4
              Padding.Right = 12
              Padding.Bottom = 4
              Variant = cvSubtle
              TabOrder = 1
              object ButtonPrint: TRhemButton
                Left = 0
                Top = 0
                Width = 140
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                Kind = bkPrimary
                IconName = 'download'
                Caption = 'Imprimir (F5)'
                Hint = 'Enviar '#224' impressora do setor ou do caixa'
                ShowHint = True
                OnClick = ButtonPrintClick
              end
              object ButtonMarkPrinted: TRhemButton
                Left = 0
                Top = 0
                Width = 110
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 8
                Margins.Bottom = 0
                IconName = 'check'
                Caption = 'Impresso'
                Hint = 'Marcar como impresso (por exemplo, depois de conferir a pr'#233'via)'
                ShowHint = True
                OnClick = ButtonMarkPrintedClick
              end
              object ButtonReprint: TRhemButton
                Left = 0
                Top = 0
                Width = 120
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 8
                Margins.Bottom = 0
                Kind = bkGhost
                IconName = 'refresh'
                Caption = 'Reimprimir'
                Hint = 'Criar uma c'#243'pia marcada REIMPRESS'#195'O'
                ShowHint = True
                OnClick = ButtonReprintClick
              end
            end
          end
          object QueueList: TRhemCard
            Left = 0
            Top = 0
            Width = 600
            Height = 454
            Align = alClient
            Padding.Left = 1
            Padding.Top = 0
            Padding.Right = 1
            Padding.Bottom = 1
            TabOrder = 0
            object QueueToolbar: TRhemCard
              Left = 0
              Top = 0
              Width = 600
              Height = 64
              Align = alTop
              Padding.Left = 16
              Padding.Top = 14
              Padding.Right = 16
              Padding.Bottom = 14
              Variant = cvTransparent
              TabOrder = 0
              object StatusQueue: TRhemTabBar
                Left = 0
                Top = 14
                Width = 300
                Height = 36
                Align = alLeft
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Tabs.Strings = (
  'Pendentes'
  'Impressos'
  'Todos')
                Style = tsSegmented
                TabOrder = 1
                OnChange = StatusQueueChange
              end
              object CheckAutoPrint: TCheckBox
                Left = 320
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Caption = 'Autom'#225'tico'
                Hint = 'Imprimir automaticamente: consulta a fila a cada 5 segundos e imprime os pendentes'
                ShowHint = True
                TabOrder = 2
                OnClick = CheckAutoPrintClick
              end
              object ButtonQueueRefresh: TRhemButton
                Left = 0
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
                Hint = 'Recarregar a fila'
                ShowHint = True
                OnClick = ButtonQueueRefreshClick
              end
            end
            object QueueSettings: TRhemCard
              Left = 0
              Top = 0
              Width = 600
              Height = 76
              Align = alBottom
              Padding.Left = 16
              Padding.Top = 4
              Padding.Right = 16
              Padding.Bottom = 8
              Variant = cvTransparent
              TabOrder = 2
              object FieldCashPrinter: TRhemFormField
                Left = 16
                Top = 4
                Width = 360
                Height = 58
                Align = alLeft
                Caption = 'Impressora do caixa (pr'#233'-conta, comprovante e itens sem setor)'
                TabOrder = 0
                object ComboCashPrinter: TComboBox
                  Left = 12
                  Top = 31
                  Width = 336
                  Height = 21
                  Anchors = [akLeft, akTop, akRight]
                  Style = csDropDownList
                  TabOrder = 0
                  OnChange = ComboCashPrinterChange
                end
              end
            end
            object GridJobs: TRhemDataGrid
              Tag = 0
              Left = 1
              Top = 64
              Width = 600
              Height = 340
              Align = alClient
              Header.AutoSizeIndex = 2
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              MultiSelect = False
              EmptyTitle = 'Fila vazia'
              EmptyDescription = 'Os pedidos enviados '#224' produ'#231#227'o aparecem aqui.'
              TabOrder = 1
              OnSelectionChanged = GridJobsSelectionChanged
              Header.Columns = <
                item
                  Alignment = taRightJustify
                  Position = 0
                  Text = 'Pedido'
                  Width = 80
                  FieldName = 'order_number'
                  Kind = ckNumber
                end
                item
                  Position = 1
                  Text = 'Tipo'
                  Width = 110
                  FieldName = 'kind_label'
                end
                item
                  Position = 2
                  Text = 'Setor'
                  Width = 160
                  FieldName = 'sector_label'
                end
                item
                  Position = 3
                  Text = 'Situa'#231#227'o'
                  Width = 100
                  FieldName = 'status_label'
                end
                item
                  Position = 4
                  Text = 'Criado em'
                  Width = 130
                  FieldName = 'created_at'
                  Kind = ckDateTime
                end>
            end
          end
        end
      end
      object CardSectors: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Setores'
        CardIndex = 1
        TabOrder = 1
        object SectorsBody: TRhemCard
          Left = 0
          Top = 0
          Width = 1072
          Height = 470
          Align = alClient
          Padding.Left = 0
          Padding.Top = 16
          Padding.Right = 0
          Padding.Bottom = 0
          Variant = cvPage
          TabOrder = 0
          object SectorEditor: TRhemCard
            Left = 0
            Top = 0
            Width = 360
            Height = 454
            Align = alRight
            AlignWithMargins = True
            Margins.Left = 16
            Margins.Top = 0
            Margins.Right = 0
            Margins.Bottom = 0
            Padding.Left = 20
            Padding.Top = 20
            Padding.Right = 20
            Padding.Bottom = 16
            Title = 'Dados do setor'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            TabOrder = 1
            object FieldSectorName: TRhemFormField
              Left = 0
              Top = 0
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 10
              Caption = 'Nome'
              Required = True
              TabOrder = 0
              object EditSectorName: TEdit
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                Anchors = [akLeft, akTop, akRight]
                MaxLength = 60
                TabOrder = 0
                TextHint = 'Cozinha, Bar, Pizzaria...'
                OnChange = EditorChanged
              end
            end
            object FieldSectorPrinter: TRhemFormField
              Left = 0
              Top = 0
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 10
              Caption = 'Impressora do Windows (opcional)'
              TabOrder = 1
              object ComboSectorPrinter: TComboBox
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                Anchors = [akLeft, akTop, akRight]
                Style = csDropDown
                TabOrder = 0
                OnChange = EditorChanged
              end
            end
            object SectorNetworkRow: TRhemCard
              Left = 0
              Top = 0
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 10
              Padding.Left = 0
              Padding.Top = 0
              Padding.Right = 0
              Padding.Bottom = 0
              Variant = cvTransparent
              TabOrder = 2
              object FieldSectorHost: TRhemFormField
                Left = 0
                Top = 0
                Width = 190
                Height = 58
                Align = alClient
                Caption = 'IP da impressora de rede'
                TabOrder = 0
                object EditSectorHost: TEdit
                  Left = 12
                  Top = 31
                  Width = 276
                  Height = 21
                  Anchors = [akLeft, akTop, akRight]
                  MaxLength = 120
                  TabOrder = 0
                  TextHint = '192.168.0.50'
                  OnChange = EditorChanged
                end
              end
              object FieldSectorPort: TRhemFormField
                Left = 200
                Top = 0
                Width = 100
                Height = 58
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 12
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                Caption = 'Porta'
                TabOrder = 1
                object EditSectorPort: TEdit
                  Left = 12
                  Top = 31
                  Width = 276
                  Height = 21
                  Anchors = [akLeft, akTop, akRight]
                  MaxLength = 5
                  TabOrder = 0
                  TextHint = '9100'
                  OnChange = EditorChanged
                end
              end
            end
            object SectorColumnsRow: TRhemCard
              Left = 0
              Top = 0
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 10
              Padding.Left = 0
              Padding.Top = 0
              Padding.Right = 0
              Padding.Bottom = 0
              Variant = cvTransparent
              TabOrder = 3
              object FieldSectorColumns: TRhemFormField
                Left = 0
                Top = 0
                Width = 150
                Height = 58
                Align = alLeft
                Caption = 'Colunas da bobina'
                Required = True
                TabOrder = 0
                object ComboSectorColumns: TComboBox
                  Left = 12
                  Top = 31
                  Width = 276
                  Height = 21
                  Anchors = [akLeft, akTop, akRight]
                  Style = csDropDown
                  TabOrder = 0
                  Items.Strings = (
  '32'
  '42'
  '48')
                  OnChange = EditorChanged
                end
              end
              object CheckSectorActive: TCheckBox
                Left = 170
                Top = 0
                Width = 130
                Height = 58
                Align = alClient
                AlignWithMargins = True
                Margins.Left = 20
                Margins.Top = 26
                Margins.Right = 0
                Margins.Bottom = 4
                Caption = 'Setor ativo'
                TabOrder = 1
                OnClick = EditorChanged
              end
            end
            object SectorLimitsRow: TRhemCard
              Left = 0
              Top = 0
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 0
              Padding.Left = 0
              Padding.Top = 0
              Padding.Right = 0
              Padding.Bottom = 0
              Variant = cvTransparent
              TabOrder = 4
              object FieldSectorAttention: TRhemFormField
                Left = 0
                Top = 0
                Width = 144
                Height = 58
                Align = alLeft
                Caption = 'Aten'#231#227'o (min)'
                TabOrder = 0
                object EditSectorAttention: TEdit
                  Left = 12
                  Top = 31
                  Width = 276
                  Height = 21
                  Anchors = [akLeft, akTop, akRight]
                  MaxLength = 4
                  TabOrder = 0
                  TextHint = '15'
                  OnChange = EditorChanged
                end
              end
              object FieldSectorCritical: TRhemFormField
                Left = 0
                Top = 0
                Width = 300
                Height = 58
                Align = alClient
                AlignWithMargins = True
                Margins.Left = 12
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                Caption = 'Cr'#237'tico (min)'
                TabOrder = 1
                object EditSectorCritical: TEdit
                  Left = 12
                  Top = 31
                  Width = 276
                  Height = 21
                  Anchors = [akLeft, akTop, akRight]
                  MaxLength = 4
                  TabOrder = 0
                  TextHint = '25'
                  OnChange = EditorChanged
                end
              end
            end
            object SectorEditorActions: TRhemCard
              Left = 0
              Top = 0
              Width = 300
              Height = 40
              Align = alBottom
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 8
              Margins.Right = 0
              Margins.Bottom = 0
              Padding.Left = 12
              Padding.Top = 4
              Padding.Right = 12
              Padding.Bottom = 4
              Variant = cvSubtle
              TabOrder = 90
              object ButtonSectorSave: TRhemButton
                Tag = 1
                Left = 0
                Top = 0
                Width = 120
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                Kind = bkPrimary
                IconName = 'save'
                Caption = 'Salvar'
                Enabled = False
                Hint = 'Gravar as altera'#231#245'es na API (Ctrl+S)'
                OnClick = ButtonSaveClick
              end
              object ButtonSectorCancel: TRhemButton
                Tag = 1
                Left = 0
                Top = 0
                Width = 116
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Kind = bkSecondary
                IconName = 'x'
                Caption = 'Cancelar'
                Enabled = False
                Hint = 'Descartar as altera'#231#245'es do editor'
                OnClick = ButtonCancelClick
              end
            end
          end
          object SectorList: TRhemCard
            Left = 0
            Top = 0
            Width = 600
            Height = 454
            Align = alClient
            Padding.Left = 1
            Padding.Top = 0
            Padding.Right = 1
            Padding.Bottom = 1
            TabOrder = 0
            object SectorToolbar: TRhemCard
              Left = 0
              Top = 0
              Width = 600
              Height = 64
              Align = alTop
              Padding.Left = 16
              Padding.Top = 14
              Padding.Right = 16
              Padding.Bottom = 14
              Variant = cvTransparent
              TabOrder = 0
              object SearchSector: TRhemSearchBox
                Left = 16
                Top = 14
                Width = 200
                Height = 36
                Align = alClient
                Constraints.MinWidth = 160
                TextHint = 'Pesquisar...'
                TabOrder = 0
              end
              object StatusSector: TRhemTabBar
                Left = 0
                Top = 14
                Width = 214
                Height = 36
                Align = alLeft
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Tabs.Strings = (
  'Todos'
  'Ativos'
  'Inativos')
                Style = tsSegmented
                TabOrder = 1
              end
              object ButtonSectorRefresh: TRhemButton
                Tag = 1
                Left = 0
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
                Hint = 'Recarregar a lista da API'
                ShowHint = True
                OnClick = ButtonRefreshClick
              end
            end
            object GridSector: TRhemDataGrid
              Tag = 1
              Left = 1
              Top = 64
              Width = 600
              Height = 340
              Align = alClient
              Header.AutoSizeIndex = 1
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              SearchBox = SearchSector
              StatusTabs = StatusSector
              RowActions = PopupSectorActions
              MultiSelect = False
              EmptyTitle = 'Nenhum setor cadastrado'
              EmptyDescription = 'Sem setor ativo, a filial n'#227'o imprime a produ'#231#227'o automaticamente.'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              OnGetCellText = GridLookupText
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Setor'
                  Width = 200
                  FieldName = 'name'
                end
                item
                  Position = 1
                  Text = 'Impressora'
                  Width = 220
                  FieldName = 'printer_label'
                end
                item
                  Alignment = taRightJustify
                  Position = 2
                  Text = 'Colunas'
                  Width = 70
                  FieldName = 'paper_columns'
                  Kind = ckNumber
                end
                item
                  Alignment = taRightJustify
                  Position = 3
                  Text = 'Aten'#231#227'o'
                  Width = 70
                  FieldName = 'attention_minutes'
                  Kind = ckNumber
                end
                item
                  Alignment = taRightJustify
                  Position = 4
                  Text = 'Cr'#237'tico'
                  Width = 70
                  FieldName = 'critical_minutes'
                  Kind = ckNumber
                end
                item
                  Position = 5
                  Text = 'Situa'#231#227'o'
                  Width = 100
                  FieldName = 'active'
                  Kind = ckStatus
                end
                item
                  Position = 6
                  Width = 52
                  Kind = ckActions
                end>
            end
          end
        end
      end
      object CardLinks: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Categorias'
        CardIndex = 2
        TabOrder = 2
        object LinksBody: TRhemCard
          Left = 0
          Top = 0
          Width = 1072
          Height = 470
          Align = alClient
          Padding.Left = 0
          Padding.Top = 16
          Padding.Right = 0
          Padding.Bottom = 0
          Variant = cvPage
          TabOrder = 0
          object LinkEditor: TRhemCard
            Left = 0
            Top = 0
            Width = 360
            Height = 454
            Align = alRight
            AlignWithMargins = True
            Margins.Left = 16
            Margins.Top = 0
            Margins.Right = 0
            Margins.Bottom = 0
            Padding.Left = 20
            Padding.Top = 20
            Padding.Right = 20
            Padding.Bottom = 16
            Title = 'Destino da categoria'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Enabled = False
            TabOrder = 1
            object FieldLinkCategory: TRhemFormField
              Left = 0
              Top = 0
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 12
              Caption = 'Categoria'
              Required = True
              TabOrder = 0
              object ComboLinkCategory: TComboBox
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                Anchors = [akLeft, akTop, akRight]
                Style = csDropDownList
                TabOrder = 0
                OnChange = EditorChanged
              end
            end
            object FieldLinkSector: TRhemFormField
              Left = 0
              Top = 0
              Width = 300
              Height = 58
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 12
              Caption = 'Setor de produ'#231#227'o'
              Required = True
              TabOrder = 1
              object ComboLinkSector: TComboBox
                Left = 12
                Top = 31
                Width = 276
                Height = 21
                Anchors = [akLeft, akTop, akRight]
                Style = csDropDownList
                TabOrder = 0
                OnChange = EditorChanged
              end
            end
            object CheckLinkActive: TCheckBox
              Left = 0
              Top = 200
              Width = 300
              Height = 24
              Align = alTop
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 8
              Caption = 'V'#237'nculo ativo'
              TabOrder = 2
              OnClick = EditorChanged
            end
            object LinkEditorActions: TRhemCard
              Left = 0
              Top = 0
              Width = 300
              Height = 40
              Align = alBottom
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 8
              Margins.Right = 0
              Margins.Bottom = 0
              Padding.Left = 12
              Padding.Top = 4
              Padding.Right = 12
              Padding.Bottom = 4
              Variant = cvSubtle
              TabOrder = 90
              object ButtonLinkSave: TRhemButton
                Tag = 2
                Left = 0
                Top = 0
                Width = 120
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                Kind = bkPrimary
                IconName = 'save'
                Caption = 'Salvar'
                Enabled = False
                Hint = 'Gravar as altera'#231#245'es na API (Ctrl+S)'
                OnClick = ButtonSaveClick
              end
              object ButtonLinkCancel: TRhemButton
                Tag = 2
                Left = 0
                Top = 0
                Width = 116
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Kind = bkSecondary
                IconName = 'x'
                Caption = 'Cancelar'
                Enabled = False
                Hint = 'Descartar as altera'#231#245'es do editor'
                OnClick = ButtonCancelClick
              end
            end
          end
          object LinkList: TRhemCard
            Left = 0
            Top = 0
            Width = 600
            Height = 454
            Align = alClient
            Padding.Left = 1
            Padding.Top = 0
            Padding.Right = 1
            Padding.Bottom = 1
            TabOrder = 0
            object LinkToolbar: TRhemCard
              Left = 0
              Top = 0
              Width = 600
              Height = 64
              Align = alTop
              Padding.Left = 16
              Padding.Top = 14
              Padding.Right = 16
              Padding.Bottom = 14
              Variant = cvTransparent
              TabOrder = 0
              object StatusLink: TRhemTabBar
                Left = 0
                Top = 14
                Width = 214
                Height = 36
                Align = alLeft
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Tabs.Strings = (
  'Todos'
  'Ativos'
  'Inativos')
                Style = tsSegmented
                TabOrder = 1
              end
              object ButtonLinkRefresh: TRhemButton
                Tag = 2
                Left = 0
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
                Hint = 'Recarregar a lista da API'
                ShowHint = True
                OnClick = ButtonRefreshClick
              end
            end
            object GridLink: TRhemDataGrid
              Tag = 2
              Left = 1
              Top = 64
              Width = 600
              Height = 340
              Align = alClient
              Header.AutoSizeIndex = 1
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              StatusTabs = StatusLink
              RowActions = PopupLinkActions
              MultiSelect = False
              EmptyTitle = 'Nenhuma categoria vinculada'
              EmptyDescription = 'Itens de categoria sem setor saem numa comanda "Produ'#231#227'o".'
              TabOrder = 1
              OnRowActivate = GridRowActivate
              OnGetCellText = GridLookupText
              Header.Columns = <
                item
                  Position = 0
                  Text = 'Categoria'
                  Width = 240
                  FieldName = 'category_id'
                end
                item
                  Position = 1
                  Text = 'Setor'
                  Width = 200
                  FieldName = 'production_sector_id'
                end
                item
                  Position = 2
                  Text = 'Situa'#231#227'o'
                  Width = 100
                  FieldName = 'active'
                  Kind = ckStatus
                end
                item
                  Position = 3
                  Width = 52
                  Kind = ckActions
                end>
            end
          end
        end
      end
      object CardNfce: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'NFC-e'
        CardIndex = 3
        TabOrder = 3
        object NfceBody: TRhemCard
          Left = 0
          Top = 0
          Width = 1072
          Height = 470
          Align = alClient
          Padding.Left = 0
          Padding.Top = 16
          Padding.Right = 0
          Padding.Bottom = 0
          Variant = cvPage
          TabOrder = 0
          object NfceDetail: TRhemCard
            Left = 0
            Top = 0
            Width = 380
            Height = 454
            Align = alRight
            AlignWithMargins = True
            Margins.Left = 16
            Margins.Top = 0
            Margins.Right = 0
            Margins.Bottom = 0
            Padding.Left = 20
            Padding.Top = 20
            Padding.Right = 20
            Padding.Bottom = 16
            Title = 'NFC-e'
            Description = 'Selecione uma nota na lista.'
            TabOrder = 1
            object LabelNfceInfo: TLabel
              Left = 20
              Top = 80
              Width = 340
              Height = 200
              Align = alClient
              AutoSize = False
              WordWrap = True
              Caption = ''
            end
            object NfceActions: TRhemCard
              Left = 0
              Top = 0
              Width = 340
              Height = 84
              Align = alBottom
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 8
              Margins.Right = 0
              Margins.Bottom = 0
              Padding.Left = 12
              Padding.Top = 4
              Padding.Right = 12
              Padding.Bottom = 4
              Variant = cvSubtle
              TabOrder = 1
              object NfceActionsTop: TRhemCard
                Left = 0
                Top = 0
                Width = 340
                Height = 40
                Align = alTop
                Padding.Left = 0
                Padding.Top = 0
                Padding.Right = 0
                Padding.Bottom = 0
                Variant = cvTransparent
                TabOrder = 0
                object ButtonNfceRetransmit: TRhemButton
                  Left = 0
                  Top = 0
                  Width = 150
                  Height = 36
                  Align = alRight
                  AlignWithMargins = True
                  Margins.Left = 0
                  Margins.Top = 0
                  Margins.Right = 0
                  Margins.Bottom = 0
                  Kind = bkPrimary
                  IconName = 'upload'
                  Caption = 'Retransmitir'
                  Hint = 'Enviar de novo (pendente, conting'#234'ncia ou rejeitada)'
                  ShowHint = True
                  OnClick = ButtonNfceRetransmitClick
                end
                object ButtonNfceConsult: TRhemButton
                  Left = 0
                  Top = 0
                  Width = 150
                  Height = 36
                  Align = alRight
                  AlignWithMargins = True
                  Margins.Left = 0
                  Margins.Top = 0
                  Margins.Right = 8
                  Margins.Bottom = 0
                  IconName = 'search'
                  Caption = 'Consultar'
                  Hint = 'Consultar a chave na SEFAZ'
                  ShowHint = True
                  OnClick = ButtonNfceConsultClick
                end
              end
              object NfceActionsBottom: TRhemCard
                Left = 0
                Top = 0
                Width = 340
                Height = 40
                Align = alBottom
                Padding.Left = 0
                Padding.Top = 0
                Padding.Right = 0
                Padding.Bottom = 0
                Variant = cvTransparent
                TabOrder = 1
                object ButtonNfceCancel: TRhemButton
                  Left = 0
                  Top = 0
                  Width = 150
                  Height = 36
                  Align = alRight
                  AlignWithMargins = True
                  Margins.Left = 0
                  Margins.Top = 0
                  Margins.Right = 0
                  Margins.Bottom = 0
                  Kind = bkDangerGhost
                  IconName = 'x'
                  Caption = 'Cancelar NFC-e'
                  Hint = 'Evento de cancelamento (justificativa de 15+ caracteres)'
                  ShowHint = True
                  OnClick = ButtonNfceCancelClick
                end
                object ButtonNfcePrint: TRhemButton
                  Left = 0
                  Top = 0
                  Width = 150
                  Height = 36
                  Align = alRight
                  AlignWithMargins = True
                  Margins.Left = 0
                  Margins.Top = 0
                  Margins.Right = 8
                  Margins.Bottom = 0
                  IconName = 'printer'
                  Caption = 'DANFE'
                  Hint = 'Colocar o DANFE de novo na fila de impress'#227'o'
                  ShowHint = True
                  OnClick = ButtonNfcePrintClick
                end
              end
            end
          end
          object NfceList: TRhemCard
            Left = 0
            Top = 0
            Width = 600
            Height = 454
            Align = alClient
            Padding.Left = 1
            Padding.Top = 0
            Padding.Right = 1
            Padding.Bottom = 1
            TabOrder = 0
            object NfceToolbar: TRhemCard
              Left = 0
              Top = 0
              Width = 600
              Height = 64
              Align = alTop
              Padding.Left = 16
              Padding.Top = 14
              Padding.Right = 16
              Padding.Bottom = 14
              Variant = cvTransparent
              TabOrder = 0
              object StatusNfce: TRhemTabBar
                Left = 0
                Top = 14
                Width = 430
                Height = 36
                Align = alLeft
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Tabs.Strings = (
  'Pendentes'
  'Rejeitadas'
  'Autorizadas'
  'Canceladas'
  'Todas')
                Style = tsSegmented
                TabOrder = 1
                OnChange = StatusNfceChange
              end
              object CheckNfceAuto: TCheckBox
                Left = 450
                Top = 14
                Width = 120
                Height = 36
                Align = alClient
                Caption = 'Autom'#225'tico'
                Hint = 'Retransmitir pendentes e conting'#234'ncias a cada 2 minutos'
                ShowHint = True
                TabOrder = 2
                OnClick = CheckNfceAutoClick
              end
              object ButtonNfceRefresh: TRhemButton
                Left = 0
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
                Hint = 'Recarregar a lista'
                ShowHint = True
                OnClick = ButtonNfceRefreshClick
              end
              object ButtonNfceInvalidate: TRhemButton
                Left = 0
                Top = 0
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'ban'
                IconOnly = True
                Caption = 'Inutilizar'
                Hint = 'Inutilizar uma faixa de n'#250'meros'
                ShowHint = True
                OnClick = ButtonNfceInvalidateClick
              end
              object ButtonNfcePending: TRhemButton
                Left = 0
                Top = 0
                Width = 36
                Height = 36
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 8
                Margins.Top = 0
                Margins.Right = 0
                Margins.Bottom = 0
                IconName = 'upload'
                IconOnly = True
                Caption = 'Retransmitir pendentes'
                Hint = 'Retransmitir agora as pendentes e conting'#234'ncias'
                ShowHint = True
                OnClick = ButtonNfcePendingClick
              end
            end
            object GridNfce: TRhemDataGrid
              Tag = 3
              Left = 1
              Top = 64
              Width = 600
              Height = 340
              Align = alClient
              Header.AutoSizeIndex = 4
              Header.Height = 42
              Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
              MultiSelect = False
              EmptyTitle = 'Nenhuma NFC-e'
              EmptyDescription = 'As notas emitidas no pagamento aparecem aqui.'
              TabOrder = 1
              OnSelectionChanged = GridNfceSelectionChanged
              Header.Columns = <
                item
                  Alignment = taRightJustify
                  Position = 0
                  Text = 'N'#250'mero'
                  Width = 80
                  FieldName = 'number'
                  Kind = ckNumber
                end
                item
                  Alignment = taRightJustify
                  Position = 1
                  Text = 'Pedido'
                  Width = 70
                  FieldName = 'order_number'
                  Kind = ckNumber
                end
                item
                  Position = 2
                  Text = 'Situa'#231#227'o'
                  Width = 150
                  FieldName = 'status_label'
                end
                item
                  Alignment = taRightJustify
                  Position = 3
                  Text = 'Total'
                  Width = 100
                  FieldName = 'total_cents'
                  Kind = ckMoney
                end
                item
                  Position = 4
                  Text = 'Retorno'
                  Width = 200
                  FieldName = 'reason_label'
                end
                item
                  Position = 5
                  Text = 'Emitida em'
                  Width = 130
                  FieldName = 'issued_at'
                  Kind = ckDateTime
                end>
            end
          end
        end
      end
    end
  end
  object PopupSectorActions: TPopupMenu
    Left = 1000
    Top = 152
    object MenuSectorEdit: TMenuItem
      Tag = 1
      Caption = 'Editar setor'
      OnClick = MenuEditClick
    end
    object MenuSectorDeactivate: TMenuItem
      Tag = 1
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuSectorActivate: TMenuItem
      Tag = 1
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
  end
  object PopupLinkActions: TPopupMenu
    Left = 1000
    Top = 216
    object MenuLinkEdit: TMenuItem
      Tag = 2
      Caption = 'Editar v'#237'nculo'
      OnClick = MenuEditClick
    end
    object MenuLinkDeactivate: TMenuItem
      Tag = 2
      Caption = 'Inativar selecionados'
      OnClick = MenuDeactivateClick
    end
    object MenuLinkActivate: TMenuItem
      Tag = 2
      Caption = 'Ativar selecionados'
      OnClick = MenuActivateClick
    end
  end
  object TimerQueue: TTimer
    Enabled = False
    Interval = 5000
    OnTimer = TimerQueueTimer
    Left = 1000
    Top = 24
  end
  object TimerNfce: TTimer
    Enabled = False
    Interval = 120000
    OnTimer = TimerNfceTimer
    Left = 1040
    Top = 24
  end
end
