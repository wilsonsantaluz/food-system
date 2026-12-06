# Estudo: custo de desenvolvimento e padronização estrita das telas Desktop

Status: **etapas 1–3 implementadas** em 2026-12-05 (`scripts/check-dfm.ps1` com R1–R6 +
baseline, lint no `validate.py`, `docs/standards/desktop-frame-grammar.md` com os três esqueletos,
`scripts/new-screen.ps1` gerando telas compiláveis dos três arquétipos, suítes de captura
reclassificadas como `visual-evidence` sob demanda, fluxo e regra de leitura em
`CLAUDE.md`/`desktop-visual-validation.md`).
Data: 2026-12-05. Escopo: telas VCL (`.pas`/`.dfm`) do administrativo, fluxo do agente de IA,
perfis de validação e normas em `docs/standards/`.

Objetivo: reduzir o gasto por tela nova ou alterada sem perder conformidade visual, tornando o
padrão existente **copiável** e o feedback **estrutural e barato** em vez de visual e iterativo.

## 1. O que foi medido

| Evidência | Número |
|---|---|
| DFM no repositório | 38 (36 em `src/delphi/desktop`, 1 setup, 1 components) |
| DFM que usam `TRhemCard` | 34 de 36 no desktop |
| Linhas de DFM no desktop | 33.163 |
| Tamanho das 4 telas de referência citadas no catálogo | Customers 916, Users 1.388, Catalog 1.889, Organization 2.000 linhas |
| Normas visuais que o agente deve ler antes de editar | 5 documentos (`design-system`, `layout-rules`, `modal-rules`, `visual-validation`, `component-catalog`) |
| `capture-ui.ps1` | 314 linhas; abre API + Desktop, loga, navega, alterna tema; `Start-Sleep` de 1,5 s por passo |
| Suítes Python "Desktop" | 7 suítes, 415 linhas, grupo `desktop`, timeout 300 s cada, execução **serial** |
| `test-editor-actions-ui.py` | 266 linhas |
| `scripts/validate.py` | 620 linhas (orquestrador) |
| Perfil Fast medido (`build/validation/benchmark.json`) | 106–121 s |
| Perfil web-visual medido | 24–34 s |

## 2. Diagnóstico: onde o gasto se concentra

### 2.1 O agente não vê a tela — o laço visual é o maior custo
O único feedback confiável sobre uma tela VCL é humano. Sem isso, cada iteração é:
editar DFM → compilar Delphi → subir API + Desktop → capturar PNG(s) → o modelo *ler imagens*
→ corrigir. Uma rodada custa minutos de processo e tokens de imagem; uma tela realista consumiu
várias rodadas com o humano ainda corrigindo ao final. **O retorno por rodada é baixo porque o
modelo não consegue julgar "bonito", só "quebrado"** (sobreposição, corte, cor errada).

### 2.2 A norma multiplica capturas por tela
`desktop-visual-validation.md` exige, por tela: tema claro e escuro, resolução de referência e
reduzida, escala 100% e 150%, estados vazio/carregando/erro/preenchido, modal quando aplicável.
Na prática são **8+ capturas por tela**, cada uma exigindo uma rodada de inspeção. Em 36 telas isso
não é gate: é um processo de homologação manual caro repetido a cada ajuste.

### 2.3 Não existe molde — o padrão só é acessível por leitura extensa
Para "seguir o padrão", o caminho atual é ler 5 normas e 1–4 DFM de 900–2.000 linhas. As quatro
referências somam 6.193 linhas. O catálogo lista classes e propriedades, mas **não entrega um
esqueleto que possa ser copiado e preenchido**: o agente reconstrói a composição de memória e o
humano corrige tela a tela. Esse é o motivo estrutural de "sempre precisou ajuste tela a tela".

### 2.4 As suítes "Desktop" não validam a tela
As 7 suítes de captura + `capture-ui.ps1` geram PNGs e **afirmam apenas que a linha
`captura: <nome>.png` apareceu na saída** (ex.: `test-options-desktop.py:40`,
`test-tablet-orders-desktop.py:52`). Não comparam com a referência, não medem contraste, não
detectam recorte. São custo puro (build + GUI + 300 s, serial) e a inspeção humana continua sendo
necessária de qualquer forma.

