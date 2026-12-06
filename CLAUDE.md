# CLAUDE.md

As instruções permanentes do projeto estão em [AGENTS.md](AGENTS.md) e valem integralmente.
Pontos de entrada:

- Arquitetura: `docs/architecture.md`; progresso e próxima ação: `docs/architecture/progress.md`.
- **Retomada por fases (pedidos, caixa, fiscal): `docs/architecture/phase-handoff.md`** —
  uma sessão nova por fase.
- **PWA de autoatendimento por mesa (Fase 9): `docs/architecture/pwa-phase-handoff.md`.**
- Novo módulo: `docs/architecture/module-development-guide.md`.
- Stack: Delphi 13 Florence (Win32), Horse 3 + HTTP.sys (ADR-0015), Trysil + FireDAC,
  Firebird 5 Embedded (ADR-0016), React/TypeScript.
- Implantação, rede local e serviço do Windows: `docs/deployment.md`.
- Build isolado (app aberto): defina `RHEMALICE_FOOD_BUILD_DIR` antes de
  `scripts\build-delphi.cmd`; os testes Python usam a mesma variável.
- Nunca limpar ou recriar o banco de demonstração; testes usam diretórios temporários.

## Validação web por impacto — Web-Visual

Norma completa em `docs/standards/web-visual-validation.md`. Alteração exclusivamente visual
(cor, espaçamento, sombra, hover, animação) **não** dispara regressão: valida-se a rota afetada
no Vite dev com HMR, inspeção de DOM/estilo e captura recortada só quando necessária.
Componente React exige a inspeção localizada + Vitest direcionado; regra de negócio, os testes
unitários relacionados; contrato de API, os testes de integração relacionados.

- Ambiente persistente: manter API (base demo, porta 8091) e `npm run dev` no ar; login
  reaproveitado na execução; nada de reiniciar serviço, recriar banco, `npm install` ou build de
  produção a cada ajuste.
- `npm run visual -- --route /admin [--component SELETOR] [--hover SELETOR] [--focus SELETOR]
  [--theme both] [--screenshot DIR]` — limites fixos: ação 5 s, navegação 10 s, execução 60 s,
  zero retry, sem espera fixa. Ao exceder, parar e diagnosticar; nunca aumentar timeout.
- `python scripts\validate.py --profile web-visual --visual-route /admin [--visual-component ...]
  [--visual-theme both] [--visual-screenshot]` — não compila Delphi, não prepara banco, não roda
  Python nem Playwright operacional.
- O E2E semeado (`test-web-e2e.py`) só entra no Regression quando contrato/fluxo pode mudar
  (Delphi, tablet, terminals, orders, migrations). Para evidência de entrega, rode-o
  explicitamente ou no fechamento. Preservar todos os testes: a economia vem da seleção, nunca
  de apagar teste, enfraquecer asserção ou mascarar falha.

## Validação por perfis (Fast / Regression / Full)

