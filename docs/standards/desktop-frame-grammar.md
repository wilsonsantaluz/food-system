# Gramática de tela Desktop Rhema (normativo)

Toda tela nova do administrativo parte de **um dos três arquétipos** abaixo. Copie o esqueleto,
renomeie a unidade e a classe, preencha os campos de negócio. Não invente composição: composição
diferente é mudança de padrão e exige aprovação e atualização deste documento.

Referências vivas (para conferência pontual, nunca para leitura integral):
consulta CRUD `src/delphi/desktop/RhemAliceFood.Desktop.Customers.dfm`; abas
`...Catalog.dfm`/`...Organization.dfm`; modal `...Pin.dfm`.

`scripts\new-screen.ps1 -Kind consulta|abas|modal -Name Nome` executa essa cópia: extrai o
esqueleto daqui, gera `.pas` (UTF-8 BOM) + `.dfm` (ASCII), registra a unit em
`src/delphi/RhemAliceFood.Desktop.dpr` e roda o lint no arquivo gerado. É o passo zero da tela
nova; o preenchimento de negócio continua manual.

## Regras gerais

1. Tela administrativa é `TFrame` hospedado no shell; modal operacional é `TForm` (`bsDialog`,
   `poMainFormCenter`). A raiz nunca recebe controles soltos: tudo fica dentro de `TRhemCard`.
2. `PageBody: TRhemCard` é o primeiro filho da raiz: `Align = alClient`, `Variant = cvPage`,
   `Padding` 24/16/24/8 (modal: 16/16/16/16).
3. Cards internos: `HeaderCard`, `ListArea`, `Toolbar`, `FooterBar`, `Editor`, `EditorActions` e
   colunas usam `Variant = cvTransparent` ou `cvSubtle`; o card de conteúdo usa `cvPage`/`cvCard`.
   `TCardPanel`/`TCard` são permitidos apenas como alternador de abas (nunca como painel solto).
4. Nenhum `TPanel`, `TGroupBox`, `TStringGrid`, `TDBGrid`, `TPageControl`, `TToolBar`,
   `TActionList` (o lint reprova).
5. Fonte e cor não se fixam em componentes internos (`Font.*`, `Color`, `StyleName`): vêm do tema.
   `TLabel` existente no legado mantém fonte própria por compatibilidade; tela nova usa o tema.
6. Ações ficam em um `TRhemCard` com `Align = alBottom`. Salvar é `bkPrimary` e `IconName = 'save'`;
   Cancelar é `bkSecondary`, `IconName = 'x'` e `Margins.Right = 12` (separação de 12 px). Excluir
   é `bkDangerGhost`, nunca `bkPrimary`. Não use `TAction`/`TActionList`.
7. Nomes únicos e prefixados pela entidade (`Customer`, `Product`, `MetricsRow`…). Em telas com
   abas, cada aba repete o padrão com seu prefixo (`GridProduct`, `ProductEditor`,
   `ButtonProductSave`).
8. O código do frame implementa o ciclo de vida do CRUD
   (`docs/standards/desktop-crud-lifecycle.md`): consulta com grid maximizado; Novo/Editar
   alternam `Editor.Visible`; Cancelar e Salvar bem-sucedido restauram a consulta; o grid expõe
   `ShowLoading`, `ShowError` e `EmptyTitle`/`EmptyDescription`.
9. Declare o arquétipo na primeira linha da unit: `// Arquétipo: consulta` | `abas` | `modal`.
   Com a declaração presente, `scripts/check-dfm.ps1` confere a estrutura mínima do arquétipo (R6)
   além das regras R1–R5.

## Arquétipo 1 — Consulta CRUD com editor embutido

Uso: todo cadastro administrativo (clientes, usuários, produtos simples). Grid maximizado;
`Editor` cobre a lista quando visível.