### 2.5 Feedback intermediário inexistente
Hoje o agente só tem dois feedbacks: compilar (caro, tardio) ou capturar (mais caro). Não há nada
entre "o DFM foi escrito" e "o Windows abriu a janela" — por isso erros de estrutura (botão fora de
card, grade sem editor, `TPanel` solto) só aparecem na captura ou na revisão humana.

## 3. Princípios da solução

1. **Padrão se copia, não se inventa.** Tela nova = arquétipo aprovado + preenchimento.
2. **Feedback estrutural antes do visual.** O DFM é texto: dá para validar composição sem abrir
   janela, em milissegundos.
3. **Uma captura por tela, no fim.** Pixels servem para o humano aprovar, não para o agente
   "descobrir" layout.
4. **Custo proporcional ao risco.** Validar o que a mudança pode quebrar, nunca o produto inteiro
   por causa de um card.

## 4. Propostas

### A. Arquétipos canônicos + esqueleto copiável + gerador
Congelar **3 arquétipos** (já existem no código, só não estão destilados):

| Arquétipo | Referência | Uso |
|---|---|---|
| Consulta CRUD com editor embutido | `Customers.pas/.dfm` (+ `Users` para PIN) | todo cadastro administrativo |
| Editor lateral/abas de consulta | `Catalog.dfm`, `Organization.dfm` | cadastros largos com abas |
| Modal operacional | `Pin.dfm` / `TRhemDialog` | PIN, pareamento, confirmação |

Entregar `docs/standards/desktop-frame-grammar.md` com o **esqueleto DFM mínimo (~200 linhas)** de
cada arquétipo: `PageBody: TRhemCard cvPage` com padding 24/16/24/8, `HeaderCard`, `ListArea`,
`Toolbar`, `FooterBar`, `Editor` oculto, `EditorActions` com Salvar/Cancelar, `TRhemDataGrid`,
`TRhemTabBar`, `TRhemPagination` — exatamente os nomes e a árvore de `Customers.dfm`, sem os campos
de negócio. O agente parte dele em vez de ler 2.000 linhas.

Opcional (fase 2): `scripts/new-screen.ps1 -Kind consulta|modal -Name FolhaPagamento` que copia o
esqueleto, renomeia a classe/unit e cria `.pas` + `.dfm` compiláveis com um grid vazio. Determinístico,
nada de geração mágica.

### B. Lint estrutural de DFM — o feedback barato que falta
`scripts/check-dfm.ps1` (texto puro, sem compilar, sem GUI, < 1 s para os 36 DFMs):

1. A raiz de tela do desktop hospeda `PageBody: TRhemCard` (`Variant = cvPage`, `Align = alClient`,
   padding do padrão); modais usam host `TRhemCard`/frame, conforme o arquétipo.
2. Nenhum `TRhemButton` fora de um `TRhemCard` ancestral com `Align = alBottom` (a árvore do DFM
   dá o ancestral direto).
3. Classes proibidas: `TPanel`, `TGroupBox`, `TStringGrid`, `TDBGrid`, `TPageControl`,
   `TToolBar`, `TActionList`.
4. Estilo fixo: `Font.Name/Color/Height`, `Color =` literais e `StyleName` fora do permitido
   (baseline atual registrado uma vez para não acusar legado).
5. Contrato do CRUD: `TRhemDataGrid` + card `Editor` com `Visible = False` + `ButtonSave`
   `bkPrimary` + `ButtonCancel` `bkSecondary` + busca/abas dentro do card `Toolbar`.
