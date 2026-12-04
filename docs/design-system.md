# Diretrizes iniciais de interface

## Escopo

Esta etapa inclui laboratorios React e VCL com dados ficticios, sem fluxos comerciais. A aparencia
definitiva devera ser validada com usuarios de salao, cozinha, caixa,
administracao e gestao antes da expansao do frontend.

## Principios

- Priorizar leitura rapida, hierarquia visual clara e acessibilidade por teclado.
- Projetar componentes React reutilizaveis sem acoplar apresentacao a regras de
  negocio ou persistencia.
- Apresentar estados de carregamento, vazio e erro explicitamente nos futuros
  fluxos; nao indicar sucesso quando uma operacao falha.
- Considerar densidade, legibilidade e uso em toque ao iniciar as interfaces
  PWA para tablets e celulares.
- Validar contraste, escala tipografica, espacamento, cores semanticas, tema e
  internacionalizacao com os usuarios antes de estabelecer tokens definitivos.

Nao foram aprovados identidade visual, paleta, marcas ou componentes de UI.

## Implementacao provisoria da fase 2

`src/web/src/styles.css` centraliza cores semanticas, espacamento e raio.
O atributo `data-theme` na raiz alterna light/dark; `rhemalice-food.theme` no
localStorage preserva a escolha. Ausencia ou valor invalido usa light. Falhas
de leitura/escrita sao informadas na tela e nao impedem aplicar o tema.

| Token | Light | Dark |
|---|---|---|
| background | #F5F7FA | #111827 |
| surface | #FFFFFF | #1F2937 |
| surface-secondary | #EDF2F5 | #293548 |
| text | #172337 | #F3F4F6 |
| text-secondary | #526176 | #A7B2C4 |
| primary | #0F766E | #2DD4BF |
| success | #218451 | #4ADE80 |
| warning | #92540E | #FBBF24 |
| danger | #C43D45 | #FB7185 |
| border | #DCE3EA | #3B475A |

As referencias claras de text-secondary e warning foram escurecidas para
melhorar a leitura de texto pequeno sobre surfaces claras. A paleta inteira
continua provisoria; nao representa uma marca aprovada.

Componentes em `components.tsx`: AppShell, Sidebar, Topbar, PageHeader,
StatCard, StatusBadge, DataTable, EmptyState, ConfirmDialog, TableTile,
ProductTile e OrderSummary. A tabela filtra exemplos locais e apresenta estado
vazio. Cards de mesa e produto sao previews sem acoes comerciais; os estados
ilustrativos nao definem o ciclo de vida operacional.

O dialogo e uma previa nao modal com fechamento explicito. Antes de usar para
acoes criticas, implementar confirmacao/cancelamento, modalidade, restauracao
de foco e testes de teclado no fluxo aprovado. Nenhuma acao critica existe hoje.

Layout: sidebar 240px, topbar minima de 64px, grid responsivo, superficies
com raio 12px, fonte system-ui. Botoes e inputs tem altura minima de 48px;
foco visivel, link para pular ao conteudo e estados descritos em texto.
Ainda e necessario validar em navegador, tablet, leitor de tela e com usuarios.
Vitest verifica renderizacao e logica de preferencia, sem cobrir interacao DOM.

## Inventario VCL e dependencia do desktop

Em 2026-11-28 foram encontrados 41 arquivos `.vsf` em
`C:\Program Files (x86)\Embarcadero\Studio\37.0\Redist\styles\vcl`.
Entre eles: WindowsModern, WindowsModernDark, Windows10, Windows10Dark,
TabletLight, TabletDark e Light (nomes dos arquivos, nao nomes runtime garantidos).
WindowsModern.vsf e WindowsModernDark.vsf sao candidatos locais para avaliacao
claro/escuro; nao foram carregados nem adotados como default.

