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
      Left = 24
      Top = 16
      Width = 1072
      Height = 64
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 8
      Title = 'Pedidos'
      Description = 'Pedidos em andamento da filial, um por aba. F2 novo, F3 lan'#231'ar item, F4 enviar, F9 receber.'
      Variant = cvTransparent
      TitleStyle = tsPage
      TitleInline = True
      TabOrder = 0
      object ButtonRefresh: TRhemButton
        Left = 1036
        Top = 10
        Width = 36
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 10
        Margins.Right = 0
        Margins.Bottom = 10
        IconName = 'refresh'
        IconOnly = True
        Caption = 'Atualizar'
        Hint = 'Recarregar os pedidos'
        TabOrder = 1
        OnClick = ButtonRefreshClick
      end
      object ButtonNew: TRhemButton
        Left = 860
        Top = 10
        Width = 168
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 10
        Margins.Right = 8
        Margins.Bottom = 10
        Kind = bkPrimary
        IconName = 'plus'
        Caption = 'Novo pedido (F2)'
        Hint = 'Abrir um pedido de sal'#227'o, balc'#227'o, retirada ou entrega'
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
    object FooterBar: TRhemCard
      Left = 24
      Top = 724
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
        Caption = 'Entre no sistema para ver os pedidos.'
        EllipsisPosition = epEndEllipsis
        Layout = tlCenter
      end
    end
    object OrderBody: TRhemCard
      Left = 24
      Top = 118
      Width = 1072
      Height = 606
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
      TabOrder = 2
      object InfoCard: TRhemCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 96
        Align = alTop
        Padding.Left = 20
        Padding.Top = 16
        Padding.Right = 20
        Padding.Bottom = 8
        Title = 'Pedido'
        TabOrder = 0
      end
      object ActionBar: TRhemCard
        Left = 0
        Top = 104
        Width = 1072
        Height = 44
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        Padding.Left = 0
        Padding.Top = 4
        Padding.Right = 0
        Padding.Bottom = 4
        Variant = cvTransparent
        TabOrder = 1
        object ButtonAddItem: TRhemButton
          Left = 0
          Top = 4
          Width = 170
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          Kind = bkPrimary
          IconName = 'search'
          Caption = 'Lan'#231'ar item (F3)'
          Hint = 'Pesquisar no card'#225'pio e lan'#231'ar itens com complementos'
          TabOrder = 0
          OnClick = ButtonAddItemClick
        end
        object ButtonSend: TRhemButton
          Left = 178
          Top = 4
          Width = 190
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          IconName = 'arrow-right'
          Caption = 'Enviar '#224' produ'#231#227'o (F4)'
          Hint = 'Enviar os itens pendentes para a cozinha/bar'
          TabOrder = 1
          OnClick = ButtonSendClick
        end
        object ButtonCancelItem: TRhemButton
          Left = 376
          Top = 4
          Width = 36
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          IconName = 'trash'
          IconOnly = True
          Caption = 'Cancelar item'
          Hint = 'Cancelar o item selecionado na lista'
          TabOrder = 2
          OnClick = ButtonCancelItemClick
        end
        object ButtonPrintBill: TRhemButton
          Left = 420
          Top = 4
          Width = 36
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          IconName = 'printer'
          IconOnly = True
          Caption = 'Pr'#233'-conta'
          Hint = 'Imprimir a pr'#233'-conta'
          TabOrder = 3
          OnClick = ButtonPrintBillClick
        end
        object ButtonPay: TRhemButton
          Left = 912
          Top = 4
          Width = 160
          Height = 36
          Align = alRight
          Kind = bkPrimary
          IconName = 'currency'
          Caption = 'Receber (F9)'
          Hint = 'Taxas, descontos, divis'#227'o e pagamento do pedido'
          TabOrder = 6
          OnClick = ButtonPayClick
        end
        object ButtonCancelOrder: TRhemButton
          Left = 868
          Top = 4
          Width = 36
          Height = 36
          Align = alRight
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          Kind = bkDangerGhost
          IconName = 'ban'
          IconOnly = True
          Caption = 'Cancelar pedido'
          Hint = 'Cancelar o pedido inteiro (pede o motivo)'
          TabOrder = 5
          OnClick = ButtonCancelOrderClick
        end
        object ButtonStage: TRhemButton
          Left = 700
          Top = 4
          Width = 160
          Height = 36
          Align = alRight
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          IconName = 'bolt'
          Caption = 'Avan'#231'ar etapa'
          Hint = 'Passar o pedido para a pr'#243'xima etapa'
          TabOrder = 4
          OnClick = ButtonStageClick
        end
      end
      object GridItems: TRhemDataGrid
        Left = 0
        Top = 156
        Width = 1072
        Height = 450
        Align = alClient
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        Header.AutoSizeIndex = 1
        Header.Height = 42
        Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
        KeyField = 'id'
        EmptyTitle = 'Nenhum item'
        EmptyDescription = 'Clique em Lan'#231'ar item (F3) para pesquisar no card'#225'pio.'
        TabOrder = 2
        Header.Columns = <
          item
            Alignment = taRightJustify
            Position = 0
            Text = '#'
            Width = 50
            FieldName = 'line'
            Kind = ckNumber
          end
          item
            Position = 1
            Text = 'Produto'
            Width = 300
            FieldName = 'description'
          end
          item
            Alignment = taRightJustify
            Position = 2
            Text = 'Qtde.'
            Width = 70
            FieldName = 'quantity'
            Kind = ckNumber
          end
          item
            Alignment = taRightJustify
            Position = 3
            Text = 'Unit.'
            Width = 100
            FieldName = 'unit_price_cents'
            Kind = ckMoney
          end
          item
            Alignment = taRightJustify
            Position = 4
            Text = 'Total'
            Width = 110
            FieldName = 'total_cents'
            Kind = ckMoney
          end
          item
            Position = 5
            Text = 'Situa'#231#227'o'
            Width = 110
            FieldName = 'status_label'
          end
          item
            Position = 6
            Text = 'Origem'
            Width = 90
            FieldName = 'origin_label'
          end>
      end
    end
  end
  object TimerRefresh: TTimer
    Interval = 15000
    OnTimer = TimerRefreshTimer
    Left = 1040
    Top = 24
  end
end