Use `scripts\validate.py` como ponto único de validação. Relatórios em
`build\validation\<perfil>-<timestamp>\` (JSON + Markdown); histórico de tempos em
`build\validation\benchmark.json`.

- **Web-Visual** — durante o ajuste de interface React:
  `python scripts\validate.py --profile web-visual --visual-route /admin`
  Checagem de tipos + Vitest + inspeção localizada contra o ambiente já no ar.
- **Fast** — durante o desenvolvimento, para a alteração atual (git status) ou módulos indicados:
  `python scripts\validate.py --profile fast`
  `python scripts\validate.py --profile fast --modules orders,terminals`
  Compilação incremental (`-M`), DUnitX filtrado pelos fixtures dos módulos, suítes Python
  diretamente relacionadas e Vitest. Front puro faz `tsc -b`, não build de produção.
- **Regression** — ao tocar módulos compartilhados ou antes de encerrar uma fatia:
  `python scripts\validate.py --profile regression`
  Inclui as dependências dos módulos afetados, DUnitX relacionado, suítes API completas do
  módulo e build web. Playwright operacional só quando contrato/fluxo mudou. Capturas de Desktop
  entram quando telas foram alteradas.
- **Full** — somente no encerramento de fase, nunca a cada pequena correção:
  `python scripts\validate.py --profile full`
  Compilação completa, DUnitX completo, todas as suítes Python, Vitest, Playwright, HTTPS,
  infraestrutura e capturas de Desktop.
- **Visual-evidence (sob demanda)** — as suítes de captura `test-*-desktop.py` ficam no grupo
  `visual-evidence`, fora de Fast/Regression; rodam no fechamento de fase ou quando
  contrato/fluxo mudou: `python scripts\validate.py --profile regression --suite test-options-desktop.py`.
  Mesma política do `test-web-e2e.py`: preservadas, nunca automáticas.

Opções: `--changed` (força a seleção pelo git status; é o padrão em Fast/Regression),
`--modules` (lista separada por vírgula), `--suite` (suítes exatas), `--jobs N`,
`--list` (mostra o plano sem executar), `--no-build`, `--build-dir`, `--visual-*`.
O diretório padrão de build é `build\validation\delphi` (reaproveitado pelo modo incremental;
não rode dois perfis ao mesmo tempo no mesmo diretório).

**Coordenação Delphi:** só o processo principal executa `validate.py`/`build-delphi.cmd`.
Subagentes usam perfis `--no-build` ou aguardam a compilação; nunca compilam em paralelo.
Não execute o perfil Full durante correções pequenas; reserve-o para o fechamento da fase.

### Estado dos perfis (2026-12-02)

- **Web-Visual:** perfil localizado (Vitest + `npm run visual`); não prepara banco nem compila
  Delphi. É o perfil padrão durante ajustes de interface React.
- **Fast e Regression:** validados nos cenários executados (relatórios em `build\validation\`).
- **Full:** permanece **experimental**; o runner ainda não foi homologado ponta a ponta.
- **Execução paralela:** apresentou falhas ainda não investigadas nas suítes `test-fiscal-api.py`
  e `test-installer.py`. Não trate uma execução Full do runner como atestado da fase enquanto
  isso não for corrigido.
- **Referência de validação completa:** até a homologação do runner, os scripts anteriores
  (`scripts\build-delphi.cmd`, `scripts\test-delphi.cmd` e as suítes `scripts\test-*.py`) continuam
  sendo a referência para a validação completa.
- **Durante o desenvolvimento:** priorize o **Fast direcionado** (`--modules`/`--suite`); use
  Regression ao tocar módulos compartilhados.

## Guardrails visuais obrigatórios — Desktop Rhema

Para qualquer alteração de interface Desktop, ler e cumprir:

- `docs/standards/desktop-design-system.md`
- `docs/standards/desktop-layout-rules.md`
- `docs/standards/desktop-modal-rules.md`
- `docs/standards/desktop-visual-validation.md`
- `docs/standards/desktop-frame-grammar.md`
- `docs/standards/desktop-component-catalog.md`

Aplicar também as normas de arquitetura MVC e Delphi moderno existentes. Antes de editar, identificar frame-base, cards Rhema, DFM de referência e tokens reais. Toda tela, inclusive modal, deve manter a composição Rhema. Proibido entregar controles soltos em TForm. Não inventar componentes nem copiar telas visualmente inadequadas. Compilar e executar o gate visual; se não for possível, declarar pendência. Estas regras prevalecem sobre convenções anteriores de UI incompatíveis. O catálogo deve ser preenchido com evidências do código antes de criar novas telas.

## Fluxo de tela Desktop: lint → compilar → 1 captura → humano

Antes de compilar, rode `scripts\check-dfm.ps1` (texto puro, < 1 s): valida `PageBody`/cards,
ações, classes proibidas, o card `Editor` oculto e, quando a unit declara
`// Arquétipo: consulta|abas|modal`, o fingerprint do arquétipo. Tela nova começa por
`scripts\new-screen.ps1 -Kind consulta|abas|modal -Name Nome`: gera `.pas`/`.dfm` a partir do
esqueleto de `docs/standards/desktop-frame-grammar.md`, registra no `.dpr` e roda o lint (não se
lê DFM de 1.000+ linhas). O legado está congelado
em `scripts\dfm-baseline.json`; só falha violação **nova**. Fast/Regression executam o lint sozinho
quando há `.dfm` alterado e param antes da compilação se ele falhar.

Captura é um lote por tela aprovado pelo humano (`capture-ui.ps1 -Pages @('<tela>')`), nunca um
laço "ajustar e ver"; durante o ajuste itera-se com lint + compilação incremental. Regra de
leitura: `grep` primeiro, `Read` com `offset`/`limit` no trecho; não abrir DFM de 1.000+ linhas
para "entender o padrão" — o padrão é o esqueleto do arquétipo. Racional e plano por etapas:
`docs/architecture/development-cost-study.md`.

## Ciclo de edição obrigatório

Consultar e cumprir `docs/standards/desktop-crud-lifecycle.md`. CRUD administrativo não é modal: consulta com grid maximizado, editor embutido oculto até Novo/Editar, Cancelar e Salvar bem-sucedido restauram a consulta. Esta norma prevalece sobre qualquer instrução anterior incompatível. Modais somente para operações pontuais.
