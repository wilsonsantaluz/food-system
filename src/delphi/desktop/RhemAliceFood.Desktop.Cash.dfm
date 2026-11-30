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
      Description = 'Seu caixa na filial selecionada: abertura, suprimento, sangria e fechamento cego.'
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
        Description = 'Aberto em (UTC)'
        TitleStyle = tsMetric
        TabOrder = 2
      end
    end
    object OpenCard: TRhemCard
      Left = 24
      Top = 172
      Width = 1072
      Height = 120
      Align = alTop
      Padding.Left = 20
      Padding.Top = 48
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
      object SideCard: TRhemCard
        Left = 0
        Top = 0
        Width = 380
        Height = 432
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 16
        Margins.Bottom = 0
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        TabOrder = 0
        object MovementCard: TRhemCard
          Left = 0
          Top = 0
          Width = 380
          Height = 230
          Align = alTop
          Padding.Left = 20
          Padding.Top = 48
          Padding.Right = 20
          Padding.Bottom = 12
          Title = 'Suprimento e sangria'
          TabOrder = 0
          object FieldKind: TRhemFormField
            Left = 20
            Top = 48
            Width = 340
            Height = 56
            Align = alTop
            Caption = 'Tipo'
            TabOrder = 0
            object ComboKind: TComboBox
              Left = 12
              Top = 29
              Width = 316
              Height = 21
              Style = csDropDownList
              ItemIndex = 0
              TabOrder = 0
              Text = 'Suprimento (entrada)'
              Items.Strings = (
                'Suprimento (entrada)'
                'Sangria (retirada)')
            end
          end
          object FieldAmount: TRhemFormField
            Left = 20
            Top = 104
            Width = 340
            Height = 56
            Align = alTop
            Caption = 'Valor (R$)'
            Required = True
            TabOrder = 1
            object EditAmount: TEdit
              Left = 12
              Top = 29
              Width = 316
              Height = 21
              MaxLength = 15
              TabOrder = 0
            end
          end
          object FieldReason: TRhemFormField
            Left = 20
            Top = 160
            Width = 240
            Height = 56
            Align = alClient
            Caption = 'Motivo'
            Required = True
            TabOrder = 2
            object EditReason: TEdit
              Left = 12
              Top = 29
              Width = 216
              Height = 21
              MaxLength = 140
              TabOrder = 0
            end
          end
          object ButtonMovement: TRhemButton
            Left = 268
            Top = 178
            Width = 92
            Height = 36
            Align = alRight
            AlignWithMargins = True
            Margins.Left = 8
            Margins.Top = 18
            Margins.Right = 0
            Margins.Bottom = 2
            Kind = bkPrimary
            IconName = 'save'
            Caption = 'Lan'#231'ar'
            TabOrder = 3
            OnClick = ButtonMovementClick
          end
        end
        object CloseCard: TRhemCard
          Left = 0
          Top = 246
          Width = 380
          Height = 186
          Align = alClient
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 16
          Margins.Right = 0
          Margins.Bottom = 0
          Padding.Left = 20
          Padding.Top = 64
          Padding.Right = 20
          Padding.Bottom = 12
          Title = 'Fechamento cego'
          Description = 'Conte cada forma. O esperado aparece depois de fechar.'
          TabOrder = 1
          object GridCount: TStringGrid
            Left = 20
            Top = 64
            Width = 340
            Height = 2
            Align = alClient
            ColCount = 2
            DefaultColWidth = 165
            FixedCols = 1
            RowCount = 2
            Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goEditing, goAlwaysShowEditor, goTabs]
            TabOrder = 0
          end
          object FieldClosingNote: TRhemFormField
            Left = 20
            Top = 66
            Width = 340
            Height = 56
            Align = alBottom
            Caption = 'Observa'#231#227'o do fechamento'
            TabOrder = 1
            object EditClosingNote: TEdit
              Left = 12
              Top = 29
              Width = 316
              Height = 21
              MaxLength = 140
              TabOrder = 0
            end
          end
          object ButtonClose: TRhemButton
            Left = 20
            Top = 130
            Width = 340
            Height = 36
            Align = alBottom
            AlignWithMargins = True
            Margins.Left = 0
            Margins.Top = 8
            Margins.Right = 0
            Margins.Bottom = 0
            Kind = bkDanger
            IconName = 'check'
            Caption = 'Fechar caixa'
            TabOrder = 2
            OnClick = ButtonCloseClick
          end
        end
      end
      object ListCard: TRhemCard
        Left = 396
        Top = 0
        Width = 676
        Height = 432
        Align = alClient
        Padding.Left = 1
        Padding.Top = 48
        Padding.Right = 1
        Padding.Bottom = 1
        Title = 'Suprimentos e sangrias'
        TabOrder = 1
        object GridMovements: TRhemDataGrid
          Left = 1
          Top = 48
          Width = 674
          Height = 383
          Align = alClient
          Header.AutoSizeIndex = 0
          Header.Height = 42
          Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
          MultiSelect = False
          EmptyTitle = 'Nenhum movimento'
          EmptyDescription = 'Suprimentos e sangrias deste caixa aparecem aqui.'
          TabOrder = 0
          Header.Columns = <
            item
              Position = 0
              Text = 'Tipo'
              Width = 120
              FieldName = 'kind_label'
            end
            item
              Alignment = taRightJustify
              Position = 1
              Text = 'Valor'
              Width = 120
              FieldName = 'amount_cents'
              Kind = ckMoney
            end
            item
              Position = 2
              Text = 'Motivo'
              Width = 240
              FieldName = 'reason'
            end
            item
              Position = 3
              Text = 'Quando'
              Width = 160
              FieldName = 'created_at'
              Kind = ckDateTime
            end>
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
