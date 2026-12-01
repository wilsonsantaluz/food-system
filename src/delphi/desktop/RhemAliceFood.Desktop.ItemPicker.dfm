object ItemPickerForm: TItemPickerForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Lan'#231'ar item'
  ClientHeight = 600
  ClientWidth = 1040
  Color = clBtnFace
  Constraints.MinHeight = 480
  Constraints.MinWidth = 820
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poMainFormCenter
  ShowHint = True
  OnKeyDown = FormKeyDown
  OnShow = FormShow
  TextHeight = 17
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 1040
    Height = 600
    Align = alClient
    Padding.Left = 20
    Padding.Top = 12
    Padding.Right = 20
    Padding.Bottom = 12
    Variant = cvPage
    TabOrder = 0
    object HeaderCard: TRhemCard
      Left = 20
      Top = 12
      Width = 1000
      Height = 56
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Title = 'Lan'#231'ar item'
      Description = 'Digite para pesquisar; seta para baixo vai para a lista; Enter ou F11 lan'#231'a; Esc fecha.'
      Variant = cvTransparent
      TabOrder = 0
    end
    object SearchRow: TRhemCard
      Left = 20
      Top = 68
      Width = 1000
      Height = 62
      Align = alTop
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvTransparent
      TabOrder = 1
      object SearchProducts: TRhemSearchBox
        Left = 0
        Top = 22
        Width = 860
        Height = 36
        Align = alClient
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 22
        Margins.Right = 12
        Margins.Bottom = 4
        TextHint = 'Pesquisar por c'#243'digo, nome ou categoria...'
        SearchDelay = 150
        TabOrder = 0
      end
      object FieldQuantity: TRhemFormField
        Left = 872
        Top = 0
        Width = 128
        Height = 58
        Align = alRight
        Caption = 'Quantidade'
        TabOrder = 1
        object EditQuantity: TEdit
          Left = 12
          Top = 31
          Width = 104
          Height = 21
          NumbersOnly = True
          TabOrder = 0
          Text = '1'
        end
      end
    end
    object TabsCategory: TRhemTabBar
      Left = 20
      Top = 130
      Width = 1000
      Height = 40
      Align = alTop
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 4
      Margins.Right = 0
      Margins.Bottom = 0
      TabOrder = 5
      OnChange = TabsCategoryChange
    end
    object ProductsCard: TRhemCard
      Left = 20
      Top = 178
      Width = 560
      Height = 394
      Align = alClient
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 8
      Margins.Right = 0
      Margins.Bottom = 8
      Padding.Left = 1
      Padding.Top = 1
      Padding.Right = 1
      Padding.Bottom = 1
      TabOrder = 2
      object GridProducts: TRhemDataGrid
        Left = 1
        Top = 1
        Width = 558
        Height = 392
        Align = alClient
        Header.AutoSizeIndex = 1
        Header.Height = 40
        Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
        KeyField = 'product_id'
        SearchBox = SearchProducts
        Dense = True
        EmptyTitle = 'Nenhum produto'
        EmptyDescription = 'Nada no card'#225'pio deste canal com este texto.'
        TabOrder = 0
        OnRowActivate = GridProductsRowActivate
        OnSelectionChanged = GridProductsSelectionChanged
        Header.Columns = <
          item
            Position = 0
            Text = 'C'#243'digo'
            Width = 90
            FieldName = 'code'
          end
          item
            Position = 1
            Text = 'Produto'
            Width = 220
            FieldName = 'description'
          end
          item
            Position = 2
            Text = 'Categoria'
            Width = 130
            FieldName = 'category'
          end
          item
            Alignment = taRightJustify
            Position = 3
            Text = 'Pre'#231'o'
            Width = 100
            FieldName = 'amount_cents'
            Kind = ckMoney
          end>
      end
    end
    object OptionsCard: TRhemCard
      Left = 592
      Top = 138
      Width = 428
      Height = 394
      Align = alRight
      AlignWithMargins = True
      Margins.Left = 12
      Margins.Top = 8
      Margins.Right = 0
      Margins.Bottom = 8
      Padding.Left = 1
      Padding.Top = 0
      Padding.Right = 1
      Padding.Bottom = 1
      TabOrder = 3
      Visible = False
      object OptionsHeader: TRhemCard
        Left = 1
        Top = 0
        Width = 426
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
          Left = 304
          Top = 8
          Width = 110
          Height = 36
          Align = alRight
          Kind = bkPrimary
          IconName = 'plus'
          Caption = 'Adicionar'
          Hint = 'Soma uma unidade na escolha selecionada (tecla +, Enter ou duplo clique)'
          TabOrder = 1
          OnClick = ButtonOptionMoreClick
        end
        object ButtonOptionLess: TRhemButton
          Left = 186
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
          Hint = 'Tira uma unidade da escolha selecionada (tecla -)'
          TabOrder = 0
          OnClick = ButtonOptionLessClick
        end
      end
      object GridOptions: TRhemDataGrid
        Left = 1
        Top = 52
        Width = 426
        Height = 341
        Align = alClient
        Header.AutoSizeIndex = 0
        Header.Height = 36
        Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
        Dense = True
        EmptyTitle = 'Sem perguntas'
        EmptyDescription = 'Este produto n'#227'o tem complementos.'
        TabOrder = 1
        OnRowActivate = GridOptionsRowActivate
        Header.Columns = <
          item
            Position = 0
            Text = 'Pergunta / escolha'
            Width = 200
            FieldName = 'description'
            SecondaryField = 'question'
            Kind = ckTwoLine
            Sortable = False
          end
          item
            Alignment = taRightJustify
            Position = 1
            Text = 'Adicional'
            Width = 110
            FieldName = 'price_label'
            Sortable = False
          end
          item
            Alignment = taRightJustify
            Position = 2
            Text = 'Qtde.'
            Width = 70
            FieldName = 'quantity'
            Kind = ckNumber
            Sortable = False
          end>
      end
    end
    object FooterCard: TRhemCard
      Left = 20
      Top = 540
      Width = 1000
      Height = 48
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
        Width = 700
        Height = 48
        Align = alClient
        AutoSize = False
        Layout = tlCenter
        WordWrap = True
      end
      object ButtonClose: TRhemButton
        Left = 740
        Top = 6
        Width = 112
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 8
        Margins.Top = 6
        Margins.Right = 8
        Margins.Bottom = 6
        Kind = bkGhost
        IconName = 'x'
        Caption = 'Fechar'
        Hint = 'Fechar e voltar ao pedido (Esc)'
        ModalResult = 2
        TabOrder = 1
      end
      object ButtonAdd: TRhemButton
        Left = 860
        Top = 6
        Width = 140
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 6
        Margins.Right = 0
        Margins.Bottom = 6
        Kind = bkPrimary
        IconName = 'plus'
        Caption = 'Lan'#231'ar (F11)'
        Hint = 'Lan'#231'ar o produto escolhido no pedido'
        TabOrder = 0
        OnClick = ButtonAddClick
      end
    end
  end
end
