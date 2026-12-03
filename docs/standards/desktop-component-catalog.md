# Catálogo de componentes Rhema — inventário verificado

Inventário levantado nos fontes em 2026-12-02. Use os caminhos abaixo como referência real
antes de criar uma tela. Não inventar classes, propriedades ou valores.

| Papel | Classe/unit real | Referência PAS/DFM | Propriedades relevantes |
|---|---|---|---|
| Frame-base | `TFrame` com `PageBody: TRhemCard` (`cvPage`) | `RhemAliceFood.Desktop.Customers.dfm`, `Users.dfm` | `Align = alClient`, `Padding.Left/Top/Right/Bottom` (24/16/24/8) |
| Card/painel arredondado | `TRhemCard` — `RhemAliceFood.UI.Controls.pas` | `Customers.dfm` (`PersonalCard`, `AddressCard`), `Users.dfm` (`UserPinCard`) | `Variant` (`cvCard`, `cvElevated`, `cvSubtle`, `cvPage`, `cvTransparent`), `Title`, `TitleIcon`, `Description`, `TitleStyle`, `TitleInline`, `Padding`, `AutoSize` |
| Host modal | `TRhemDialogForm` (fachada `TRhemDialog`) — `RhemAliceFood.UI.Dialog.pas` | `RhemAliceFood.UI.Dialog.dfm` | `ShowDialog`, `Confirm`, `AskText`, `AskFields`, `Info`, `Success`, `Warning`, `Error`; ícone semântico, entrada e até 4 campos |
| Host modal legado | `TForm` hospedando `TRhemCard`; não usar controles soltos | `RhemAliceFood.Desktop.Pin.dfm` (`TPinDisplayForm`) | `BorderStyle = bsDialog`, `Position = poMainFormCenter`, `ShowModal`, owner `nil` e `try/finally Free` |
| Grid administrativo | `TRhemDataGrid` — `RhemAliceFood.UI.DataGrid.pas` | `Customers.dfm` (`GridCustomer`), `Users.dfm` (`GridUser`) | `Header.Columns`, `SearchBox`, `StatusTabs`, `Pagination`, `KeyField`, `StatusField`, `EmptyTitle`, `OnRowActivate`, `OnSelectionChanged`, `OnQueryChanged`, `DataMode` |
| Botão primário/secundário | `TRhemButton` — `RhemAliceFood.UI.Controls.pas` | `Customers.dfm` (`ButtonSave`, `ButtonCancel`) | `Kind` (`bkPrimary`, `bkSecondary`, `bkGhost`, `bkDanger`, `bkDangerGhost`), `Size`, `IconName`, `IconOnly`, `ModalResult`, `StatusColor` |
| Campo de edição e pesquisa | `TRhemFormField` + `TEdit`/`TComboBox`; `TRhemSearchBox` | `Customers.dfm` (`FieldName`, `FieldCredit`), `Users.dfm` (`SearchUser`) | `Caption`, `Required`, `Description`, `ErrorText`, `BoxHeight`, `Align`, `Margins`; busca com `TextHint`, `OnSearch` |
| Rótulo de seção | `TLabel` dentro do card | `Users.dfm` (`LabelPermissions`), `Customers.dfm` (`LabelAddressMessage`) | `AutoSize = False`, `WordWrap`, `Layout = tlCenter`, fonte do tema |
| Abas de consulta | `TRhemTabBar` | `Users.dfm` (`TabsMain`, `StatusUser`) | `Tabs`, `TabIcons`, `TabIndex`, `Style` (`tsUnderline`, `tsSegmented`), `CardPanel` |
| Paginação | `TRhemPagination` | `Customers.dfm` (`PagerCustomer`) | `TotalCount`, `PageIndex`, `PageSize`, `SelectedCount`, `OnChange` |
| ThemeManager | `TThemeManager` — `RhemAliceFood.Desktop.Theme.pas`; tokens em `RhemAliceFood.UI.Theme.pas` (`TRhemTokens`) | `Main.pas` (`ApplyPalette`) | `Restore`, `Apply`, `AvailableStyles`; não alterar globalmente para corrigir uma tela |
| Mensagens e confirmação | `MessageDlg` (Vcl.Dialogs) para confirmação pontual; modal Rhema para exibição de credencial | `Users.pas` (`ButtonPinRevokeClick`), `Pin.dfm` | `mtConfirmation`, `mtWarning`, `[mbYes, mbNo]`; PIN em claro apenas no modal de geração |
| Indicador de carregamento | `TRhemDataGrid.ShowLoading/ShowError`; `TRhemImagePicker.SetBusy` | `Customers.pas` (`LoadAddresses`), `Catalog.pas` (imagem) | Mensagem de estado, sem bloquear a thread principal |
| Editor embutido | `TRhemCard` oculto no `TFrame`, controlado por `TGridCrudController` | `Customers.dfm` (`Editor`), `Users.dfm` (`UserEditor`) | `Visible = False` no carregamento; `ReplaceList` quando o formulário largo substitui a consulta |

## Exemplos aprovados

- **Consulta + edição embutida:** `RhemAliceFood.Desktop.Customers.pas/.dfm` — grid maximizado,
  editor em `Editor` oculto até Novo/Editar, cards de dados pessoais/contato/fiado e endereços.
- **Cadastro com PIN operacional:** `RhemAliceFood.Desktop.Users.pas/.dfm` — editor em área própria,
  seções de identificação, credenciais, vínculos e PIN; modal compacto `Pin.dfm`.
- **Editor lateral:** `RhemAliceFood.Desktop.Catalog.dfm` (`ProductEditor`) e `Organization.dfm` —
  o editor divide a área com a consulta e volta a ocupar toda a largura ao cancelar/salvar.

## Política

Atualizar este catálogo somente com classes e propriedades confirmadas nos fontes. A aprovação
visual é do responsável. Mudanças globais de tema ou de componentes exigem aprovação separada.
