# Perfis de validação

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

