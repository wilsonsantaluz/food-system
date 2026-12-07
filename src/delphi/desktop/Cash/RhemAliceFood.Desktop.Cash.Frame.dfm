object CashFrame: TCashFrame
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
      Title = 'Caixa'
      Description = 'Seu caixa na filial: recebimentos dos pedidos, suprimentos, sangrias, saldo e fechamento.'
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
        Hint = 'Consultar o caixa na API'
        ShowHint = True
        TabOrder = 0
        OnClick = ButtonRefreshClick
      end
    end
    object MetricsRow: TRhemCard
      Left = 24
      Top = 80
      Width = 1072
      Height = 92
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 16
      Variant = cvTransparent
      TabOrder = 1
      object MetricStatus: TRhemCard
        Left = 0
        Top = 0
        Width = 232
        Height = 76
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 16
        Margins.Bottom = 0
        Title = 'Fechado'
        TitleIcon = 'check'
        Description = 'Situa'#231#227'o do caixa'
        TitleStyle = tsMetric
        TabOrder = 0
      end
      object MetricOpening: TRhemCard
        Left = 248
        Top = 0
        Width = 232
        Height = 76
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 16
        Margins.Bottom = 0
        Title = #8212
        TitleIcon = 'currency'
        Description = 'Saldo inicial'
        TitleStyle = tsMetric
        TabOrder = 1
      end
      object MetricOpenedAt: TRhemCard
        Left = 496
        Top = 0
        Width = 300
        Height = 76
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 16
        Margins.Bottom = 0
        Title = #8212
        TitleIcon = 'list'
        Description = 'Aberto em'
        TitleStyle = tsMetric
        TabOrder = 2
      end
    end
    object OpenCard: TRhemCard
      Left = 24
      Top = 172
      Width = 1072
      Height = 150
      Align = alTop
      Padding.Left = 20
      Padding.Top = 16
      Padding.Right = 20
      Padding.Bottom = 12
      Title = 'Abrir caixa'
      Description = 'Conte o dinheiro da gaveta e informe o saldo inicial.'
      TabOrder = 2
      object FieldOpening: TRhemFormField
        Left = 20
        Top = 48
        Width = 220
        Height = 60
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 16
        Margins.Bottom = 0
        Caption = 'Saldo inicial (R$)'
        Required = True
        TabOrder = 0
        object EditOpening: TEdit
          Left = 12
          Top = 31
          Width = 196
          Height = 21
          MaxLength = 15
          TabOrder = 0
          TextHint = '150,00'
        end
      end
      object FieldOpeningNote: TRhemFormField
        Left = 256
        Top = 48
        Width = 420
        Height = 60
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 16
        Margins.Bottom = 0
        Caption = 'Observa'#231#227'o'
        TabOrder = 1
        object EditOpeningNote: TEdit
          Left = 12
          Top = 31
          Width = 396
          Height = 21
          MaxLength = 140
          TabOrder = 0
        end
      end
      object ButtonOpen: TRhemButton
        Left = 692
        Top = 66
        Width = 160
        Height = 36
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 18
        Margins.Right = 0
        Margins.Bottom = 6
        Kind = bkPrimary
        IconName = 'check'
        Caption = 'Abrir caixa'
        TabOrder = 2
        OnClick = ButtonOpenClick
      end
    end
    object ResultCard: TRhemCard
      Left = 24
      Top = 292
      Width = 1072
      Height = 432
      Align = alClient
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 16
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 1
      Padding.Top = 64
      Padding.Right = 1
      Padding.Bottom = 1
      Title = #218'ltimo fechamento'
      TabOrder = 3
      Visible = False
      object GridTotals: TRhemDataGrid
        Left = 1
        Top = 64
        Width = 1070
        Height = 367
        Align = alClient
        Header.AutoSizeIndex = 0
        Header.Height = 42
        Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
        MultiSelect = False
        EmptyTitle = 'Sem totais'
        EmptyDescription = 'Nenhuma forma movimentada neste caixa.'
        TabOrder = 0
        Header.Columns = <
          item
            Position = 0
            Text = 'Forma'
            Width = 260
            FieldName = 'method_description'
          end
          item
            Alignment = taRightJustify
            Position = 1
            Text = 'Esperado'
            Width = 160
            FieldName = 'expected_cents'
            Kind = ckMoney
          end
          item
            Alignment = taRightJustify
            Position = 2
            Text = 'Contado'
            Width = 160
            FieldName = 'counted_cents'
            Kind = ckMoney
          end
          item
            Alignment = taRightJustify
            Position = 3
            Text = 'Diferen'#231'a'
            Width = 160
            FieldName = 'difference_cents'
            Kind = ckMoney
          end>
      end
    end
    object SessionBody: TRhemCard
      Left = 24
      Top = 292
      Width = 1072
      Height = 432
      Align = alClient
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      TabOrder = 4
      Visible = False
      object SummaryCard: TRhemCard
        Left = 900
        Top = 0
        Width = 300
        Height = 432
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 16
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 0
        Padding.Left = 1
        Padding.Top = 0
        Padding.Right = 1
        Padding.Bottom = 12
        Title = 'Resumo'
        TitleIcon = 'revenue'
        TabOrder = 2
        object GridSummary: TRhemDataGrid
          Left = 1
          Top = 48
          Width = 338
          Height = 320
          Align = alClient
          Header.AutoSizeIndex = 0
          Header.Height = 36
          Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
          Dense = True
          EmptyTitle = ''
          EmptyDescription = ''
          TabOrder = 0
          Header.Columns = <
            item
              Position = 0
              Text = ''
              Width = 200
              FieldName = 'label'
            end
            item
              Alignment = taRightJustify
              Position = 1
              Text = 'Valor'
              Width = 110
              FieldName = 'value_cents'
              Kind = ckMoney
            end>
        end
        object ButtonClose: TRhemButton
          Left = 13
          Top = 430
          Width = 314
          Height = 36
          Align = alBottom
          AlignWithMargins = True
          Margins.Left = 12
          Margins.Top = 8
          Margins.Right = 12
          Margins.Bottom = 0
          Kind = bkDanger
          IconName = 'check'
          Caption = 'Fechar caixa'
          Hint = 'Conte cada forma; o sistema mostra a diferen'#231'a'
          TabOrder = 2
          OnClick = ButtonCloseClick
        end
        object ButtonPrintSummary: TRhemButton
          Left = 13
          Top = 380
          Width = 314
          Height = 36
          Align = alBottom
          AlignWithMargins = True
          Margins.Left = 12
          Margins.Top = 8
          Margins.Right = 12
          Margins.Bottom = 0
          IconName = 'printer'
          Caption = 'Imprimir resumo'
          Hint = 'Imprime o resumo do caixa na impressora do caixa desta esta'#231#227'o'
          TabOrder = 1
          OnClick = ButtonPrintSummaryClick
        end
      end
      object ListCard: TRhemCard
        Left = 396
        Top = 0
        Width = 500
        Height = 432
        Align = alClient
        Padding.Left = 1
        Padding.Top = 0
        Padding.Right = 1
        Padding.Bottom = 1
        Title = 'Movimenta'#231#227'o'
        TitleIcon = 'list'
        TabOrder = 1
        object GridMovements: TRhemDataGrid
          Left = 1
          Top = 48
          Width = 498
          Height = 383
          Align = alClient
          Header.AutoSizeIndex = 1
          Header.Height = 42
          Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
          MultiSelect = False
          EmptyTitle = 'Nenhum movimento'
          EmptyDescription = 'Recebimentos de pedidos, suprimentos e sangrias deste caixa aparecem aqui.'
          TabOrder = 0
          Header.Columns = <
            item
              Position = 0
              Text = 'Data / hora'
              Width = 112
              FieldName = 'created_local'
            end
            item
              Position = 1
              Text = 'Descri'#231#227'o'
              Width = 220
              FieldName = 'description'
            end
            item
              Alignment = taRightJustify
              Position = 2
              Text = 'Entrada'
              Width = 86
              FieldName = 'in_cents'
              Kind = ckMoney
            end
            item
              Alignment = taRightJustify
              Position = 3
              Text = 'Sa'#237'da'
              Width = 86
              FieldName = 'out_cents'
              Kind = ckMoney
            end
            item
              Position = 4
              Text = 'Forma'
              Width = 90
              FieldName = 'method_description'
            end>
        end
        object ButtonNewMovement: TRhemButton
          Left = 13
          Top = 380
          Width = 200
          Height = 36
          Align = alBottom
          AlignWithMargins = True
          Margins.Left = 12
          Margins.Top = 8
          Margins.Right = 12
          Margins.Bottom = 12
          IconName = 'plus'
          Caption = 'Novo lan'#231'amento (suprimento ou sangria)'
          Hint = 'Entrada ou retirada de dinheiro do caixa, com motivo'
          TabOrder = 1
          OnClick = ButtonMovementClick
        end
      end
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
      TabOrder = 5
      object LabelMessage: TLabel
        Left = 0
        Top = 0
        Width = 1072
        Height = 28
        Align = alClient
        AutoSize = False
        Caption = 'Entre no sistema para usar o caixa.'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -11
        Font.Name = 'Segoe UI'
        Font.Style = []
        ParentFont = False
        EllipsisPosition = epEndEllipsis
        Layout = tlCenter
      end
    end
  end
end
