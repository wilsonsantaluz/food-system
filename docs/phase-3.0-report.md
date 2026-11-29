# Etapa 3.0 — Primeiro incremento: contratos e organização

Data: 2026-11-28. Este incremento prepara a base de organização, sem CRUD HTTP
comercial. A autorização da Etapa 3 não foi interpretada como funcionamento de
todos os módulos nem como aprovação de exemplos fiscais.

## Implementado

- Domínio de organização com GUID canônico, nome validado, hierarquia,
  estabelecimento com CNPJ opcional, ativo e versão esperada.
- Validação do DV numérico/alfanumérico, usando o vetor oficial `12ABC34501DE35`.
  Nenhuma consulta cadastral externa e nenhuma gravação de dados reais.
- Migração de produção `001_organization`, com três tabelas vazias, FKs,
  índices por pai, versões e instantes UTC. Preservado o mecanismo de SHA-256.
- Modelo relacional de destino, distinguindo tabelas aplicadas de módulos futuros.
- OpenAPI 3.0.3 de organização/sessão com indicação por operação de implementação
  ou planejamento, requisitos de autorização e concorrência otimista.
- Requisitos/regras atualizados pela nova autorização, ADR-0004 e registro das
  aprovações explícitas de sessão e recuperação local assistida.

## Validação efetivamente executada

| Comando | Resultado |
|---|---|
| `scripts\test-delphi.cmd` | Cinco projetos compilados no Delphi Win32 37.0; 28 testes core + 16 desktop passaram |
| `python scripts/test-contracts.py` | 6 verificações passaram: referências, estados de implementação, segurança, CSRF declarado, precondições e IDs únicos |
| openapi-spec-validator 0.9.0 | `docs/openapi.json` válido como OpenAPI 3.0.3; ferramenta instalada somente em `build/tools/openapi` |
| `scripts\test-api.ps1` | Health, 404/405, JSON/request ID, SQLite e cliente Delphi reais passaram |
| `scripts\test-desktop.ps1` | Aplicação VCL real: navegação, filtro, API disponível/indisponível e tema após reabertura passaram |
| `npm test` | 6 testes Vitest passaram |
| `npm run build` | TypeScript estrito e Vite passaram |
| `npm run test:browser` | 4 testes Chrome passaram, incluindo desktop, 768px e 390px |

Os 16 novos testes core cobrem CNPJ, identificadores, hierarquia, versão,
integridade, repetição de migração, UPDATE obsoleto e rollback em SQLite real.
Isso não equivale a teste completo de isolamento/RBAC: os mecanismos da 3.1
ainda não existem neste primeiro incremento.

Para repetir a validação OpenAPI completa opcional:
`python -m pip install --target build/tools/openapi openapi-spec-validator==0.9.0`;
executar `validate` do pacote com o JSON, adicionando esse diretório ao `sys.path`.
As verificações locais em `test-contracts.py` não exigem pacote ou internet.

## Referências e capturas

Consultados README, índice e tokens dos mocks, dashboard, organização e permissões;
os mocks dos demais módulos foram lidos para orientar o modelo de destino.
Foram capturados os três primeiros mocks em Chrome, nos temas claro/escuro.
Capturas reais VCL e React foram regeneradas e preservadas em
`build/evidence/phase-3.0`, junto às saídas dos testes Delphi/API/Desktop.

Esta fatia não altera a UI. As imagens VCL/React são evidência de regressão e não
uma tela funcional de organização. Comparação com os mocks:

- Mantidos sidebar, hierarquia de títulos, superfícies e paleta clara/escura.
- Dashboard VCL ainda apresenta KPIs em duas colunas, enquanto o mock permite
  quatro; refinamento visual previsto nos próximos incrementos.
- Controles, barra de título e seletor de tema são nativos VCL, não HTML incorporado.
- Mock de organização mostra dados fictícios; nenhuma dessas linhas foi inserida
  no banco. Mock de permissões não concede poderes reais nem módulos futuros.
- Gráfico/mapa VCL ainda precisam da avaliação completa de acessibilidade e DPI
  já identificada na Etapa 2.1.

Arquivos de captura: `mock-{dashboard,organization,permissions}-{light,dark}.png`,
`vcl-dashboard-{light,dark}.png`, `vcl-tables-dark.png`, `react-desktop-{light,dark}.png`
e capturas React de 768/390px, entre as demais evidências da execução.

## Arquivos alterados

- `src/delphi/domain/RhemAliceFood.Domain.Organization.pas`.
- `src/delphi/infrastructure/RhemAliceFood.Infrastructure.Schema.pas`.
- `src/delphi/RhemAliceFood.Server.dpr`.
- `tests/delphi/RhemAliceFood.Organization.Tests.pas` e `RhemAliceFood.Tests.dpr`.
- `scripts/test-contracts.py`.
- `docs/openapi.json`, `database-model.md`, `api-contracts.md`, `requirements.md`,
  `business-rules.md`, `security-proposal.md`, `phase-3-planning.md`,
  `phase-3-implementation.md`, ADR-0004 e este relatório.

## Limites e próximo incremento

Nenhuma rota de organização, usuário, catálogo ou preço foi instalada. Apenas
`/health` responde funcionalmente; login/rotas no OpenAPI estão marcados `planned`.
Nenhum cliente lê SQLite. O acesso permanece exclusivamente loopback.

Próxima fatia: validar a biblioteca Argon2id no Delphi instalado, então bootstrap
local, sessões, RBAC e o primeiro CRUD autenticado. Valores de expiração/tentativas
e recuperação já foram aprovados pelo responsável. Unicidade comercial de CNPJ
foi perguntada separadamente e não foi presumida na migração 001.

Alertas de npm audit continuam fora desta tarefa, conforme diretriz expressa.