Na Etapa 2.1 foi criado o shell VCL compilavel, com selecao em runtime dos nomes
efetivamente registrados. O build copia somente os dois candidatos instalados
para a pasta de saida ignorada pelo Git. Foram validados Windows, Windows Modern
e Windows Modern Dark; estes dois ultimos sao os nomes reais dos metadados locais.
Nenhum arquivo de estilo foi adicionado ao codigo-fonte versionado.

## Telas VCL (revisado em 2026-11-29, ADR-0007)

`TThemeManager` administra carregamento, selecao, restauracao e preferencia local.
Todas as telas sao desenhadas no designer do Delphi (`.pas` + `.dfm`) e usam
somente controles VCL padrao, coloridos pelo VCL Style ativo. Os componentes
pintados a mao e a `TUiPalette` da Etapa 2.1 foram removidos.

- `TMainForm` (`RhemAliceFood.Desktop.Main`): cabecalho, menu lateral com `TButton`
  (indice no `Tag`, nome no `Hint`), seletor de estilo, barra de status e
  `PanelHost`, onde as telas sao exibidas.
- Cada tela e um `TFrame` com `.dfm` proprio: `TDashboardFrame`, `TListingFrame`,
  `TRecordFormFrame` e `TAccessFrame`. Padrao de cada tela: `PanelHeader` com
  `LabelTitle`/`LabelDescription`, conteudo abaixo com `Align`/`Anchors`.
- Indicadores do dashboard: `TGridPanel` com quatro `TPanel` em linha. Grafico
  e mapa ficticios foram retirados ate existirem dados reais (fatia 3.4+).

O shell tem sidebar de referencia 240px, cabecalho 64px, fonte Segoe UI e barra
de status. Os controles e o conteudo respondem ao redimensionamento; o dashboard
preserva legibilidade com rolagem vertical. As cores permanecem provisorias.

O usuario alterna no seletor do cabecalho. A preferencia por usuario Windows fica
em `%LOCALAPPDATA%\RhemAliceFood\Desktop\theme.txt`. Estilo salvo ausente ou ilegivel
aplica o nativo com aviso; falha ao salvar nao gera mensagem de sucesso.

## Validacao visual executada

Capturas reais VCL claro/escuro, menu recolhido, listagem e formulario foram
geradas e inspecionadas em `build/evidence`. Um teste de processo confirma que
o estilo escuro retorna apos fechar/reabrir. O mapa usa descricao textual para
estados, sem depender apenas da cor.

React foi validado em Chrome por Playwright a 1440, 768 e 390px, nos dois temas,
sem overflow horizontal. Foram testados reload da preferencia, toque minimo do
botao de tema, filtro/vazio, dialogo e falha de armazenamento local. Capturas
e resultados estao em `build/evidence`; repetir com `npm run test:browser` apos o build.

A revisao com usuarios, dispositivos fisicos, leitores de tela, alto contraste,
outros navegadores e multiplos monitores/DPIs continua pendente. Os testes de
foco por teclado cobrem parte da navegacao; nao sao certificacao de acessibilidade.

## Evolução operacional Web
Para PDV, salão, cardápio, KDS, painel e rastreio, a nova referência de identidade vermelha/branca e os critérios de aceite estão em [regras operacionais](standards/web-operational-design-rules.md) e [mockups](ui-mockups/operational-web.html). Não altera as regras Desktop.

Na Fase B (2026-12-04) os tokens compartilhados do React passaram a usar a paleta operacional
aprovada (vermelho/creme/grafite), com estados semânticos e contraste AA; a paleta provisória
verde-azulada acima fica apenas como histórico. A revisão completa do tablet continua prevista
para a Fase G; o plano está em [operational-web-plan.md](architecture/operational-web-plan.md).

## Identidade Web vigente — Sage Hospitality
A referência aprovada em `docs/standards/sage-hospitality.md` e `docs/ui-mockups/sage-login.html` prevalece sobre paletas, mockups e gates visuais Web anteriores. Não modificar DFMs nesta reformulação. Validação visual manual pelo proprietário; não executar automação visual ou regressão completa para esta tarefa.
