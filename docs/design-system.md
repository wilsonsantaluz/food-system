# Diretrizes iniciais de interface

## Escopo

Esta etapa inclui um laboratorio React com dados ficticios, sem fluxos comerciais. A aparencia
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
O atributo `data-theme` na raiz alterna light/dark; `food-system.theme` no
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

Nao existe shell VCL compilavel no repositorio. Conforme o plano, o ThemeManager
aguarda esse shell. Devera enumerar estilos efetivamente registrados, aplicar
preferencia por usuario/terminal, restaurar o estilo nativo quando ausente e
validar dialogs/controles. Nao foram copiados arquivos de estilo ao repositorio.