6. **Fingerprint estrutural**: multiconjunto de classes e árvore de `Align` na mesma ordem do
   arquétipo declarado. Divergência vira lista de nomes ("faltou FooterBar", "grid não é
   alClient") — o que o humano apontaria, dito antes de compilar.
7. Cada tela declara o arquétipo no cabeçalho da unit (`// Arquétipo: consulta (Customers)`), e o
   lint confere que a declaração e a estrutura coincidem.

Integração: uma etapa `static` no perfil **Fast** quando houver `.dfm` alterado; o mesmo script
roda sozinho durante o trabalho (retorno em segundos).

### C. Captura única por tela, aprovada pelo humano
- Durante o desenvolvimento, **nenhuma captura**: itera-se com o lint + compilação.
- No fim da tela, **um único lote**: `capture-ui.ps1` com `-Pages @('<tela>')` já entrega dois temas
  e as telas de consulta/edição/modal na mesma execução. O humano aprova ou lista divergências
  objetivas; divergência gera **uma** correção e um novo lote — não um laço de "ajustar e ver".
- Resoluções/DPI: a captura de referência (1600×900) + uma reduzida bastam; 150% de DPI só quando
  a tela introduzir dimensionamento novo (grid, coluna calculada), não por rotina.
- Os estados vazio/erro/carregando são verificados **no código** (o grid tem `ShowLoading`/
  `ShowError` e `EmptyTitle`); capturá-los por tela não agrega.

### D. Reclassificar as suítes de captura como evidência sob demanda
Manter os 7 arquivos (a norma proíbe apagar/afrouxar teste) e **mover o grupo `desktop` para fora
dos perfis automáticos**: ficam no grupo `visual-evidence` e rodam explicitamente no fechamento de
fase (`--suite test-options-desktop.py ...`) ou quando contrato/fluxo mudou — mesma política que o
projeto já aplica ao `test-web-e2e.py`. Efeito: Regression deixa de pagar 7×(build+GUI+até 300 s).

### E. Regra de leitura para o agente
- Ler o arquétipo **uma vez** por projeto/sessão (esqueleto de ~200 linhas), não a tela inteira.
- `grep` antes de `Read`; `Read` com `offset/limit` no trecho citado pela tarefa.
- Proibido abrir DFM de 1.000+ linhas "para entender o padrão": o padrão é o esqueleto.
- Não reler arquivo já lido na sessão; não montar relatório de leitura.

### F. Orçamento de validação por tipo de tarefa

| Tarefa | Feedback obrigatório | Proibido por padrão |
|---|---|---|
| Ajuste visual isolado (cor, margem, hover) | lint DFM + compilação incremental | regressão, captura iterativa |
| Tela nova (estrutura) | lint + esqueleto + 1 lote de captura + aprovação humana | Full, Playwright, captura por estado |
| Regra de negócio | testes unitários/DUnitX do módulo | revisão visual |
| Contrato de API | suítes de integração do módulo | Full |
| Fechamento de fase | Regression (+ visual-evidence quando telas mudaram) | — |

## 5. Plano de implantação (por retorno decrescente)

1. **Hoje, barato**: `check-dfm.ps1` com as regras 1–5 (baseline do legado registrado num JSON
   curto) + parágrafo em `CLAUDE.md`/`desktop-visual-validation.md` com o fluxo
   "lint → compilar → 1 captura → humano" e a regra de leitura. Ganho imediato: erros de estrutura
   deixam de chegar à captura.
2. **Curto prazo**: `desktop-frame-grammar.md` com os 3 esqueletos e o fingerprint (regras 6–7).
   Nova tela passa a ser "copiar e preencher".
3. **Depois**: `new-screen.ps1` e reclassificação do grupo `desktop` em `validate.py`
   (com ajuste dos perfis e da documentação de validação).

## 6. O que não fazer

- Diferença de pixels / baseline de screenshots no CI: manutenção alta, sensível a DPI/fonte,
  quebra por motivo irrelevante — vira novo custo recorrente.
- Mais um framework ou runner; o lint é um script só.
- Gerador que produz telas inteiras "por mágica": o esqueleto é texto, o preenchimento é manual.
- Remover ou afrouxar as suítes existentes: a economia vem da seleção.
- Ler código extenso "por garantia": é a maior fonte de token sem retorno neste projeto.

## 7. Métricas para acompanhar

| Métrica | Hoje (estimativa) | Alvo |
|---|---|---|
| Lotes de captura por tela | 3–6 (inclui correções) | ≤ 1 (+1 se o humano apontar divergência) |
| Linhas de DFM lidas por tela | 900–2.000 | ≤ 250 (esqueleto) |
| Tempo parede por tela nova | horas com várias compilações | uma compilação + uma captura |
| Defeitos visuais achados pelo humano | linha de base atual | não aumentar |
| Tempo do perfil Fast ao tocar Desktop | 7 suítes seriais | lint (<1 s) + suítes de contrato |

## 8. Riscos

- **Lint rígido demais** trava telas legítimas: regras 1–5 começam em modo aviso, com baseline
  versionado; só viram erro em telas novas/alteradas.
- **Esqueleto desatualizar** do padrão real: o lint compara com o próprio `Customers.dfm`, então a
  divergência aparece; atualizar o esqueleto é parte da aprovação de mudança de padrão.
- **Humano continua sendo o gate**: o objetivo não é remover a revisão humana, é fazer cada rodada
  humana valer e acontecer uma vez.