```dfm
object XxxFrame: TXxxFrame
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
      Title = 'Xxx'
      Description = 'Descrição curta da finalidade da tela.'
      Variant = cvTransparent
      TitleStyle = tsPage
      TitleInline = True
      TabOrder = 0
      object ButtonHeaderNew: TRhemButton
        Left = 900
        Top = 10
        Width = 172
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 10
        Margins.Right = 0
        Margins.Bottom = 10
        Kind = bkPrimary
        IconName = 'plus'
        Caption = 'Novo xxx'
        Hint = 'Criar um novo registro'
        TabOrder = 0
        OnClick = ButtonHeaderNewClick
      end
    end
    object ListArea: TRhemCard
      Left = 24
      Top = 80
      Width = 1072
      Height = 664
      Align = alClient
      Padding.Left = 0
      Padding.Top = 0
      Padding.Right = 0
      Padding.Bottom = 0
      Variant = cvPage
      TabOrder = 1
      object Toolbar: TRhemCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 60
        Align = alTop
        Padding.Left = 0
        Padding.Top = 12
        Padding.Right = 0
        Padding.Bottom = 12
        Variant = cvTransparent
        TabOrder = 0
        object SearchXxx: TRhemSearchBox
          Left = 0
          Top = 12
          Width = 320
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Top = 0
          Margins.Bottom = 0
          TextHint = 'Pesquisar...'
        end
        object StatusXxx: TRhemTabBar
          Left = 332
          Top = 12
          Width = 210
          Height = 36
          Align = alLeft
          AlignWithMargins = True
          Margins.Left = 12
          Margins.Top = 0
          Margins.Bottom = 0
          Tabs.Strings = (
              'Todos'
              'Ativos'
              'Inativos')
          Style = tsSegmented
        end
        object ButtonDelete: TRhemButton
          Left = 962
          Top = 12
          Width = 110
          Height = 36
          Align = alRight
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 0
          Margins.Bottom = 0
          Kind = bkDangerGhost
          IconName = 'trash'
          Caption = 'Excluir'
          ShowHint = True
          TabOrder = 1
          OnClick = ButtonDeleteClick
        end
        object ButtonRefresh: TRhemButton
          Left = 918
          Top = 12
          Width = 36
          Height = 36
          Align = alRight
          AlignWithMargins = True
          Margins.Left = 0
          Margins.Top = 0
          Margins.Right = 8
          Margins.Bottom = 0
          IconName = 'refresh'
          IconOnly = True
          Caption = 'Atualizar lista'
          ShowHint = True
          TabOrder = 2
          OnClick = ButtonRefreshClick
        end
      end
      object FooterBar: TRhemCard
        Left = 0
        Top = 636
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
          EllipsisPosition = epEndEllipsis
          Layout = tlCenter
        end
      end
      object PagerXxx: TRhemPagination
        Left = 0
        Top = 588
        Width = 1072
        Height = 48
        Align = alBottom
      end
      object GridXxx: TRhemDataGrid
        Left = 0
        Top = 60
        Width = 1072
        Height = 528
        Align = alClient
        Header.AutoSizeIndex = 0
        Header.Height = 42
        Header.Options = [hoAutoResize, hoColumnResize, hoDblClickResize, hoHotTrack, hoOwnerDraw, hoVisible]
        SearchBox = SearchXxx
        StatusTabs = StatusXxx
        Pagination = PagerXxx
        KeyField = 'id'
        StatusField = 'active'
        EmptyTitle = 'Nenhum registro cadastrado'
        EmptyDescription = 'Crie o primeiro registro ou ajuste a pesquisa.'
        TabOrder = 2
        OnRowActivate = GridRowActivate
        Header.Columns = <
          item
            Position = 0
            Text = 'Nome'
            Width = 280
            FieldName = 'name'
            MinWidth = 160
          end
          item
            Position = 1
            Text = 'Situação'
            Width = 110
            FieldName = 'active'
            Kind = ckStatus
          end>
      end
    end
    object Editor: TRhemCard
      Left = 24
      Top = 80
      Width = 1072
      Height = 664
      Align = alClient
      Padding.Left = 20
      Padding.Top = 20
      Padding.Right = 20
      Padding.Bottom = 16
      Title = 'Novo xxx'
      Description = 'Preencha os dados e clique em Salvar.'
      Variant = cvCard
      Visible = False
      TabOrder = 2
      object EditorActions: TRhemCard
        Left = 20
        Top = 580
        Width = 1032
        Height = 48
        Align = alBottom
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        Padding.Left = 4
        Padding.Top = 4
        Padding.Right = 4
        Padding.Bottom = 4
        Variant = cvSubtle
        TabOrder = 10
        object ButtonSave: TRhemButton
          Left = 900
          Top = 4
          Width = 132
          Height = 40
          Align = alRight
          Kind = bkPrimary
          IconName = 'save'
          Caption = 'Salvar'
          Enabled = False
          ShowHint = True
          TabOrder = 1
          OnClick = ButtonSaveClick
        end
        object ButtonCancel: TRhemButton
          Left = 760
          Top = 4
          Width = 132
          Height = 40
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
          ShowHint = True
          TabOrder = 0
          OnClick = ButtonCancelClick
        end
        object LabelEditorMessage: TLabel
          Left = 0
          Top = 4
          Width = 740
          Height = 40
          Align = alClient
          AutoSize = False
          Layout = tlCenter
          WordWrap = True
        end
      end
      object EditorColumns: TRhemCard
        Left = 20
        Top = 84
        Width = 1032
        Height = 488
        Align = alClient
        Padding.Left = 0
        Padding.Top = 0
        Padding.Right = 0
        Padding.Bottom = 0
        Variant = cvTransparent
        TabOrder = 0
        object XxxColumn: TRhemCard
          Left = 0
          Top = 0
          Width = 430
          Height = 461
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
          object XxxCard: TRhemCard
            Left = 0
            Top = 0
            Width = 414
            Height = 321
            Align = alTop
            Padding.Left = 16
            Padding.Top = 0
            Padding.Right = 16
            Padding.Bottom = 12
            Title = 'Dados do xxx'
            Variant = cvSubtle
            TabOrder = 0
            object FieldXxxName: TRhemFormField
              Left = 16
              Top = 32
              Width = 382
              Height = 61
              Align = alTop
              Caption = 'Nome'
              TabOrder = 0
              object EditXxxName: TEdit
                Left = 0
                Top = 25
                Width = 382
                Height = 36
                Align = alTop
                TabOrder = 0
              end
            end
          end
        end
      end
    end
  end
end
```

