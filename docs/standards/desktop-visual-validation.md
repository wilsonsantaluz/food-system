# Gate de validação visual Desktop (normativo)

Uma tela que compila não está automaticamente concluída.

## Antes da implementação
Registrar referência aprovada (caminho PAS/DFM e screenshot, quando existir), componentes Rhema reutilizados e estrutura de composição. Se não houver referência suficiente, não inventar um padrão: apresentar proposta para aprovação.

Regra de leitura: localizar com busca (`grep`) e ler apenas o trecho necessário (`offset`/`limit`);
não abrir DFM de 1.000+ linhas "para entender o padrão". O padrão é o esqueleto de
`docs/standards/desktop-frame-grammar.md` (consulta, abas ou modal); as telas de referência
(`Customers.dfm`, `Catalog.dfm`/`Organization.dfm`, `Pin.dfm`) servem só para conferência pontual.

## Depois da implementação: lint → compilar → 1 captura → humano
1. **Lint estrutural (segundos, sem compilar):**
   `powershell -ExecutionPolicy Bypass -File scripts\check-dfm.ps1`
   Verifica `PageBody: TRhemCard` (`cvPage`, `alClient`, padding 24/16/24/8), ações dentro de card
   com Save/Cancel no rodapé, classes proibidas, fonte/cor fixadas e o card `Editor` oculto com ação
   primária e secundária. Violação **nova** (o legado está congelado em `scripts\dfm-baseline.json`)
   é corrigida antes de compilar. O perfil Fast/Regression executa essa etapa sozinho quando há `.dfm`
   alterado e não compila se ela falhar.
2. **Compilação** com Delphi 13 Florence usando os scripts existentes.
3. **Uma captura por tela**, no fim: `scripts\capture-ui.ps1` com `-Pages @('<tela>')` entrega, numa
   execução, tema claro e escuro da consulta, da edição embutida e do modal operacional. Não iterar
   "ajustar e ver": cada lote é uma rodada de aprovação humana.
4. **Inspeção humana** das capturas: cards, cantos, fontes, margens, alinhamento, foco, contraste,
   ícones, recortes, rolagem e rodapé. Divergência objetiva vira **uma** correção e **um** novo lote.

Resoluções: captura de referência (1600×900) e uma reduzida bastam. Escala 150% só é exigida quando
a tela introduz dimensionamento novo (grade, coluna calculada), não por rotina. Os estados vazio,
carregando e erro são verificados **no código** (`ShowLoading`, `ShowError`, `EmptyTitle`), não por
captura; captura-se o estado preenchido real. Abertura/fechamento repetidos, teclado e resposta de
API com erro continuam sendo verificados na execução do lote, não em capturas adicionais.

Durante o desenvolvimento **não se captura por ajuste**: itera-se com lint + compilação incremental.

## Evidência
Registrar o resultado do lint, caminho do lote de capturas, referência utilizada, build e
divergências remanescentes. Reutilizar `capture-ui.ps1`. Não gerar imagens fictícias como evidência.
As suítes `test-*-desktop.py` do runner são **evidência sob demanda** (grupo `visual-evidence`):
não entram em Fast/Regression; rode-as explicitamente
(`python scripts\validate.py --profile regression --suite test-options-desktop.py`) no fechamento
de fase ou quando contrato/fluxo mudou.
Se ambiente gráfico, DPI ou execução não estiver disponível, declarar o gate pendente; não afirmar
homologação visual.

## Escopo e custo
Não executar regressão completa, refatoração global ou publicação por causa de uma alteração visual isolada, salvo autorização. Não publicar tela que falhou no gate.

## Ciclo de edição obrigatório

Consultar e cumprir `docs/standards/desktop-crud-lifecycle.md`. CRUD administrativo não é modal: consulta com grid maximizado, editor embutido oculto até Novo/Editar, Cancelar e Salvar bem-sucedido restauram a consulta. Esta norma prevalece sobre qualquer instrução anterior incompatível. Modais somente para operações pontuais.
