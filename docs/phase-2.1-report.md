# Etapa 2.1 — Infraestrutura visual desktop

Data: 2026-11-28. Entrega de infraestrutura e demonstração; sem módulos comerciais.

## Resultado

Projeto VCL independente `src/delphi/RhemAliceFood.Desktop.dpr`, com formulário principal,
menu recolhível, cabeçalho, área única de frames e barra de status. A referência
fornecida orientou sidebar, cards, gráfico e mapa; os controles não reproduzem
uma operação real. Dashboard, listagem e formulário-base permanecem abertos em memória,
com navegação sem MDI e sem consultas SQLite.

O dashboard exibe quatro indicadores, série semanal e 15 mesas fictícias, todos
explicitamente demonstrativos. As cifras são textos de fixture, não cálculos monetários.
A listagem filtra três exemplos locais e informa o estado vazio. O formulário permite
editar/limpar prévias, mas seu botão de salvar está indisponível.

`TThemeManager` carrega os nomes reais dos estilos locais e permite alternância
em runtime. Foram efetivamente carregados Windows, Windows Modern e Windows Modern Dark
neste ambiente. A seleção é restaurada após encerrar/reabrir o executável.
Nome salvo ausente/ilegível restaura o estilo nativo e exibe aviso. Falhas ao gravar
a preferência e arquivos de estilo inválidos são informados.

O cliente Delphi usa HTTP loopback com transporte substituível e valida o contrato
de `/health`. A chamada manual roda fora da thread VCL; o resultado é apresentado
na thread principal. O status inicial é “API não verificada”. Servidor indisponível
produz erro real e não afeta a identificação dos indicadores como fictícios.

## Compilação e testes executados

Ambiente Windows com compilador Delphi Win32 37.0 instalado em Studio/37.0,
Node/npm e Chrome instalado. Nenhuma dependência comercial adicional.

| Comando | Resultado |
|---|---|
| `scripts\test-delphi.cmd` | Compila API, Desktop, suíte existente, suíte Desktop e HttpProbe; 12 + 16 testes DUnitX aprovados, sem falhas, erros ou ignorados |
| `powershell -NoProfile -File scripts\test-api.ps1` | Indy real: health, 404, 405, JSON, IDs, bootstrap SQLite e cliente HTTP Delphi aprovados |
| `powershell -NoProfile -File scripts\test-desktop.ps1` | Aplicação VCL real: navegação, menu, filtro, API online/offline e tema após reabertura aprovados; três estilos enumerados |
| `npm test` em `src/web` | 6 testes Vitest aprovados |
| `npm run build` em `src/web` | TypeScript estrito e build Vite aprovados |
| `npm run test:browser` em `src/web` | 4 testes Playwright/Chrome aprovados, incluindo desktop, 768 px e 390 px |

Os testes do navegador verificam ausência de overflow horizontal, alvos de toque,
alternância claro/escuro, persistência após reload, filtro e vazio, abrir/fechar prévia,
foco por Tab e erro de armazenamento local. Nenhuma exceção de página foi observada
no cenário desktop. Isso não equivale a auditoria completa de acessibilidade.

As suítes Delphi cobrem fallback de tema, preferência, erros de escrita, estilos
instalados, navegação, filtro, formulário sem gravação e validação de HTTP/JSON/ID.
Os testes existentes de domínio, persistência e migrações continuam aprovados.

## Capturas reais

Arquivos gerados em `build/evidence`, intencionalmente fora do Git:

- `vcl-dashboard-light.png`, `vcl-dashboard-dark.png`: shell e indicadores.
- `vcl-dashboard-api.png`: resposta real de health com request ID.
- `vcl-tables-dark.png`: mapa de mesas após rolagem.
- `vcl-menu-collapsed.png`: navegação recolhida.
- `vcl-listing-dark.png`, `vcl-form-dark.png`: componentes-base em uso.
- `vcl-theme-restored.png`: estilo restaurado em novo processo.
- `react-desktop-light.png`, `react-desktop-dark.png`: navegador 1440 px.
- `react-768-light.png`, `react-768-dark.png`: tablet.
- `react-390-light.png`, `react-390-dark.png`: celular.
- `browser-results.json`: relatório reproduzível do Playwright.
- `delphi-tests.txt`, `api-tests.txt` e `desktop-smoke.txt`: saídas da validação final.

As capturas foram inspecionadas: sidebar/cabeçalho permanecem visíveis, contraste
entre superfícies claro/escuro é aplicado e o mapa possui estados textuais.
Em janelas menores o dashboard usa rolagem vertical para preservar a leitura.

## Arquivos desta etapa

- Novo projeto, manifesto e recurso: `src/delphi/RhemAliceFood.Desktop.dpr` e
  `src/delphi/desktop/RhemAliceFood.Desktop.{manifest,rc}`.
- Novas units Desktop: `RhemAliceFood.Desktop.Main.pas`, `.Theme.pas`,
  `.Components.pas`, `.Pages.pas`/`.Pages.dfm` e `.Http.pas`.
- Testes: `tests/delphi/RhemAliceFood.Desktop.Tests.pas`,
  `RhemAliceFood.Desktop.TestRunner.dpr`, `RhemAliceFood.HttpProbe.dpr`.
- Scripts atualizados: `build-delphi.cmd`, `test-delphi.cmd`, `test-api.ps1`;
  novo `test-desktop.ps1`.
- Web: `package.json`/lock (Playwright e tipos Node para desenvolvimento), `playwright.config.ts`, `tests/browser/app.spec.ts`,
  `tsconfig.browser.json` e referência em `tsconfig.json`. A UI React existente
  foi validada sem alteração de comportamento.
- Documentação: README, arquitetura, design system, plano da fase 2, este relatório,
  `phase-3-planning.md` e ADR-0003.

## Limitações e próximos passos

- Não há cadastro persistido, autenticação, autorização nem política nova de segurança.
  A Etapa 3 depende da aprovação de campos, vínculos, isolamento e contratos.
- A validação de navegador cobre Chrome neste Windows. Safari, Firefox, dispositivos
  físicos, leitores de tela, alto contraste e uma matriz completa de DPI/múltiplos
  monitores ainda exigem validação. O manifesto VCL declara PerMonitorV2, sem que
  isso constitua certificação de todos os controles em todos os DPIs.
- Mapa/gráfico desenhados precisam de revisão específica com tecnologia assistiva
  antes de uso operacional; títulos e estados textuais não substituem essa avaliação.
- Estilos dependem dos arquivos instalados/distribuídos com a aplicação; ausência
  do estilo salvo usa o nativo. A preferência é local ao usuário Windows, não sincronizada.
- A verificação de API é pontual. Não implementa reconexão, prontidão de módulos,
  cache comercial ou trabalho offline com sincronização.
- `npm audit` reportou três alertas na cadeia de desenvolvimento Vitest já existente
  (um moderado e dois críticos). A atualização major indicada pelo npm não foi
  misturada a esta entrega; deve ser tratada em manutenção específica do tooling.

Próximo passo: revisar esta demonstração com usuários e aprovar o refinamento de
empresas/filiais e segurança descrito em `phase-3-planning.md`, antes de migrar
entidades comerciais ou expor seus endpoints.