A lista de campos (`TRhemFormField` + controle) se repete em `XxxColumn`/`XxxCard`, `Align = alTop`,
um card por grupo de dados. Campos longos podem ocupar uma segunda coluna `alClient` com
`Margins.Left = 16`.

## Arquétipo 2 — Cadastro largo com abas

Uso: catálogo e organização (produtos/categorias/unidades; grupos/empresas/filiais/fiscal).
Header + métricas + abas; cada aba tem lista e editor oculto. O editor entra `alRight` e a lista
permanece visível.

```dfm
object XxxFrame: TXxxFrame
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
      Title = 'Xxx'
      Description = 'Descrição curta da finalidade da tela.'
      Variant = cvTransparent
      TitleStyle = tsPage
      TitleInline = True
      TabOrder = 0
      object ButtonHeaderNew: TRhemButton
        Left = 900
        Top = 10
        Width = 172
        Height = 36
        Align = alRight
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 10
        Margins.Right = 0
        Margins.Bottom = 10
        Kind = bkPrimary
        IconName = 'plus'
        Caption = 'Novo xxx'
        TabOrder = 0
        OnClick = ButtonHeaderNewClick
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
      object MetricTotal: TRhemCard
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
        Title = #8212
        TitleIcon = 'catalog'
        Description = 'Registros cadastrados'
        TitleStyle = tsMetric
        TabOrder = 0
      end
    end
    object TabsMain: TRhemTabBar
      Left = 24
      Top = 192
      Width = 1072
      Height = 44
      Align = alTop
      TabIcons.Strings = (
          'catalog'
          'tag')
      CardPanel = CardPanelMain
      TabOrder = 2
      OnChange = TabsMainChange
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
      TabOrder = 4
      object LabelMessage: TLabel
        Left = 0
        Top = 0
        Width = 1072
        Height = 28
        Align = alClient
        AutoSize = False
        EllipsisPosition = epEndEllipsis
        Layout = tlCenter
      end
    end
    object CardPanelMain: TCardPanel
      Left = 24
      Top = 236
      Width = 1072
      Height = 488
      Align = alClient
      ActiveCard = CardMain
      BevelOuter = bvNone
      TabOrder = 3
      object CardMain: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Xxx'
        CardIndex = 0
        TabOrder = 0
        object MainBody: TRhemCard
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
          object MainEditor: TRhemCard
            Left = 512
            Top = 16
            Width = 560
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
            Title = 'Dados do xxx'
            Description = 'Selecione um registro na lista ou clique em Novo.'
            Visible = False
            TabOrder = 1
            object MainEditorActions: TRhemCard
              Left = 20
              Top = 390
              Width = 520
              Height = 48
              Align = alBottom
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 8
              Margins.Right = 0
              Margins.Bottom = 0
              Padding.Left = 4
              Padding.Top = 4
              Padding.Right = 4
              Padding.Bottom = 4
              Variant = cvSubtle
              TabOrder = 10
              object ButtonMainSave: TRhemButton
                Left = 388
                Top = 4
                Width = 132
                Height = 40
                Align = alRight
                Kind = bkPrimary
                IconName = 'save'
                Caption = 'Salvar'
                TabOrder = 1
                OnClick = ButtonMainSaveClick
              end
              object ButtonMainCancel: TRhemButton
                Left = 248
                Top = 4
                Width = 132
                Height = 40
                Align = alRight
                AlignWithMargins = True
                Margins.Right = 12
                Kind = bkSecondary
                IconName = 'x'
                Caption = 'Cancelar'
                TabOrder = 0
                OnClick = ButtonMainCancelClick
              end
            end
            object FieldMainName: TRhemFormField
              Left = 20
              Top = 64
              Width = 520
              Height = 61
              Align = alTop
              Caption = 'Nome'
              TabOrder = 0
              object EditMainName: TEdit
                Left = 0
                Top = 25
                Width = 520
                Height = 36
                Align = alTop
                TabOrder = 0
              end
            end
          end
          object MainList: TRhemCard
            Left = 0
            Top = 16
            Width = 1072
            Height = 454
            Align = alClient
            Padding.Left = 0
            Padding.Top = 0
            Padding.Right = 0
            Padding.Bottom = 0
            Variant = cvPage
            TabOrder = 0
            object MainToolbar: TRhemCard
              Left = 0
              Top = 0
              Width = 1072
              Height = 60
              Align = alTop
              Padding.Left = 0
              Padding.Top = 12
              Padding.Right = 0
              Padding.Bottom = 12
              Variant = cvTransparent
              TabOrder = 0
              object SearchMain: TRhemSearchBox
                Left = 0
                Top = 12
                Width = 320
                Height = 36
                Align = alLeft
                AlignWithMargins = True
                Margins.Top = 0
                Margins.Bottom = 0
                TextHint = 'Pesquisar...'
              end
              object ButtonMainRefresh: TRhemButton
                Left = 1036
                Top = 12
                Width = 36
                Height = 36
                Align = alRight
                IconName = 'refresh'
                IconOnly = True
                Caption = 'Atualizar lista'
                TabOrder = 1
                OnClick = ButtonMainRefreshClick
              end
            end
            object PagerMain: TRhemPagination
              Left = 0
              Top = 406
              Width = 1072
              Height = 48
              Align = alBottom
              TabOrder = 2
            end
            object GridMain: TRhemDataGrid
              Left = 0
              Top = 60
              Width = 1072
              Height = 346
              Align = alClient
              SearchBox = SearchMain
              Pagination = PagerMain
              KeyField = 'id'
              EmptyTitle = 'Nenhum registro cadastrado'
              TabOrder = 1
              OnRowActivate = GridMainRowActivate
            end
          end
        end
      end
      object CardAux: TCard
        Left = 0
        Top = 0
        Width = 1072
        Height = 470
        Caption = 'Aux'
        CardIndex = 1
        TabOrder = 1
        object AuxBody: TRhemCard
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
          object AuxEditor: TRhemCard
            Left = 512
            Top = 16
            Width = 560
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
            Title = 'Dados'
            Visible = False
            TabOrder = 1
            object AuxEditorActions: TRhemCard
              Left = 20
              Top = 390
              Width = 520
              Height = 48
              Align = alBottom
              AlignWithMargins = True
              Margins.Left = 0
              Margins.Top = 8
              Margins.Right = 0
              Margins.Bottom = 0
              Padding.Left = 4
              Padding.Top = 4
              Padding.Right = 4
              Padding.Bottom = 4
              Variant = cvSubtle
              TabOrder = 10
              object ButtonAuxSave: TRhemButton
                Left = 388
                Top = 4
                Width = 132
                Height = 40
                Align = alRight
                Kind = bkPrimary
                IconName = 'save'
                Caption = 'Salvar'
                TabOrder = 1
                OnClick = ButtonAuxSaveClick
              end
              object ButtonAuxCancel: TRhemButton
                Left = 248
                Top = 4
                Width = 132
                Height = 40
                Align = alRight
                AlignWithMargins = True
                Margins.Left = 0
                Margins.Top = 0
                Margins.Right = 12
                Margins.Bottom = 0
                Kind = bkSecondary
                IconName = 'x'
                Caption = 'Cancelar'
                TabOrder = 0
                OnClick = ButtonAuxCancelClick
              end
            end
            object FieldAuxName: TRhemFormField
              Left = 20
              Top = 64
              Width = 520
              Height = 61
              Align = alTop
              Caption = 'Nome'
              TabOrder = 0
              object EditAuxName: TEdit
                Left = 0
                Top = 25
                Width = 520
                Height = 36
                Align = alTop
                TabOrder = 0
              end
            end
          end
          object AuxList: TRhemCard
            Left = 0
            Top = 16
            Width = 1072
            Height = 454
            Align = alClient
            Padding.Left = 0
            Padding.Top = 0
            Padding.Right = 0
            Padding.Bottom = 0
            Variant = cvPage
            TabOrder = 0
            object AuxToolbar: TRhemCard
              Left = 0
              Top = 0
              Width = 1072
              Height = 60
              Align = alTop
              Padding.Left = 0
              Padding.Top = 12
              Padding.Right = 0
              Padding.Bottom = 12
              Variant = cvTransparent
              TabOrder = 0
              object SearchAux: TRhemSearchBox
                Left = 0
                Top = 12
                Width = 320
                Height = 36
                Align = alLeft
                AlignWithMargins = True
                Margins.Top = 0
                Margins.Bottom = 0
                TextHint = 'Pesquisar...'
              end
              object ButtonAuxRefresh: TRhemButton
                Left = 1036
                Top = 12
                Width = 36
                Height = 36
                Align = alRight
                IconName = 'refresh'
                IconOnly = True
                Caption = 'Atualizar lista'
                TabOrder = 1
                OnClick = ButtonAuxRefreshClick
              end
            end
            object PagerAux: TRhemPagination
              Left = 0
              Top = 406
              Width = 1072
              Height = 48
              Align = alBottom
              TabOrder = 2
            end
            object GridAux: TRhemDataGrid
              Left = 0
              Top = 60
              Width = 1072
              Height = 346
              Align = alClient
              SearchBox = SearchAux
              Pagination = PagerAux
              KeyField = 'id'
              EmptyTitle = 'Nenhum registro cadastrado'
              TabOrder = 1
              OnRowActivate = GridAuxRowActivate
            end
          end
        end
      end
    end
  end
end
```

