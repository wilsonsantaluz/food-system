object OrdersFrame: TOrdersFrame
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
      Title = 'Pedidos'
      Description = 'Pedidos em andamento da filial, um por aba: sal'#227'o, balc'#227'o, retirada e entrega.'
      Variant = cvTransparent
      TabOrder = 0
      TitleStyle = tsPage
      TitleInline = True
      object ButtonRefresh: TRhemButton
        Left = 0
        Top = 0
        Width = 36
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 10
        Margins.Right = 8
        Margins.Bottom = 2
        IconName = 'refresh'
        IconOnly = True
        Caption = 'Atualizar'
        Hint = 'Recarregar os pedidos'
        ShowHint = True
        TabOrder = 1
        OnClick = ButtonRefreshClick
      end
      object ButtonNew: TRhemButton
        Left = 0
        Top = 0
        Width = 160
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 10
        Margins.Right = 8
        Margins.Bottom = 2
        Kind = bkPrimary
        IconName = 'plus'
        Caption = 'Novo pedido'
        TabOrder = 0
        OnClick = ButtonNewClick
      end
    end
    object TabsOrders: TTabControl
      Left = 24
      Top = 80
      Width = 1072
      Height = 30
      Align = alTop
      MultiLine = True
      TabOrder = 1
      OnChange = TabsOrdersChange
    end
    object NewCard: TRhemCard
      Left = 0
      Top = 0
      Width = 1072
      Height = 196
      Align = alTop
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 8
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 20
      Padding.Top = 44
      Padding.Right = 20
      Padding.Bottom = 8
      Title = 'Novo pedido'
      TabOrder = 2
      Visible = False
      object NewRow1: TRhemCard
        Left = 0
        Top = 0
        Width = 1032
        Height = 64
        Align = alTop
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        TabOrder = 0
        object FieldChannel: TRhemFormField
          Left = 0
          Top = 0
          Width = 150
          Height = 56
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 12
          Margins.Bottom = 0
          Caption = 'Tipo'
          TabOrder = 0
          object ComboChannel: TComboBox
            Left = 12
            Top = 29
            Width = 126
            Height = 21
            Anchors = [akLeft, akTop, akRight]
            Style = csDropDownList
            OnChange = ComboChannelChange
            TabOrder = 0
          end
        end
        object FieldTable: TRhemFormField
          Left = 0
          Top = 0
          Width = 150
          Height = 56
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 12
          Margins.Bottom = 0
          Caption = 'Mesa'
          TabOrder = 1
          object ComboTable: TComboBox
            Left = 12
            Top = 29
            Width = 126
            Height = 21
            Anchors = [akLeft, akTop, akRight]
            Style = csDropDownList
            TabOrder = 0
          end
        end
        object FieldZone: TRhemFormField
          Left = 0
          Top = 0
          Width = 240
          Height = 56
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 12
          Margins.Bottom = 0
          Caption = 'Regi'#227'o de entrega'
          TabOrder = 2
          object ComboZone: TComboBox
            Left = 12
            Top = 29
            Width = 216
            Height = 21
            Anchors = [akLeft, akTop, akRight]
            Style = csDropDownList
            TabOrder = 0
          end
        end
        object FieldNote: TRhemFormField
          Left = 0
          Top = 0
          Width = 360
          Height = 56
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 12
          Margins.Bottom = 0
          Caption = 'Observa'#231#227'o do pedido'
          TabOrder = 3
          object EditNote: TEdit
            Left = 12
            Top = 29
            Width = 336
            Height = 21
            Anchors = [akLeft, akTop, akRight]
            MaxLength = 250
            TabOrder = 0
          end
        end
      end
      object NewRow2: TRhemCard
        Left = 0
        Top = 0
        Width = 1032
        Height = 64
        Align = alTop
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        TabOrder = 1
        object FieldCustomerSearch: TRhemFormField
          Left = 0
          Top = 0
          Width = 200
          Height = 56
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 12
          Margins.Bottom = 0
          Caption = 'Buscar cliente (nome, telefone)'
          TabOrder = 0
          object EditCustomerSearch: TEdit
            Left = 12
            Top = 29
            Width = 176
            Height = 21
            Anchors = [akLeft, akTop, akRight]
            TabOrder = 0
          end
        end
        object ButtonCustomerSearch: TRhemButton
          Left = 0
          Top = 0
          Width = 36
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 18
          Margins.Right = 8
          Margins.Bottom = 2
          IconName = 'filter'
          IconOnly = True
          Caption = 'Buscar'
          Hint = 'Buscar clientes'
          ShowHint = True
          TabOrder = 1
          OnClick = ButtonCustomerSearchClick
        end
        object FieldCustomer: TRhemFormField
          Left = 0
          Top = 0
          Width = 220
          Height = 56
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 12
          Margins.Bottom = 0
          Caption = 'Cliente'
          TabOrder = 2
          object ComboCustomer: TComboBox
            Left = 12
            Top = 29
            Width = 196
            Height = 21
            Anchors = [akLeft, akTop, akRight]
            Style = csDropDownList
            OnChange = ComboCustomerChange
            TabOrder = 0
          end
        end
        object FieldAddress: TRhemFormField
          Left = 0
          Top = 0
          Width = 220
          Height = 56
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 12
          Margins.Bottom = 0
          Caption = 'Endere'#231'o'
          TabOrder = 3
          object ComboAddress: TComboBox
            Left = 12
            Top = 29
            Width = 196
            Height = 21
            Anchors = [akLeft, akTop, akRight]
            Style = csDropDownList
            TabOrder = 0
          end
        end
        object CheckFinishOnPayment: TCheckBox
          Left = 0
          Top = 0
          Width = 130
          Height = 24
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 24
          Margins.Right = 12
          Margins.Bottom = 4
          Caption = 'Finalizar ao pagar'
          TabOrder = 4
        end
        object ButtonCreate: TRhemButton
          Left = 0
          Top = 0
          Width = 90
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 18
          Margins.Right = 8
          Margins.Bottom = 2
          Kind = bkPrimary
          IconName = 'check'
          Caption = 'Abrir'
          TabOrder = 5
          OnClick = ButtonCreateClick
        end
        object ButtonCancelNew: TRhemButton
          Left = 0
          Top = 0
          Width = 100
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 18
          Margins.Right = 8
          Margins.Bottom = 2
          IconName = 'x'
          Caption = 'Cancelar'
          TabOrder = 6
          OnClick = ButtonCancelNewClick
        end
      end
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
      TabOrder = 4
      object LabelMessage: TLabel
        Left = 0
        Top = 0
        Width = 1072
        Height = 28
        Align = alClient
        AutoSize = False
        Caption = 'Entre no sistema para ver os pedidos.'
        EllipsisPosition = epEndEllipsis
        Layout = tlCenter
      end
    end
    object OrderBody: TRhemCard
      Left = 0
      Top = 0
      Width = 1072
      Height = 500
      Align = alClient
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 8
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      TabOrder = 3
      object ActionsScroll: TScrollBox
        Left = 756
        Top = 0
        Width = 300
        Height = 500
        Align = alRight
        BorderStyle = bsNone
        ParentBackground = False
        StyleElements = [seFont, seBorder]
        TabOrder = 1
        object ActionsCard: TRhemCard
          Left = 0
          Top = 0
          Width = 300
          Height = 1300
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 16
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 0
          Padding.Left = 16
          Padding.Top = 44
          Padding.Right = 16
          Padding.Bottom = 8
          Title = 'Etapa, fechamento e pagamento'
          TabOrder = 1
          object FieldStage: TRhemFormField
            Left = 0
            Top = 100
            Width = 268
            Height = 56
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 0
            Margins.Right = 0
            Margins.Bottom = 6
            Caption = 'Etapa'
            TabOrder = 0
            object ComboStage: TComboBox
              Left = 12
              Top = 29
              Width = 244
              Height = 21
              Anchors = [akLeft, akTop, akRight]
              Style = csDropDownList
              TabOrder = 0
            end
          end
          object ButtonStage: TRhemButton
            Left = 0
            Top = 200
            Width = 268
            Height = 36
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 0
            Margins.Right = 8
            Margins.Bottom = 2
            IconName = 'check'
            Caption = 'Mudar etapa'
            TabOrder = 1
            OnClick = ButtonStageClick
          end
          object FieldDiscount: TRhemFormField
            Left = 0
            Top = 300
            Width = 268
            Height = 56
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 0
            Margins.Right = 0
            Margins.Bottom = 6
            Caption = 'Desconto (R$)'
            TabOrder = 2
            object EditDiscount: TEdit
              Left = 12
              Top = 29
              Width = 244
              Height = 21
              Anchors = [akLeft, akTop, akRight]
              MaxLength = 15
              TabOrder = 0
            end
          end
          object FieldDiscountReason: TRhemFormField
            Left = 0
            Top = 400
            Width = 268
            Height = 56
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 0
            Margins.Right = 0
            Margins.Bottom = 6
            Caption = 'Motivo do desconto'
            TabOrder = 3
            object EditDiscountReason: TEdit
              Left = 12
              Top = 29
              Width = 244
              Height = 21
              Anchors = [akLeft, akTop, akRight]
              MaxLength = 140
              TabOrder = 0
            end
          end
          object CheckServiceFee: TCheckBox
            Left = 0
            Top = 500
            Width = 268
            Height = 24
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 4
            Margins.Right = 12
            Margins.Bottom = 4
            Caption = 'Cobrar taxa de servi'#231'o'
            Checked = True
            State = cbChecked
            TabOrder = 4
          end
          object ButtonCloseOrder: TRhemButton
            Left = 0
            Top = 600
            Width = 268
            Height = 36
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 0
            Margins.Right = 8
            Margins.Bottom = 2
            Kind = bkPrimary
            IconName = 'check'
            Caption = 'Fechar conta'
            TabOrder = 5
            OnClick = ButtonCloseOrderClick
          end
          object ButtonReopen: TRhemButton
            Left = 0
            Top = 700
            Width = 268
            Height = 36
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 4
            Margins.Right = 8
            Margins.Bottom = 2
            IconName = 'refresh'
            Caption = 'Reabrir'
            TabOrder = 6
            OnClick = ButtonReopenClick
          end
          object FieldMethod: TRhemFormField
            Left = 0
            Top = 800
            Width = 268
            Height = 56
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 0
            Margins.Right = 0
            Margins.Bottom = 6
            Caption = 'Forma de pagamento'
            TabOrder = 7
            object ComboMethod: TComboBox
              Left = 12
              Top = 29
              Width = 244
              Height = 21
              Anchors = [akLeft, akTop, akRight]
              Style = csDropDownList
              TabOrder = 0
            end
          end
          object FieldPayAmount: TRhemFormField
            Left = 0
            Top = 900
            Width = 268
            Height = 56
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 0
            Margins.Right = 0
            Margins.Bottom = 6
            Caption = 'Valor (R$)'
            TabOrder = 8
            object EditPayAmount: TEdit
              Left = 12
              Top = 29
              Width = 244
              Height = 21
              Anchors = [akLeft, akTop, akRight]
              MaxLength = 15
              TabOrder = 0
            end
          end
          object ButtonPay: TRhemButton
            Left = 0
            Top = 1000
            Width = 268
            Height = 36
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 0
            Margins.Right = 8
            Margins.Bottom = 2
            Kind = bkPrimary
            IconName = 'save'
            Caption = 'Receber'
            TabOrder = 9
            OnClick = ButtonPayClick
          end
          object SplitRow: TRhemCard
            Left = 0
            Top = 1100
            Width = 268
            Height = 58
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 10
            Margins.Right = 0
            Margins.Bottom = 4
            Padding.Left = 0
            Padding.Top = 0
            Padding.Right = 0
            Padding.Bottom = 0
            Variant = cvTransparent
            TabOrder = 20
            object FieldParts: TRhemFormField
              Left = 0
              Top = 0
              Width = 110
              Height = 58
              Align = alLeft
              Caption = 'Dividir em'
              TabOrder = 0
              object EditParts: TEdit
                Left = 12
                Top = 29
                Width = 86
                Height = 21
                Anchors = [akLeft, akTop, akRight]
                MaxLength = 2
                NumbersOnly = True
                TabOrder = 0
                Text = '2'
              end
            end
            object ButtonSplit: TRhemButton
              Left = 118
              Top = 20
              Width = 150
              Height = 36
              Align = alClient
              AlignWithMargins = True
              Margins.Left = 8
              Margins.Top = 20
              Margins.Right = 8
              Margins.Bottom = 2
              IconName = 'users'
              Caption = 'Dividir'
              Hint = 'Divide o que falta pagar em partes iguais e preenche o valor da primeira'
              ShowHint = True
              TabOrder = 1
              OnClick = ButtonSplitClick
            end
          end
          object ButtonItemsValue: TRhemButton
            Left = 0
            Top = 1200
            Width = 268
            Height = 36
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 0
            Margins.Right = 8
            Margins.Bottom = 4
            IconName = 'list'
            Caption = 'Valor dos itens marcados'
            Hint = 'Marque itens na lista: o pagamento seguinte quita esses itens (taxas e desconto proporcionais)'
            ShowHint = True
            TabOrder = 21
            OnClick = ButtonItemsValueClick
          end
          object LabelSplit: TLabel
            Left = 0
            Top = 1300
            Width = 268
            Height = 15
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 0
            Margins.Right = 8
            Margins.Bottom = 8
            WordWrap = True
          end
          object PrintRow: TRhemCard
            Left = 0
            Top = 1400
            Width = 268
            Height = 40
            Align = alTop
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 4
            Margins.Right = 8
            Margins.Bottom = 4
            Padding.Left = 0
            Padding.Top = 0
            Padding.Right = 0
            Padding.Bottom = 0
            Variant = cvTransparent
            TabOrder = 22
            object ButtonPrintBill: TRhemButton
              Left = 0
              Top = 0
              Width = 126
              Height = 36
              Align = alLeft
              Kind = bkGhost
              IconName = 'printer'
              Caption = 'Pr'#233'-conta'
              Hint = 'Coloca a pr'#233'-conta na fila de impress'#227'o'
              ShowHint = True
              TabOrder = 0
              OnClick = ButtonPrintBillClick
            end
            object ButtonPrintReceipt: TRhemButton
              Left = 134
              Top = 0
              Width = 126
              Height = 36
              Align = alClient
              AlignWithMargins = True
              Margins.Left = 8
              Margins.Top = 0
              Margins.Right = 0
              Margins.Bottom = 0
              Kind = bkGhost
              IconName = 'printer'
              Caption = 'Comprovante'
              Hint = 'Coloca o comprovante de pagamento na fila de impress'#227'o'
              ShowHint = True
              TabOrder = 1
              OnClick = ButtonPrintReceiptClick
            end
          end
          object ButtonCancelOrder: TRhemButton
            Left = 0
            Top = 1500
            Width = 268
            Height = 36
            Align = alBottom
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 4
            Margins.Right = 8
            Margins.Bottom = 2
            Kind = bkDangerGhost
            IconName = 'x'
            Caption = 'Cancelar pedido'
            TabOrder = 10
            OnClick = ButtonCancelOrderClick
          end
        end
      end
      object MainCard: TRhemCard
        Left = 0
        Top = 0
        Width = 756
        Height = 500
        Align = alClient
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        TabOrder = 0
        object InfoCard: TRhemCard
          Left = 0
          Top = 0
          Width = 756
          Height = 96
          Align = alTop
          Padding.Left = 20
          Padding.Top = 16
          Padding.Right = 20
          Padding.Bottom = 8
          Title = 'Pedido'
          TabOrder = 0
        end
        object ItemsRow: TRhemCard
          Left = 0
          Top = 96
          Width = 756
          Height = 64
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 8
          Margins.Right = 0
          Margins.Bottom = 0
          Padding.Left = 0
          Padding.Top = 0
          Padding.Right = 0
          Padding.Bottom = 0
          Variant = cvTransparent
          TabOrder = 1
          object FieldProduct: TRhemFormField
            Left = 0
            Top = 0
            Width = 330
            Height = 56
            Align = alLeft
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 0
            Margins.Right = 12
            Margins.Bottom = 0
            Caption = 'Produto'
            TabOrder = 0
            object ComboProduct: TComboBox
              Left = 12
              Top = 29
              Width = 306
              Height = 21
              Anchors = [akLeft, akTop, akRight]
              Style = csDropDownList
              TabOrder = 0
              OnChange = ComboProductChange
            end
          end
          object FieldQuantity: TRhemFormField
            Left = 0
            Top = 0
            Width = 70
            Height = 56
            Align = alLeft
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 0
            Margins.Right = 12
            Margins.Bottom = 0
            Caption = 'Qtde.'
            TabOrder = 1
            object EditQuantity: TEdit
              Left = 12
              Top = 29
              Width = 46
              Height = 21
              Anchors = [akLeft, akTop, akRight]
              Text = '1'
              MaxLength = 4
              TabOrder = 0
            end
          end
          object ButtonAddItem: TRhemButton
            Left = 0
            Top = 0
            Width = 100
            Height = 36
            Align = alLeft
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 18
            Margins.Right = 8
            Margins.Bottom = 2
            Kind = bkPrimary
            IconName = 'plus'
            Caption = 'Lan'#231'ar'
            TabOrder = 2
            OnClick = ButtonAddItemClick
          end
        end
        object ItemsActions: TPanel
          Left = 0
          Top = 160
          Width = 756
          Height = 44
          Align = alTop
          BevelOuter = bvNone
          ParentBackground = False
          StyleElements = [seFont, seBorder]
          TabOrder = 2
          object ButtonCancelItem: TRhemButton
            Left = 0
            Top = 0
            Width = 130
            Height = 36
            Align = alLeft
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 4
            Margins.Right = 8
            Margins.Bottom = 2
            Kind = bkDangerGhost
            IconName = 'x'
            Caption = 'Cancelar item'
            TabOrder = 3
            OnClick = ButtonCancelItemClick
          end
          object ButtonSend: TRhemButton
            Left = 0
            Top = 0
            Width = 100
            Height = 36
            Align = alLeft
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 4
            Margins.Right = 8
            Margins.Bottom = 2
            IconName = 'download'
            Caption = 'Enviar'
            Hint = 'Enviar os itens pendentes '#224' produ'#231#227'o'
            ShowHint = True
            TabOrder = 4
            OnClick = ButtonSendClick
          end
        end
        object OptionsCard: TRhemCard
          Left = 0
          Top = 204
          Width = 756
          Height = 230
          Align = alTop
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 4
          Margins.Right = 0
          Margins.Bottom = 0
          Padding.Left = 1
          Padding.Top = 0
          Padding.Right = 1
          Padding.Bottom = 1
          TabOrder = 3
          Visible = False
          object OptionsHeader: TRhemCard
            Left = 1
            Top = 0
            Width = 754
            Height = 52
            Align = alTop
            Padding.Left = 16
            Padding.Top = 8
            Padding.Right = 12
            Padding.Bottom = 8
            Title = 'Personalizar'
            TitleIcon = 'tag'
            TitleInline = True
            Variant = cvTransparent
            TabOrder = 0
            object ButtonOptionMore: TRhemButton
              Left = 632
              Top = 8
              Width = 110
              Height = 36
              Align = alRight
              Kind = bkPrimary
              IconName = 'plus'
              Caption = 'Adicionar'
              Hint = 'Soma uma unidade na escolha selecionada (ou duplo clique)'
              ShowHint = True
              TabOrder = 1
              OnClick = ButtonOptionMoreClick
            end
            object ButtonOptionLess: TRhemButton
              Left = 514
              Top = 8
              Width = 110
              Height = 36
              Align = alRight
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 0
              Margins.Right = 8
              Margins.Bottom = 0
              IconName = 'minus'
              Caption = 'Retirar'
              Hint = 'Tira uma unidade da escolha selecionada'
              ShowHint = True
              TabOrder = 0
              OnClick = ButtonOptionLessClick
            end
          end
          object GridOptions: TRhemDataGrid
            Left = 1
            Top = 52
            Width = 754
            Height = 177
            Align = alClient
            Header.AutoSizeIndex = 0
            Header.Height = 36
            Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
            Dense = True
            MultiSelect = False
            EmptyTitle = 'Sem perguntas'
            EmptyDescription = 'Este produto n'#227'o tem complementos.'
            TabOrder = 1
            OnRowActivate = GridOptionsRowActivate
            Header.Columns = <
              item
                Position = 0
                Text = 'Pergunta'
                Width = 280
                FieldName = 'question'
                SecondaryField = 'limits'
                Kind = ckTwoLine
                Sortable = False
              end
              item
                Position = 1
                Text = 'Escolha'
                Width = 200
                FieldName = 'description'
                Sortable = False
              end
              item
                Alignment = taRightJustify
                Position = 2
                Text = 'Adicional'
                Width = 140
                FieldName = 'price_label'
                Sortable = False
              end
              item
                Alignment = taRightJustify
                Position = 3
                Text = 'Qtde.'
                Width = 80
                FieldName = 'quantity'
                Kind = ckNumber
                Sortable = False
              end>
          end
        end
        object GridItems: TRhemDataGrid
          Left = 0
          Top = 176
          Width = 756
          Height = 324
          Align = alClient
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 8
          Margins.Right = 0
          Margins.Bottom = 0
          Header.AutoSizeIndex = 2
          Header.Height = 42
          Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
          MultiSelect = True
          EmptyTitle = 'Nenhum item'
          EmptyDescription = 'Escolha o produto e clique em Lan'#231'ar.'
          TabOrder = 2
          Header.Columns = <
            item
              Position = 0
              Width = 44
              Kind = ckSelect
            end
            item
              Alignment = taRightJustify
              Position = 1
              Text = '#'
              Width = 50
              FieldName = 'line'
              Kind = ckNumber
            end
            item
              Position = 2
              Text = 'Produto'
              Width = 260
              FieldName = 'description'
            end
            item
              Alignment = taRightJustify
              Position = 3
              Text = 'Qtde.'
              Width = 70
              FieldName = 'quantity'
              Kind = ckNumber
            end
            item
              Alignment = taRightJustify
              Position = 4
              Text = 'Unit.'
              Width = 100
              FieldName = 'unit_price_cents'
              Kind = ckMoney
            end
            item
              Alignment = taRightJustify
              Position = 5
              Text = 'Total'
              Width = 110
              FieldName = 'total_cents'
              Kind = ckMoney
            end
            item
              Position = 6
              Text = 'Situa'#231#227'o'
              Width = 110
              FieldName = 'status_label'
            end>
        end
      end
    end
  end
end
