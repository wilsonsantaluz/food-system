object PaymentForm: TPaymentForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Pagamento'
  ClientHeight = 700
  ClientWidth = 1180
  Color = clBtnFace
  Constraints.MinHeight = 600
  Constraints.MinWidth = 1000
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poMainFormCenter
  ShowHint = True
  OnKeyDown = FormKeyDown
  OnKeyPress = FormKeyPress
  OnShow = FormShow
  TextHeight = 17
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 300
    Height = 40
    Align = alClient
    Padding.Left = 16
    Padding.Top = 12
    Padding.Right = 16
    Padding.Bottom = 12
    Variant = cvPage
    object TopBar: TRhemCard
      Left = 0
      Top = 1000
      Width = 300
      Height = 44
      Align = alTop
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 0
      Margins.Right = 0
      Margins.Bottom = 8
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      object CheckSplit: TCheckBox
        Left = 1000
        Top = 0
        Width = 280
        Height = 36
        Align = alLeft
        Caption = 'Conferir e rachar a conta'
        OnClick = CheckSplitClick
      end
      object ButtonOpenCash: TRhemButton
        Left = 2000
        Top = 0
        Width = 140
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 12
        Margins.Bottom = 0
        Kind = bkPrimary
        IconName = 'currency'
        Caption = 'Abrir caixa'
        Visible = False
        OnClick = ButtonOpenCashClick
      end
      object LabelCash: TLabel
        Left = 3000
        Top = 0
        Width = 180
        Height = 36
        Align = alRight
        AutoSize = False
        Caption = 'Consultando o caixa...'
        Layout = tlCenter
        WordWrap = True
        Alignment = taRightJustify
      end
    end
    object FooterCard: TRhemCard
      Left = 0
      Top = 2000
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
      object ButtonFees: TRhemButton
        Left = 1000
        Top = 0
        Width = 180
        Height = 36
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'tag'
        Caption = 'Taxas e descontos'
        Hint = 'Taxa de servi'#231'o e desconto'
        OnClick = ButtonFeesClick
      end
      object ButtonReceipt: TRhemButton
        Left = 2000
        Top = 0
        Width = 170
        Height = 36
        Align = alLeft
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'printer'
        Caption = 'Imprimir cupom'
        Hint = 'Cupom dos pagamentos na fila de impress'#227'o'
        OnClick = ButtonReceiptClick
      end
      object LabelMessage: TLabel
        Left = 0
        Top = 0
        Width = 200
        Height = 24
        Align = alClient
        AutoSize = False
        Layout = tlCenter
        WordWrap = True
      end
      object ButtonBack: TRhemButton
        Left = 4000
        Top = 0
        Width = 110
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
        Hint = 'Voltar ao pedido (Esc)'
        ModalResult = 2
      end
      object ButtonFinishPrint: TRhemButton
        Left = 5000
        Top = 0
        Width = 200
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 8
        Margins.Bottom = 0
        IconName = 'printer'
        Caption = 'Finalizar e imprimir'
        OnClick = ButtonFinishPrintClick
      end
      object ButtonFinish: TRhemButton
        Left = 6000
        Top = 0
        Width = 180
        Height = 36
        Align = alRight
        Kind = bkPrimary
        IconName = 'check'
        Caption = 'Finalizar pedido'
        OnClick = ButtonFinishClick
      end
    end
    object SplitCard: TRhemCard
      Left = 3000
      Top = 0
      Width = 400
      Height = 40
      Align = alLeft
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 0
      Margins.Right = 12
      Margins.Bottom = 0
      Padding.Left = 1
      Padding.Top = 0
      Padding.Right = 1
      Padding.Bottom = 1
      Title = 'Conferir itens e rachar a conta'
      TitleIcon = 'list'
      object SplitBar: TRhemCard
        Left = 0
        Top = 1000
        Width = 300
        Height = 40
        Align = alTop
        Padding.Left = 12
        Padding.Top = 4
        Padding.Right = 12
        Padding.Bottom = 4
        Variant = cvTransparent
        object EditParts: TEdit
          Left = 1000
          Top = 0
          Width = 48
          Height = 25
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 2
          Margins.Right = 8
          Margins.Bottom = 2
          Hint = 'N'#250'mero de partes'
          NumbersOnly = True
          Text = '2'
        end
        object ButtonSplit: TRhemButton
          Left = 2000
          Top = 0
          Width = 130
          Height = 30
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          Size = bsSmall
          Caption = 'Dividir igual'
          Hint = 'Divide o que falta pagar em partes iguais'
          OnClick = ButtonSplitClick
        end
        object ButtonItemsValue: TRhemButton
          Left = 0
          Top = 0
          Width = 180
          Height = 30
          Align = alClient
          Size = bsSmall
          Caption = 'Pagar itens marcados'
          Hint = 'O pr'#243'ximo pagamento quita os itens marcados'
          OnClick = ButtonItemsValueClick
        end
      end
      object GridItems: TRhemDataGrid
        Left = 0
        Top = 0
        Width = 300
        Height = 200
        Align = alClient
        Header.AutoSizeIndex = 1
        Header.Height = 36
        Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
        KeyField = 'id'
        Dense = True
        MultiSelect = True
        EmptyTitle = 'Sem itens'
        EmptyDescription = ''
        Header.Columns = <
          item
            Position = 0
            Width = 40
            Kind = ckSelect
          end
          item
            Position = 1
            Text = 'Item'
            Width = 170
            FieldName = 'description'
          end
          item
            Alignment = taRightJustify
            Position = 2
            Text = 'Qtde.'
            Width = 56
            FieldName = 'quantity'
            Kind = ckNumber
          end
          item
            Alignment = taRightJustify
            Position = 3
            Text = 'Pagos'
            Width = 56
            FieldName = 'paid_quantity'
            Kind = ckNumber
          end
          item
            Alignment = taRightJustify
            Position = 4
            Text = 'Total'
            Width = 84
            FieldName = 'total_cents'
            Kind = ckMoney
          end>
      end
    end
    object MethodsCard: TRhemCard
      Left = 4000
      Top = 0
      Width = 230
      Height = 40
      Align = alLeft
      Padding.Left = 12
      Padding.Top = 0
      Padding.Right = 12
      Padding.Bottom = 12
      Title = 'Adicionar pagamento'
      object ButtonCash: TRhemButton
        Tag = 0
        Left = 0
        Top = 1000
        Width = 120
        Height = 36
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        IconName = 'currency'
        Caption = 'A - Dinheiro'
        OnClick = ButtonMethodClick
      end
      object ButtonPix: TRhemButton
        Tag = 1
        Left = 0
        Top = 2000
        Width = 120
        Height = 36
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        IconName = 'bolt'
        Caption = 'P - Pix'
        OnClick = ButtonMethodClick
      end
      object ButtonCredit: TRhemButton
        Tag = 2
        Left = 0
        Top = 3000
        Width = 120
        Height = 36
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        IconName = 'ticket'
        Caption = 'C - Cr'#233'dito'
        OnClick = ButtonMethodClick
      end
      object ButtonDebit: TRhemButton
        Tag = 3
        Left = 0
        Top = 4000
        Width = 120
        Height = 36
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        IconName = 'ticket'
        Caption = 'B - D'#233'bito'
        OnClick = ButtonMethodClick
      end
      object ButtonMeal: TRhemButton
        Tag = 4
        Left = 0
        Top = 5000
        Width = 120
        Height = 36
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        IconName = 'utensils'
        Caption = 'D - V. Refei'#231#227'o'
        OnClick = ButtonMethodClick
      end
      object ButtonOnAccount: TRhemButton
        Tag = 5
        Left = 0
        Top = 6000
        Width = 120
        Height = 36
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        IconName = 'user'
        Caption = 'F - Fiado'
        OnClick = ButtonMethodClick
      end
      object ButtonOther: TRhemButton
        Tag = 6
        Left = 0
        Top = 7000
        Width = 120
        Height = 36
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 0
        Margins.Right = 0
        Margins.Bottom = 8
        IconName = 'more-vertical'
        Caption = 'O - Outros'
        OnClick = ButtonMethodClick
      end
      object ButtonTerminal: TRhemButton
        Left = 0
        Top = 8000
        Width = 120
        Height = 36
        Align = alTop
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        Kind = bkGhost
        IconName = 'ticket'
        Caption = 'M - Maquininha'
        Hint = 'Cobran'#231'as deste pedido na maquininha'
        Visible = False
        OnClick = ButtonTerminalClick
      end
    end
    object RightArea: TRhemCard
      Left = 0
      Top = 0
      Width = 300
      Height = 40
      Align = alClient
      AlignWithMargins = True
      Margins.Left = 12
      Margins.Top = 0
      Margins.Right = 0
      Margins.Bottom = 0
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      object SummaryCard: TRhemCard
        Left = 0
        Top = 1000
        Width = 300
        Height = 250
        Align = alTop
        Padding.Left = 1
        Padding.Top = 0
        Padding.Right = 1
        Padding.Bottom = 1
        Title = 'A pagar / resumo dos totais'
        TitleIcon = 'revenue'
        object GridSummary: TRhemDataGrid
          Left = 0
          Top = 0
          Width = 300
          Height = 200
          Align = alClient
          Header.AutoSizeIndex = 0
          Header.Height = 36
          Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
          Dense = True
          EmptyTitle = ''
          EmptyDescription = ''
          Header.Columns = <
            item
              Position = 0
              Width = 260
              FieldName = 'label'
            end
            item
              Alignment = taRightJustify
              Position = 1
              Text = 'Valor'
              Width = 120
              FieldName = 'value_cents'
              Kind = ckMoney
            end>
        end
      end
      object PaymentsCard: TRhemCard
        Left = 0
        Top = 0
        Width = 300
        Height = 40
        Align = alClient
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 12
        Margins.Right = 0
        Margins.Bottom = 0
        Padding.Left = 1
        Padding.Top = 0
        Padding.Right = 1
        Padding.Bottom = 1
        Title = 'Pagamentos lan'#231'ados (0)'
        TitleIcon = 'check'
        object GridPayments: TRhemDataGrid
          Left = 0
          Top = 0
          Width = 300
          Height = 200
          Align = alClient
          Header.AutoSizeIndex = 0
          Header.Height = 36
          Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
          KeyField = 'id'
          Dense = True
          EmptyTitle = 'Nenhum pagamento'
          EmptyDescription = 'Escolha a forma '#224' esquerda (ou tecle a letra).'
          Header.Columns = <
            item
              Position = 0
              Text = 'Forma'
              Width = 200
              FieldName = 'method_description'
              SecondaryField = 'reference'
              Kind = ckTwoLine
            end
            item
              Alignment = taRightJustify
              Position = 1
              Text = 'Entregue'
              Width = 100
              FieldName = 'amount_cents'
              Kind = ckMoney
            end
            item
              Alignment = taRightJustify
              Position = 2
              Text = 'Pago'
              Width = 100
              FieldName = 'paid_cents'
              Kind = ckMoney
            end
            item
              Alignment = taRightJustify
              Position = 3
              Text = 'Troco'
              Width = 90
              FieldName = 'change_cents'
              Kind = ckMoney
            end>
        end
      end
      object TotalCard: TRhemCard
        Left = 0
        Top = 3000
        Width = 300
        Height = 72
        Align = alBottom
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 12
        Margins.Right = 0
        Margins.Bottom = 0
        Padding.Left = 16
        Padding.Top = 12
        Padding.Right = 16
        Padding.Bottom = 8
        Title = 'Total pago  0,00'
        Description = 'Falta pagar'
        TitleStyle = tsPage
      end
    end
  end
end