Cada aba adicional é um `TCard` novo no `TCardPanelMain` com o mesmo miolo
`*Body` → `*List` + `*Editor` (oculto, `alRight`) e nomes prefixados. O ícone de cada aba é
declarado em `TabIcons.Strings` na mesma ordem dos cards.

## Arquétipo 3 — Modal operacional

Uso: operação pontual (PIN, pareamento, confirmação). É `TForm` de diálogo, sempre com
`PageBody` e um card principal; ações no card inferior.

```dfm
object XxxForm: TXxxForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Xxx'
  ClientHeight = 400
  ClientWidth = 480
  Color = clBtnFace
  Constraints.MinHeight = 400
  Constraints.MinWidth = 480
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  object PageBody: TRhemCard
    Left = 0
    Top = 0
    Width = 480
    Height = 400
    Align = alClient
    Padding.Left = 16
    Padding.Top = 16
    Padding.Right = 16
    Padding.Bottom = 16
    Variant = cvPage
    TabOrder = 0
    object XxxCard: TRhemCard
      Left = 16
      Top = 16
      Width = 448
      Height = 368
      Align = alClient
      Padding.Left = 20
      Padding.Top = 20
      Padding.Right = 20
      Padding.Bottom = 16
      Title = 'Xxx'
      TitleIcon = 'key'
      Description = 'Descrição curta da operação.'
      Variant = cvElevated
      TabOrder = 0
      object LabelMessage: TLabel
        Left = 20
        Top = 64
        Width = 408
        Height = 24
        Align = alTop
        AutoSize = False
        Layout = tlCenter
      end
      object Actions: TRhemCard
        Left = 20
        Top = 312
        Width = 408
        Height = 40
        Align = alBottom
        AlignWithMargins = True
        Margins.Left = 0
        Margins.Top = 8
        Margins.Right = 0
        Margins.Bottom = 0
        Padding.Left = 4
        Padding.Top = 4
        Padding.Right = 4
        Padding.Bottom = 4
        Variant = cvSubtle
        TabOrder = 3
        object ButtonClose: TRhemButton
          Left = 288
          Top = 0
          Width = 120
          Height = 40
          Align = alRight
          Kind = bkPrimary
          IconName = 'check'
          Caption = 'Fechar'
          ModalResult = 1
          TabOrder = 0
        end
      end
    end
  end
end
```

Modal com decisão usa dois botões no card `Actions`: `bkPrimary` para confirmar e `bkSecondary`
para cancelar, com `Margins.Right = 12` no segundo. Modal operacional é aberto por
`TRhemDialog`, nunca por `ShowModal` direto na regra de negócio.

## Fingerprint (conferência antes de compilar)

Além de R1–R5, com a declaração `// Arquétipo: ...` na unit o lint confere o mínimo estrutural:

| Arquétipo | Estrutura exigida |
|---|---|
| `consulta` | `PageBody` + `HeaderCard` (alTop) + `ListArea` (alClient) com `TRhemDataGrid` + `FooterBar` (alBottom) + `Editor` oculto (`alClient`/`alRight`) com card de ações `alBottom` e botões `bkPrimary`/`bkSecondary` |
| `abas` | `PageBody` + `HeaderCard` (alTop) + `TabsMain: TRhemTabBar` com `CardPanel` + `TCardPanel` (alClient) com ≥ 2 `TCard` + `FooterBar` (alBottom); o painel contém ao menos um `TRhemDataGrid`, e os cards de dados seguem o miolo lista + `*Editor` oculto com ação primária e secundária |
| `modal` | raiz `TForm` (`BorderStyle = bsDialog`) + `PageBody` (alClient) + card principal (alClient) com ações `alBottom` contendo `bkPrimary` |

Checklist manual no fim de cada arquétipo: `TitleStyle = tsPage` no `HeaderCard`, `TitleInline =
True`, grid com `EmptyTitle`/`EmptyDescription`, `SearchBox`/`StatusTabs`/`Pagination` vinculados,
`Visible = False` no editor, botões com `OnClick` implementado no frame, e o fluxo de
`desktop-crud-lifecycle.md` coberto pelo código.

## Mudança de padrão

Alterar a composição de um arquétipo exige: atualizar este documento e os esqueletos, atualizar
as telas existentes que o usam e registrar a decisão. O lint passa a acusar a divergência até a
atualização — é proposital.
