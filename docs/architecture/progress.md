# Refatoração arquitetural — progresso

Especificação: "RhemAliceFood — Architectural Refactoring Specification" (fases 0–6).
Uma fase por sessão. Nenhum commit ou push é feito automaticamente.

## Fase 0 — Auditoria e diagnóstico (2026-11-29) — concluída

### Trabalho concluído

- Leitura integral do servidor (Domain, Application, Infrastructure, API, `.dpr`),
  do projeto de testes, dos scripts de build/teste e dos documentos/ADRs relevantes.
- Verificação da regra de dependência por busca nos `uses`.
- Linha de base real de compilação e testes.
- Relatório: [`assessment.md`](assessment.md) (26 achados com arquivo, símbolo,
  linha, evidência, impacto e proposta; pontos fortes a preservar; decisões D1–D11).

### Arquivos alterados

- `docs/architecture/assessment.md` (novo)
- `docs/architecture/progress.md` (novo)

Nenhum código de produção, arquivo de projeto, migração ou banco foi alterado.

### Decisões tomadas

Nenhuma decisão arquitetural foi tomada; as decisões pendentes estão em
`assessment.md` § 8. Recomendações: piloto **Organization**, motor declarativo
**híbrido**, composição **explícita** sem container, medir antes de alterar
transações de autenticação.

### Testes executados e resultados reais

- `scripts\test-delphi.cmd`: **falhou antes de compilar**:
  `F2039 Could not create output file ...\build\delphi\RhemAliceFood.Server.exe`.
  `RhemAliceFood.Server.exe` (PID 13156) e `RhemAliceFood.Desktop.exe` (PID 21476)
  estavam em execução a partir de `build\delphi`. Os processos não foram encerrados.
- Mesma sequência `dcc32` com saída isolada em diretório temporário:
  - Server, AdminTool, Tests, Desktop.TestRunner: compilam, 0 erros, 0 avisos (só hints H2443/H2219).
  - DUnitX core: 59/59 aprovados. DUnitX desktop: 38/38 aprovados.
- Python: `test-contracts` 6/6, `test-security-api` 8/8, `test-organization-api` 8/8,
  `test-catalog-api` 12/12, `test-sample-data` 1/1. Executado contra os binários
  de `build\delphi` e contra binários recém-compilados do `HEAD`, com resultados iguais.
- Web (Vitest/`npm run build`): não executado; sem alterações web.

### Problemas pendentes

- Decisões D1–D11 (`assessment.md` § 8) aguardam o responsável.
- `scripts\build-delphi.cmd` usa um diretório de saída fixo e falha com o app aberto (T-03).
- Pedidos/pagamentos/fiscal/estoque não têm regras aprovadas (D9); NFEServer sem contrato (D10).

### Próxima tarefa (registrada na Fase 0; executada na Fase 1, abaixo)

**Fase 1 — arquitetura alvo e decisões**, após resposta às decisões D1–D6:

1. ADRs: motor declarativo × agregados (substitui parcialmente o ADR-0008),
   contexto transacional por requisição (revisa ADR-0002/0006), Composition Root.
2. Desenho de `Domain.Shared` (`TEntityId`, `TMoney`, `TInstant`, exceções), da
   política de acesso em Application e do contexto de persistência por requisição.
3. Script de verificação de dependências entre camadas (T-02) e teste que congela
   os checksums das migrações publicadas (I-05). Ambos sem alterar comportamento.
4. Plano detalhado do piloto Organization (Fase 3).

## Fase 1 — Arquitetura alvo e decisões arquiteturais (2026-11-29) — concluída

### Decisões aprovadas pelo responsável e onde estão registradas

| # | Decisão | Registro |
|---|---|---|
| D1 | Híbrida: agregados para Product, Price, Menu (e MenuItem); motor só para cadastros simples; contratos preservados | ADR-0011; revisão anotada no ADR-0008 |
| D2 | Organization é o piloto | `organization-refactoring-plan.md` |
| D3 | Contexto de persistência por requisição como objetivo; transações continuam curtas e separadas | ADR-0013 (estágios S0–S3); revisão anotada no ADR-0002 |
| D4 | Políticas de autenticação, sessão, auditoria e concorrência intactas; testes de carga antes de propor mudança | ADR-0013 § 4 e § 7; ADR-0006 inalterado |
| D5 | PoC: Trysil, mORMot 2, FireDAC + mapeadores; Win32; esquema, IDs, otimista, FKs compostas, gatilhos e transações preservados | escopo da Fase 2 (abaixo) |
| D6 | Composition Root explícito, sem container | ADR-0012 |
| D7 | Refatoração gradual | ADR-0012 § 5; plano por passos |
| D8 | Migrações imutáveis; mudanças compatíveis; dados de demonstração preservados | `target-architecture.md` § 6.3; RT-30 |
| D9 | Sem pedidos, pagamentos ou estoque | ADR-0011 § 4 |
| D10 | NFEServer independente; integração após o contrato REST | ADR-0013 § 6 (Outbox como restrição) |
| D11 | Identificadores em inglês | `target-architecture.md` § 1 |

### Decisões técnicas novas que dependem de confirmação

| # | Ponto | Quando decidir |
|---|---|---|
| DA-1 | Aplicar também a Records/Access a verificação permissão × vínculo (hoje só Organization a faz; resultado idêntico para dados gravados pela API) | Fase 5, ao migrar Records/Access para a política única |
| DA-2 | Unificar os dois formatos de auditoria de negação (`organization.access` × `authorization.<perm>`, `actor_id`, `resource_id` concatenado) | depois do piloto; exige ajuste de testes de API |
| DA-3 | Remover de `Infrastructure.Organization` os predicados de sessão/concessão embutidos em cada SQL (equivalência por `BEGIN IMMEDIATE`) | gate do passo P4 |
| DA-4 | Remover o código morto `RhemAliceFood.Domain.pas`/`Domain.Tests.pas` (colide com o nome do novo agregado `TCompany`) | passo P1 |

### Trabalho concluído

- Três ADRs, desenho dos contratos compartilhados, plano do piloto e matriz de riscos.
- Formalização da semântica de autorização a partir das duas implementações SQL
  atuais (`TScopedAuthorizer.GrantSql` e `Infrastructure.Organization.Grant`), incluindo
  o comportamento não óbvio de que um vínculo de instalação não exige empresa/filial ativa.
- Levantamento dos contratos observados de Organization (C-01…C-14). Achados novos:
  - a autenticação duplicada no adaptador (A-07, acrescentado à auditoria);
  - os códigos de erro próprios do módulo (`json_required` 400, `invalid_field` 400);
  - a precedência 401 antes de 400.
- Correção na auditoria: rota `/v1/economic-groups` (não `/v1/groups`).

### Arquivos alterados

- Novos: `docs/adr/0011-hybrid-domain-architecture.md`,
  `docs/adr/0012-composition-root.md`,
  `docs/adr/0013-request-persistence-context-and-transactions.md`,
  `docs/architecture/target-architecture.md`,
  `docs/architecture/organization-refactoring-plan.md`,
  `docs/architecture/risk-and-regression-matrix.md`.
- Alterados: `docs/adr/0002-sqlite-unit-of-work-migrations.md` (seção Revisões),
  `docs/adr/0008-scoped-resources-and-rbac.md` (seção Revisões),
  `docs/architecture/assessment.md` (A-07 e correção de rota),
  `docs/architecture/progress.md`.

Nenhum código de produção, script, projeto Delphi, migração ou banco foi alterado.

### Testes executados

Nenhum teste automatizado foi executado nesta fase: só documentação foi alterada, e
a linha de base da Fase 0 continua válida para o mesmo commit (`8973a8d`). As
afirmações sobre comportamento foram conferidas por leitura do código
(`Api.Organization.pas`, `Application.Organization.pas`,
`Infrastructure.Organization.pas`, `Infrastructure.Records.pas`) e dos testes que
inspecionam `audit_events`.

### Problemas pendentes

- DA-1…DA-4 (acima).
- `AGENTS.md` ainda diz "Delphi 13 Athens" (T-04). É arquivo de instruções do
  projeto; a correção para "Florence" aguarda confirmação do responsável.
- Contrato REST do NFEServer (D10) não disponível.

### Próxima tarefa

**Fase 2 — prova de conceito de ORM** (D5), isolada, sem tocar o banco principal
nem os projetos do produto:

1. Verificar, nas fontes oficiais, licença, releases, manutenção e suporte declarado
   ao Delphi 13 Win32 de Trysil e mORMot 2.
2. Projeto de PoC separado (`poc/orm/`, fora dos `.dpr` do produto), com cópia do
   esquema 001–006 aplicada pelo `TMigrationRunner` em banco temporário.
3. Mesmo cenário para as três alternativas, mapeando records no formato do desenho
   alvo (cópias locais na PoC, já que os tipos do produto só nascem no piloto) sem
   adaptá-los ao ORM: `TEstablishment` (ID texto, FK composta, CNPJ único, `version`) e
   `Price` (gatilho de sobreposição, `amount_cents` Int64). Itens:
   - CRUD com `UPDATE ... WHERE version`;
   - transação com dois repositórios e rollback;
   - listagem paginada e ordenada;
   - consulta com SQL parametrizado próprio;
   - tradução de erros de FK, unicidade e gatilho.
4. Medições: SQL gerado (capturado), alocação/liberação de objetos, tempo por operação.
5. Resultado em `docs/architecture/orm-evaluation.md`, com recomendação. Nenhuma
   integração antes da aprovação.

Em paralelo à Fase 2 ou antes da Fase 3, pode ser executado o passo **P0** do plano
do piloto (rede de segurança: checksums, verificador de dependências, caracterização
e linha de base de carga), porque ele não altera código de produção.

## Fase 2 — ORM: Trysil adotado (2026-11-29) — concluída

Por decisão do responsável, a avaliação comparativa foi interrompida e o Trysil foi
adotado diretamente (ADR-0014). mORMot 2 não foi avaliado além da verificação inicial:
licença MPL/GPL/LGPL, `ID` Int64 obrigatório e binários SQLite estáticos à parte.

### Trabalho concluído

- Spike isolado (banco temporário, migrações 001–006 reais) comprovou, com execução,
  inserção com UUID + `rowid`, busca parametrizada, UPDATE com versão (1→2), versão
  obsoleta rejeitada (`ETConcurrentUpdateException`), FK (`ekFKViolated`), rollback
  conjunto Trysil + SQL próprio, paginação/ordenação/contagem.
- CRUD de grupos, empresas e estabelecimentos reescrito com Trysil.

### Arquivos alterados

- Novos: `src/delphi/infrastructure/RhemAliceFood.Infrastructure.Persistence.Trysil.pas`,
  `dependencies/trysil.lock.json`, `scripts/prepare-trysil.ps1`, `docs/adr/0014-trysil-orm.md`.
- Alterados: `src/delphi/infrastructure/RhemAliceFood.Infrastructure.Organization.pas`,
  `src/delphi/RhemAliceFood.Server.dpr`, `RhemAliceFood.Server.dproj`,
  `tests/delphi/RhemAliceFood.Tests.dpr`, `scripts/build-delphi.cmd` (caminhos do Trysil,
  saída configurável por `RHEMALICE_FOOD_BUILD_DIR`), `scripts/test-delphi.cmd`,
  `dependencies/THIRD-PARTY.md`, este arquivo.

### Testes executados (saída isolada, app do usuário em execução)

- `scripts\test-delphi.cmd`: Server, AdminTool, Desktop, Tests compilam, 0 erros e 0 avisos;
  DUnitX core 59/59, desktop 38/38.
- Python contra o novo `Server.exe`: organization 8/8, security 8/8, catalog 12/12,
  sample-data 1/1, contracts 6/6.

### Próxima tarefa

Migrar para o Trysil, pelo mesmo padrão, o próximo módulo que for alterado
(Catalog: produtos, categorias e unidades), mantendo os testes de API como contrato.

## Reestruturação no estilo Entity Framework (2026-11-29) — concluída

Pedido do responsável: pastas e camadas como nos projetos C#/EF, sem arquivos soltos
nem SQL escrito à mão nos repositórios.

### Trabalho concluído

- Server reorganizado em `Domain/{Entities,ValueObjects,Exceptions,Interfaces,Rules}`,
  `Application/{Services,DTOs,Interfaces}`, `Infrastructure/{Context,Migrations,Repositories,Security}`,
  `Api/Controllers`, `Bootstrap` (mapa em `docs/architecture.md`). Units renomeadas pela
  pasta, com `git mv` (histórico preservado).
- Organization no padrão completo: entidades Trysil com regras, interfaces de repositório
  no Domain, `TRepository<T>` genérico sem SQL, `TAppDbContext` por requisição,
  serviço sobre interfaces, três controllers e `SessionsController` extraído do servidor.
- Composition Root (`Bootstrap.DependencyInjection`) instancia controllers, serviços e
  repositórios; factories saíram da Infrastructure.
- Código morto removido: `RhemAliceFood.Domain.pas` e seu teste (DA-4).
- Contratos HTTP, esquema, migrações, checksums e dados de exemplo inalterados.

### Testes executados

- `scripts\test-delphi.cmd`: todos os projetos compilam, 0 erros e 0 avisos;
  DUnitX core 65/65 (inclui 8 novos de repositório Trysil em SQLite temporário),
  desktop 38/38.
- Python: organization 8/8, security 8/8, catalog 12/12, sample-data 1/1, contracts 6/6.
- `scripts/sample-data.py` com o novo destino gera arquivo idêntico ao versionado.

### Ainda com SQL próprio (próximas migrações para entidades, um módulo por vez)

- `Repositories.Records` (motor declarativo: categorias, unidades, produtos, cardápios,
  preços, ambientes, mesas) — próximo: Catalog (Category, Unit, Product).
- `Repositories.Access` e `Repositories.Identity` (usuários, perfis, sessões).
- `Repositories.Audit` e `Security.OrganizationAccess` ficam em SQL por decisão (ADR-0014).

## Consolidação da infraestrutura (2026-11-29) — concluída

Decisões do responsável: Horse + HTTP.sys (ADR-0015), Firebird 5 Embedded (ADR-0016),
autenticação sem lock global e `last_used_at` a cada 60 s, Linux/Docker futuro (epoll).

### Implementado

- Horse 3.3.16 (provider HTTP.sys embutido); Indy removido do servidor. Middlewares:
  contexto/Request ID, erros no envelope do contrato (inclui 404/405 do roteador),
  limites de corpo (413), Host/Origin/CORS configuráveis, React estático (SPA, cache,
  path traversal), escopo de serviços por requisição em `Req.Services`, log em arquivo.
- Controllers Sessions, EconomicGroups, Companies, Establishments, Access e Records no
  Horse, com URLs, payloads, status, ETags e códigos de erro preservados.
- `TServerHost` compartilhado por console e serviço do Windows (`--service <nome>`);
  `scripts/install-service.ps1` (início automático, LocalSystem, reinício após falha).
- Configuração `RhemAliceFood.Server.ini` + `RHEMALICE_FOOD_*` (bind, porta, hosts, origens,
  WebRoot, TrustProxy, DataDir, LogDir). Desktop `RHEMALICE_FOOD_API_URL`; web `VITE_API_BASE_URL`.
- Firebird 5 Embedded: esquema baseline, Trysil FirebirdSQL, repositórios portados,
  `AdminTool import-sqlite`, `DbProbe` para testes. Banco de demonstração importado
  (24 tabelas, nenhuma diferença; SQLite preservado ao lado).
- `Authenticate` sem lock global; 503 `database_busy` para conflito de lock.
- Docs: ADR-0015, ADR-0016, revisões ADR-0006/0014, `architecture.md`, `deployment.md`,
  `module-development-guide.md`, AGENTS.md (Florence, sem Indy), CLAUDE.md, THIRD-PARTY.md.

### Testes (build oficial em `build\delphi`)

- `scripts	est-delphi.cmd`: todos os projetos compilam; DUnitX core 65/65, desktop 38/38.
- Python: contracts 6/6, security 8/8, organization 8/8, catalog 12/12, sample-data 1/1,
  server-infra 14/14 (LAN real com bind 0.0.0.0, CORS, SPA, limites, rollback, UTF-8,
  shutdown gracioso, serviço do Windows com restart preservando sessão, carga).
- Carga (32 clientes, 3600 req mistas): 0 falhas (SQLite: ~2% de 500). Handles
  1302→1374→1427→1427, threads 86→91, memória privada 153→171 MB com platô entre as últimas
  rodadas. Throughput medido 69 req/s incluindo as pausas de medição (PowerShell); o
  número sem medição não foi isolado.
- Web: Vitest 16/16, `npm run build` OK. `.dproj` do servidor compila pelo MSBuild.

### Limitações conhecidas

- HTTP.sys: escutar fora do localhost sem elevação exige `netsh http add urlacl`.
- IP remoto de clientes IPv6 aparece como 127.0.0.1 (Horse 3.3.16).
- Migrações Firebird não são atômicas por lote (DDL exige COMMIT); falha não é registrada.
- HTTPS por reverse proxy ou `netsh http add sslcert` (não automatizado).
- Motor declarativo (Records) ainda atende Category, Unit, Product, Price, Menu e Floor;
  a migração desses módulos para entidades Trysil não foi feita nesta sessão.
- Build Linux (epoll, libfbclient.so, sem Vcl.SvcMgr) não implementado.

### Próxima ação exata

1. Primeira funcionalidade comercial: **comandas/pedidos de mesa** (abrir comanda por mesa,
   lançar itens com preço vigente do `menu-view`, fechar), como módulo novo pelo
   `module-development-guide.md`, depois de aprovadas as regras de negócio (D9).
2. Em paralelo, quando tocados: Product/Price/Menu do motor declarativo para entidades
   Trysil (ADR-0011), começando por Category (cadastro simples de referência).

## Fiscal (etapa 2) e importação do Consumer (2026-11-30) — em andamento

Feito (commit abaixo): migração 007 (`establishment_fiscal`, `product_fiscal`, permissões
`fiscal.read/write`); recurso `product-fiscal` (tipo `fkDigits`); parâmetros fiscais da filial
(`GET|PUT /v1/establishments/{id}/fiscal-settings`, `PUT .../certificate`) com CSC, PFX e senha
cifrados por DPAPI e certificado validado pelo crypt32; `AdminTool import-consumer <FDB>`
(substitui o catálogo da empresa de exemplo; lê só uma cópia do arquivo).
Testes: build isolado OK; DUnitX core 65/65, desktop 38/38; Python contracts 6, security 8,
organization 8, catalog 12, sample-data 1, server-infra 14, fiscal 3 (todos OK); importação
validada em banco descartável (136 produtos, 540 preços, 136 fiscais, repetível; menu-view OK).

Próxima ação exata:
1. (feito) Suítes Python com `RHEMALICE_FOOD_BUILD_DIR` (contracts, security, organization,
   catalog, sample-data, server-infra, fiscal) e corrigir o que falhar.
2. (feito) Build oficial `scripts\test-delphi.cmd` em `build\delphi` (DUnitX OK).
3. (feito 2026-11-30, backup `rhemalice-food.pre-consumer.fdb.bak`) No banco real: `RhemAliceFood.AdminTool.exe import-consumer "%LOCALAPPDATA%\RAL Tecnologia\CreateInstall\CONSUMER.FDB"`
   (confirmação `IMPORTAR CONSUMER`). O servidor antigo não abre o banco depois da migração 007:
   usar o build novo.
4. (feito) Aba "Fiscal (NFC-e)" em Organização no Desktop (filial do cabeçalho; CSC e PFX só
   de escrita). Web não recebe a tela: é só operacional. Próximo: conferir a aba visualmente,
   depois ACBr fixado (etapa 1 do plano fiscal) e emissão NFC-e em homologação (precisa do
   certificado A1 de teste e do CSC de homologação do responsável).

## Fiscal (etapa 1 e início da 3): ACBr fixado e status da SEFAZ (2026-11-30)

Feito: ACBr trunk2 r49437 (LGPL) baixado por HTTP do SVN oficial e conferido por hash
(`dependencies/acbr.lock.json`, `scripts/prepare-acbr.py`, ADR-0017). Compila no Delphi 13
Win32 com WinCrypt + WinHTTP + MSXML, sem OpenSSL. `IFiscalProvider` na Application e
`TAcbrFiscalProvider` na Infrastructure. `GET /v1/establishments/{id}/fiscal/status`
(permissão `fiscal.read`): segredos decifrados só em memória, fora da transação; falha da SEFAZ
devolve `502 fiscal_provider_unavailable` e o detalhe vai só para o log. Os schemas XSD vão
para `<saída>\fiscal\schemas\NFe`.
Testes: DUnitX 65/65 e 38/38; `test-fiscal-api.py` 4/4. Com o certificado autoassinado, a
homologação de NFC-e de SP respondeu HTTP 403, que é o esperado.
Banco do gb_dfe: o `Api_Nfe.mdf` que sobrou só tem `Api_Users`, sem a tabela `emitente`. Os
dados das empresas se perderam; restam 3 `.pfx` sem as senhas.

Próxima ação exata:
1. Responsável: certificado A1 ICP-Brasil (próprio, de teste ou de cliente com autorização) e
   CSC/ID de homologação da UF. Cadastrar pela aba Fiscal e testar `GET .../fiscal/status`
   (esperado: 107).
2. Montar a NFC-e a partir de um pedido de teste (itens com `product-fiscal`), validar no
   XSD, assinar e autorizar em homologação; depois cancelamento e inutilização.
3. Módulo de comandas e pagamentos, depois de aprovadas as regras (D9). Emissão automática
   ao quitar a comanda.

## Comandas e perfis tributários (2026-11-30) e estudo do Consumer

Feito (commit 7ae38c8): migração 008 com perfis tributários, comandas, itens, pagamentos e as
tabelas de documento fiscal. API `/v1/establishments/{id}/orders`. `test-orders-api.py` 2/2;
todas as suítes passam.
O responsável pediu paridade com o módulo de pedidos e caixa do Consumer. O estudo e o plano
em 8 fases estão em `docs/proposals/consumer-orders-study.md`.

Próxima ação (cumprida abaixo): seguir `docs/architecture/phase-handoff.md` (Fase 1, caixa).
Plano anterior (mantido para histórico): fase 1 (caixa) do estudo: migração 009, API e testes; depois formas de
pagamento cadastráveis e fiado. Em seguida, emissão, consulta, retransmissão, cancelamento e
inutilização da NFC-e (provider ACBr já fixado; referência de preenchimento: `AlimentarNFCe`
do exemplo oficial r49437).

## Pedidos/caixa — Fase 1: caixa (2026-11-30)

Feito: migração 009 (`cash_sessions`, `cash_session_totals`, `cash_movements`,
`order_payments.cash_session_id`, permissões `cash.operate`/`cash.manage`). API
`/v1/establishments/{id}/cash-sessions` (abrir, atual, ler, listar por data, suprimento e
sangria, fechamento cego com If-Match). O pagamento da comanda exige o caixa aberto do
operador (409 `cash_not_open`) e lança recebimento e troco no caixa. Corrigido também o
defeito da 008: códigos de permissão gravados com espaços à direita, que impediam criar
perfis com `orders.*`, `payments.*` e `fiscal.emit|cancel` pela API.
Testes (build isolado): DUnitX núcleo 69/69 (4 novos do caixa), Desktop 38/38; Python
contracts, security, organization, catalog, sample-data, server-infra, fiscal, orders e
cash (novo, 2 testes) OK. CX-05 (dia de operação) adiado; detalhes no `phase-handoff.md`.

Próxima ação (cumprida abaixo): seguir `docs/architecture/phase-handoff.md` (Fase 2, formas de
pagamento e fiado), uma sessão por fase.

## Pedidos/caixa — Fase 2: formas de pagamento (2026-11-30)

Feito: migração 010 (`payment_methods` por empresa, com as 12 formas do Consumer
pré-cadastradas nas empresas existentes e, por gatilho, em toda empresa nova;
`order_payments.payment_method_id`, `fiscal_code` e `note`; `cash_movements.method` e
`cash_session_totals.method` passam a guardar o id da forma; permissões
`payment_methods.read`/`payment_methods.write`). Recurso declarativo
`/v1/companies/{id}/payment-methods`. O pagamento recebe `payment_method_id` (forma ativa da
empresa, referência obrigatória quando a forma exige, troco só onde `allows_change`) e
`note`. O fechamento do caixa conta por `payment_method_id`. Fiado existe como forma
(`on_account`), mas responde 422 `customer_required` até a Fase 3.
Testes (build isolado): DUnitX núcleo 70/70 (1 novo); Python contracts, security,
organization, catalog, sample-data, server-infra, fiscal, orders (3, 1 novo) e cash OK.

Próxima ação (cumprida abaixo): seguir `docs/architecture/phase-handoff.md` (Fase 3, clientes,
que fecha o fiado), uma sessão por fase.

## Pedidos/caixa — Fase 3: clientes e fiado (2026-11-30)

Feito: migração 011 (`customers` e `customer_addresses` por empresa, `customer_ledger` com
saldo por lançamento, `order_payments.customer_id`, `cash_movements.customer_id`, permissões
`customers.read`/`customers.write`). Recursos declarativos `/v1/companies/{id}/customers`
(busca `?q=` em nome, telefones e documento; CPF/CNPJ validado e único na empresa) e
`/v1/companies/{id}/customer-addresses` (um principal ativo por cliente). Atendente vinculado
só à filial também cadastra clientes (`BranchWrite`). Fiado: o pagamento em forma
`on_account` exige `customer_id`, respeita o limite (422 `credit_limit_exceeded`) e lança o
débito sem movimento de caixa. Extrato em `GET /v1/companies/{c}/customers/{id}/account`;
recebimento em `POST /v1/establishments/{e}/customers/{id}/receipts`, que entra no caixa
aberto na forma usada.
Testes (build isolado): DUnitX núcleo 78/78 (8 novos), Desktop 38/38; Python contracts,
security, organization, catalog, sample-data, server-infra, fiscal, orders, cash e
customers (novo, 2 testes) OK.

Próxima ação (cumprida abaixo): seguir `docs/architecture/phase-handoff.md` (Fase 4, delivery e
retirada), uma sessão por fase.

## Pedidos/caixa — Fase 4: delivery e retirada (2026-11-30)

Feito: migração 012 (`delivery_zones` por filial, canais `pickup` e `delivery` em `orders`,
dados de entrega copiados no pedido, `order_stages`, permissões `delivery_zones.*`). Recurso
declarativo `/v1/establishments/{id}/delivery-zones`. Abertura com cliente, endereço, região
(taxa e tempo estimado), agendamento, entregador, atendente, observação e "finalizar ao
pagar"; `POST .../orders/{id}/details` (If-Match) altera esses dados com a comanda aberta;
`POST .../orders/{id}/stage` avança as etapas (iniciado, preparando, pronto, em rota,
entregue ou retirado). A taxa de entrega entra no total, fora da base da taxa de serviço.
Retirada e entrega usam o cardápio e os preços do canal `delivery`.
Testes (build isolado): DUnitX núcleo 85/85 (7 novos), Desktop 38/38; Python contracts,
security, organization, catalog, sample-data, server-infra, fiscal, orders, cash, customers e
delivery (novo, 3 testes) OK.

Próxima ação (cumprida): Fase 5, complementos e perguntas (ver `../phase-5-report.md`).
As telas da Fase 5 foram depois trocadas para os componentes Rhem (commit "Telas da Fase 5 no
padrao").

## Pedidos/caixa — Fase 6: impressão por setor (2026-11-30)

Feito: migração 014 (`production_sectors`, `sector_categories`, `print_jobs`, permissões
`production_sectors.*` e `print_jobs.*`); recursos declarativos `production-sectors` e
`sector-categories`; o envio à produção gera um trabalho por setor (só com setor ativo na filial);
rotas `print-jobs` (listar, ler, resultado, reimprimir) e `orders/{id}/print` (produção, pré-conta,
comprovante). Desktop: tela Impressão (fila com prévia, F5, automático; setores; categorias) e
ESC/POS por spooler ou rede. Migração 015 corrige `utc_now()` (gravava hora local com Z).
Testes (build isolado): DUnitX núcleo 94/94 (4 novos), Desktop 39/39 (1 novo); Python contracts,
security, organization, catalog, sample-data, server-infra, fiscal, orders, cash, customers,
delivery, options e printing (novo, 2 testes) OK; capturas em dois temas.
Banco real e build oficial **não** atualizados (014 e 015 pendentes; ver `phase-handoff.md`).

Próxima ação (cumprida abaixo): Fase 7, rachar conta e senha.

## Pedidos/caixa — Fase 7: rachar conta e senha (2026-11-30)

Feito: migração 016 (`payment_items`, `orders.call_number`, `order_counters.last_call`); divisão
em N partes (FC-05) e valor proporcional dos itens em `POST .../orders/{id}/split`; pagamento por
item (sem quitar o mesmo item duas vezes); senha automática no balcão e na retirada, editável e
impressa. Desktop Pedidos: senha, itens marcáveis, dividir conta, valor dos itens, pré-conta e
comprovante.
Testes (build isolado): DUnitX núcleo 97/97 (3 novos), Desktop 39/39; Python contracts, security,
organization, catalog, sample-data, server-infra, fiscal, orders, cash, customers, delivery,
options, printing e split (novo, 2 testes) OK.
Banco real e build oficial **não** atualizados (013 a 016 pendentes).

Próxima ação exata: seguir `docs/architecture/phase-handoff.md` (Fase 8, NFC-e completa), uma
sessão por fase.

## PWA de autoatendimento — Fases 9.0 e 9.1 (2026-12-01)

Documento de passagem: [`pwa-phase-handoff.md`](pwa-phase-handoff.md) (matriz de reconciliação,
decisões, planos 9.2–9.6, testes).

- **9.0:** estado real reconciliado com os fontes (HEAD `3ddb4ac`, sem alterações locais). A Fase 8
  (NFC-e, migração 017) está implementada pelo responsável e aguarda homologação SEFAZ (standby).
  Clientes: API completa, mas o Desktop não tem tela de cadastro/consulta (pendência pontual).
  TEF/Pix: plano registrado; ACBr r49437 tem checkout só de NFC-e.
- **9.1:** `src/web` reorganizado em `apps/admin` (cliente existente, preservado), `apps/tablet`,
  `features/{pwa,terminals}` e `shared/{api,theme,hooks,components}`; React Router, MUI, TanStack
  Query, `vite-plugin-pwa` (manifesto, ícones, SW só com estáticos, atualização controlada).
  Servidor: MIME de `.webmanifest`/`.json` no `StaticFiles`.
- Testes: tsc OK; Vitest 27/27; build OK; Playwright 11 aprovados + 4 pulados (exigem API semeada);
  build Delphi isolado OK; `test-server-infra.py` 15/15. Outras suítes Python e DUnitX não
  reexecutadas (sem mudança de regra).

Próxima ação exata: Fase 9.2 (terminais e pareamento) pelo `pwa-phase-handoff.md`, em sessão nova.

## PWA de autoatendimento — Fase 9.2: terminais, pareamento e autenticação (2026-12-01)

Detalhes em [`pwa-phase-handoff.md`](pwa-phase-handoff.md) ("9.2 — como ficou").

- Migração 018 (`table_terminals`, credenciais e códigos de pareamento só com hash; permissões
  `terminals.read/write`). API administrativa `/v1/establishments/{e}/table-terminals` e API do tablet
  `/v1/tablet/{pairing,terminal,logo}` com cookie HttpOnly, CSRF por cabeçalho, origem e transporte
  controlados (`TabletAllowHttp` explícito para HTTP na rede local).
- Desktop: aba Terminais em Salão e mesas. React: pareamento real na `/tablet/pair`, logotipo,
  atualização da PWA sem participação do consumidor, proxy do Vite liberando só `/v1/tablet/`.
- Decisão do responsável registrada no [ADR-0018](../adr/0018-self-hosted-web-and-native-https.md):
  servidor autocontido (React e PWA pelo próprio `Server.exe`) e HTTPS nativo do HTTP.sys na 9.6.
- A 018 foi aplicada no banco real em 2026-12-01 (build oficial refeito com os apps fechados).

Próxima ação exata: Fase 9.3 (cardápio digital real) pelo `pwa-phase-handoff.md`, em sessão nova.

## PWA de autoatendimento — Fase 9.3: cardápio digital real (2026-12-01)

Detalhes em [`pwa-phase-handoff.md`](pwa-phase-handoff.md) ("9.3 — como ficou"). Sem migração.

- API do tablet (cookie do terminal, sem permissão de catálogo): `GET /v1/tablet/menu` (menu-view do
  salão da filial da credencial, um item por produto), `GET /v1/tablet/products/{id}/options`
  (order-options só de produto com preço no cardápio vigente) e `GET /v1/tablet/product-images/{id}`
  (só a imagem exibida de produto do cardápio vigente). OpenAPI atualizado.
- React: `/tablet/menu` com busca sem acentos, categorias, cards com foto, item sem preço como
  "Indisponível", detalhe com perguntas/complementos e estados de carregando, vazio, sem resultado e
  erro; credencial revogada volta ao pareamento.
- Desktop sem mudança: preços, cardápios, disponibilidade, imagens e complementos já são mantidos nas
  telas existentes e valem para o tablet na próxima consulta (polling de 1 min).

Próxima ação exata: Fase 9.4 (carrinho e envio de pedidos) pelo `pwa-phase-handoff.md`, em sessão nova.

## PWA de autoatendimento — Fase 9.4: carrinho, personalização e envio de pedidos (2026-12-01)

Detalhes em [`pwa-phase-handoff.md`](pwa-phase-handoff.md) ("9.4 — como ficou").

- Migração 019: `tablet_order_submissions` (idempotência por terminal + hash do conteúdo), origem e
  submissão em `order_items`, terminal como autor em `print_jobs`.
- API do tablet: `GET /v1/tablet/attendance`, `POST /v1/tablet/orders/submissions` (lote transacional e
  idempotente sobre `TOrderService`, mesma comanda e mesma fila de produção do Desktop; preços sempre do
  servidor, mudança de preço = 409 com nova confirmação), `GET /v1/tablet/orders/submissions/{key}`;
  fotos com ETag/304 após conferir a credencial. OpenAPI atualizado.
- Desktop: coluna Origem nos itens e atualização periódica controlada da tela Pedidos.
- React: detalhe com escolhas, quantidade e observação; carrinho em memória preso ao atendimento;
  revisão, envio, sucesso, falha, recuperação por chave e mudança de preço; temas claro/escuro,
  landscape e portrait.
- Testes: DUnitX 112/112 e 39/39; Python (novo `test-tablet-orders-api.py` 5/5 e regressão completa);
  Vitest 66/66; build; Playwright 19/19 com API real; capturas em `build/evidence`.
- A 019 foi aplicada no banco real em 2026-12-01 (build oficial refeito, servidor reiniciado).

## PWA de autoatendimento — Fase 9.5: consumo, conta e chamados da mesa (2026-12-01)

Detalhes em [`pwa-phase-handoff.md`](pwa-phase-handoff.md) ("9.5 — como ficou").

- Migração 020: `service_requests` (garçom, conta, ajuda; um aberto por tipo e mesa) e permissões
  `service_requests.read/write`.
- API: `GET /v1/tablet/attendance` com itens e totais oficiais e os chamados da mesa; chamados do tablet
  (criar com o atendimento visto, cancelar o pendente) e do funcionário (listar, confirmar, resolver).
  OpenAPI atualizado.
- Desktop: o sino do cabeçalho virou a central de chamados (contador, aviso sonoro, modal com Vi o
  chamado/Resolver).
- React: "Meus pedidos", "Minha conta", "Chamar atendente", boas-vindas; consulta com recuo e volta às
  boas-vindas quando a comanda termina.
- Testes: DUnitX 113/113 e 39/39; Python (novo `test-tablet-attendance-api.py` e regressão); Vitest 73/73;
  build; Playwright 19/19 com API real.
- Banco real migrado até a 020 em 2026-12-01 (build oficial refeito; servidor em execução).

Próxima ação exata (cumprida abaixo): Fase 9.6 (implantação, HTTPS e rede) pelo `pwa-phase-handoff.md`.

## PWA de autoatendimento — Fase 9.6: implantação, HTTPS nativo e rede (2026-12-01)

Detalhes em [`pwa-phase-handoff.md`](pwa-phase-handoff.md) ("9.6 — como ficou"). Sem migração.

- Servidor autocontido (ADR-0018 implementado): HTTPS nativo do HTTP.sys numa segunda porta do mesmo URL
  group, sem alterar o Horse; TLS detectado na requisição (cookie `Secure`, `https_required`, mesma origem);
  pasta `web` publicada automaticamente, MIME próprio, redirecionamento de páginas HTTP→HTTPS na rede e CA
  interna em `/rhemalice-food-ca.crt`.
- `scripts/install-server.ps1` (serviço, Program Files/ProgramData, CA + certificado, `netsh sslcert`, URL ACL,
  firewall; `-Uninstall` reversível) e `scripts/publish-web.ps1` (troca só o frontend).
- Diagnóstico `GET /v1/establishments/{e}/deployment` e modal **Rede e tablets** no Desktop (situação,
  pendências, endereço e QR Code da PWA e da CA, teste HTTPS). Aviso de conexão sem HTTPS no pareamento.
- `docs/deployment.md` reescrito: instalação, HTTPS, CA no Android, domínio próprio, quiosque, recuperação.
- Testes: DUnitX 115/115 e 39/39; `test-https.py` 7/7 (novo); `test-server-infra.py` 18/18; regressão Python;
  Vitest 74/74; build web; Playwright 19/19; capturas da modal em claro/escuro. Instalador não executado de ponta a ponta nesta
  máquina (bloqueado pela política da sessão); sem tablet Android real.

Próxima ação anterior: homologação da Fase 9 no restaurante (roteiro em `pwa-phase-handoff.md`).

## Fase 9.7 — abertura do atendimento pelo garçom (2026-12-01)

Autorizada nesta conversa. O plano de execução e os critérios de aceite estão em
[`pwa-phase-handoff.md`](pwa-phase-handoff.md), com a decisão arquitetural em
[`ADR-0019`](../adr/0019-tablet-attendance-start.md).

- Escolhas confirmadas: PIN individual; mesa já aberta pode ser continuada/assumida pelo garçom
  autenticado; digitação manual do código curto impresso (sem QR/câmera).
- Objetivo: tablet cadastrado por filial, sessão temporária de mesa iniciada pelo funcionário,
  atendente associado à comanda e liberação ao encerrar/pagar.
- Ainda não implementada nesta revisão: migração, configuração de PIN/código, API, telas e testes.
  (Implementada na sequência; ver a seção seguinte.)
- Limite de escopo registrado: rastrear o responsável para controle de gorjeta; cálculo,
  distribuição e pagamento de gorjetas permanecem sem regra aprovada.

Próxima ação: executar integralmente a Fase 9.7 conforme o plano e critérios de aceite no handoff.

## PWA de autoatendimento — Fase 9.7: início do atendimento pelo garçom (2026-12-01/02)

Detalhes em [`pwa-phase-handoff.md`](pwa-phase-handoff.md) ("9.7 — como ficou") e decisão no
[`ADR-0019`](../adr/0019-tablet-attendance-start.md). Implementação **não commitada** (aguardando
validação do responsável).

- Migração 022: terminal da filial sem mesa obrigatória; código curto da mesa e PIN individual do
  funcionário só como hashes (SHA-256 de lookup + Argon2id para o PIN); sessão temporária de mesa
  (terminal, funcionário, comanda, mesa) com um atendimento ativo por terminal.
- Aplicação/API: `POST|GET /v1/tablet/session` (PIN + código da mesa; abre ou assume a comanda de
  salão, registra o atendente, encerra a sessão anterior, auditoria, limite por IP, CSRF/HTTPS);
  `POST /v1/establishments/{e}/tables/{id}/access-code` (`floor.write`); `PUT|DELETE
  /v1/users/{id}/pin` (`users.write`, `has_pin` nas leituras). Sessão ativa manda na mesa dos fluxos
  9.3–9.5; sem sessão e sem mesa fixa, 409 `attendance_required`. Terminais antigos continuam no
  modo legado (mesa fixa) sem perder credencial. OpenAPI atualizado.
- Desktop: mesa fixa opcional nos terminais; cartão do código da mesa em Mesas; botão de PIN em
  Usuários, ambos `.pas`/`.dfm`.
- PWA: tela de início (PIN + código da mesa), consulta da sessão a cada 15 s, retorno ao início
  quando a comanda é encerrada/paga e “Sem mesa” no cabeçalho; Vitest e Playwright atualizados.
- Testes: DUnitX 125/125 e 40/40; `test-tablet-session-api.py` 4/4; regressão Python completa
  (incluindo server-infra 18/18 e https 7/7); Vitest 77/77; build web; Playwright 20/20 (novo
  cenário real do início pelo garçom); captura da aba Terminais no Desktop.
- Pendências: validação e commit; 022 **não** aplicada no banco real; tablet Android real e
  homologação no restaurante; cálculo/distribuição de gorjetas fora de escopo.

## Consolidação funcional e visual do Desktop (2026-12-02)

Detalhes, checklist e pendências em
[`desktop-consolidation.md`](desktop-consolidation.md). Sem alteração de backend, migrações ou
contratos da API.

- `TGridCrudController` padronizado: consulta com editor oculto; Novo/Editar/duplo clique abrem a
  edição; seleção simples não abre; Cancelar restaura a consulta; Salvar só fecha após confirmação.
- Clientes virou tela independente no grupo **Gestão**, com grid maximizado, editor embutido e
  endereços; o botão dentro do Catálogo foi removido.
- Usuários/perfis reorganizados em área própria, com seção de PIN (situação, gerar, redefinir,
  revogar) e modal de exibição única.
- Menu lateral reorganizado em **Operação**, **Catálogo** e **Gestão**, sem sobreposição.
- Editores de Mesas, Itens de cardápio e Estabelecimentos corrigidos para não cortar campos nem
  o rodapé; métricas/abas são ocultadas durante a edição.
- Testes: compilação Delphi concluída; DUnitX 125/125 e 40/40; homologação de clientes, usuários,
  perfil, vínculo e PIN pela interface real; capturas em `build/evidence/desktop-consolidation/`.
- Pendente: capturas no tema claro, resolução reduzida/High DPI, fluxo visual no tablet e
  aprovação visual do responsável antes de release.

## Release 0.9.20 publicada (2026-12-03)

Consolidação dos CRUDs, Clientes, usuários/PIN, navegação e barras de ações do Desktop.
Artefatos assinados gerados em `build\releases\` e publicados no servidor de releases;
`latest.json` público confirmado na versão 0.9.20 com SHA-256 do pacote e do Setup conferidos.
Notas em [`release-0.9.20.md`](../release-0.9.20.md).

## Release 0.9.21 publicada — pacote sem fontes (2026-12-03)

A 0.9.20 levou `.dfm` do Desktop e `.drc` da galeria no ZIP. `publish-release.ps1` passou a
excluir fontes e artefatos de compilação; `test-release.py` verifica o pacote. A 0.9.21 foi
gerada, publicada e o `latest.json` público confirma a versão e o SHA-256 do pacote.
Notas em [`release-0.9.21.md`](../release-0.9.21.md).

## Release 0.9.22 publicada — edição de mesas e código pelo grid (2026-12-03)

- Editar mesa (menu de contexto e duplo clique) passou a chamar `EditRecord`; antes apenas focava
  o campo e não carregava o registro no editor.
- Ação de linha **Gerar código da mesa** adicionada ao grid, abrindo a mesa e gerando o código
  curto no editor. Menus de ambientes/mesas receberam ícones.
- Validação pela interface: edição persistida e código gerado (`SVN-V5J`); DUnitX 125/125 e 40/40.
- 0.9.22 gerada, publicada e confirmada pelo `latest.json` público.

## Release 0.9.23 publicada — Glow.vsf alinhado ao Rhema (2026-12-03)

- `styles/Glow.vsf` versionado com Segoe UI 9, face #1F2937 e texto #F3F4F6; o build sobrescreve
  o VSF do Redist com esse arquivo.
- `StyleSource` normaliza estilo da fonte, cor do objeto raiz dos menus e texto normal/ativo/desabilitado.
- Verificação: `menu=Segoe UI 9 style=0`, `popup=Segoe UI 9`, `btnface=#1F2937`; captura em
  `build/evidence/desktop-style/01-menu-glow.png`. 0.9.23 publicada e conferida pelo manifesto.

## Release 0.9.24 publicada — menu em negrito (2026-12-03)

- Menu e popup passaram a Segoe UI 9 negrito, alinhados ao cabeçalho do `TRhemDataGrid`;
  estados normal/selecionado/hot/desabilitado e `Screen.MenuFont` atualizados.
- `styles/Glow.vsf` regenerado (`menu=Segoe UI 9 style=1`) e 0.9.24 publicada com SHA-256 conferido.

## Release 0.9.25 publicada — diálogos Rhema reutilizáveis (2026-12-03)

- `TRhemDialog` substitui MessageDlg/InputQuery/ShowMessage no Desktop e nos componentes visuais.
- Modal único com card, ícone semântico, título, mensagem, barra de ações e entrada opcional
  (até quatro campos); variantes info/sucesso/aviso/erro/pergunta.
- Capturas reais no tema escuro em `build/evidence/desktop-dialog/`; DUnitX 125/125 e 48/48.
- 0.9.25 publicada e SHA-256 conferido com o manifesto.

## Release 0.9.26 publicada — código da mesa é a identificação do cadastro (2026-12-03)

- Removida a geração aleatória/hash do código da mesa. O tablet autentica a mesa pelo
  `identification` cadastrado (normalizado em maiúsculas), estável até ser editado no cadastro.
- Desktop mostra o código a partir da identificação, sem botão de geração; PWA aceita o código
  livre (até 20 caracteres). A rota legada `access-code` devolve a identificação atual.
- Duplicidade de identificação na filial é detectada como ambígua e recusada até correção.
- Testes: `test-tablet-session-api.py` 9/9; Vitest 77/77; DUnitX 125/125 e 48/48.
- 0.9.26 publicada e SHA-256 conferido.

## Release 0.9.27 publicada — grid bloqueado na edição e estado persistente (2026-12-03)

- Enquanto um cadastro está em Novo/Editar, o grid, a barra de consulta e a paginação ficam
  desabilitados; o grid também é esmaecido.
- O estado de edição pertence ao frame/controller e permanece ao navegar pelo menu lateral:
  voltar à tela mantém editor e campos até Salvar/Cancelar. Validado pela interface real em
  `build/evidence/desktop-state/`.
- Cancelar reativa o grid e preserva filtros/seleção.
- DUnitX 125/125 e 48/48; 0.9.27 publicada e SHA-256 conferido.

## Evolução operacional Web — Fase A: diagnóstico e roadmap (2026-12-04)

Fase somente de diagnóstico e planejamento; nenhum código, migração, banco ou release foi
alterado. Plano completo em [`operational-web-plan.md`](operational-web-plan.md).

- A API existente já cobre comandas, caixa, pagamentos, chamados, impressão e fiscal; o Web atual
  é somente leitura (`/admin`) e a PWA do tablet cobre o autoatendimento.
- Lacunas confirmadas: rotas `/pdv`, `/pedidos`, `/cozinha` e `/painel`; KDS/produção por item;
  painel público e rastreio; projeções seguras; OpenAPI defasado para operações; proxy do Vite
  bloqueia escritas fora de `/v1/tablet/`.
- Proposta: fases B (fundação e contratos), C (PDV e caixa), D (produção e KDS), E (pedidos e
  salão), F (painel e rastreio), G (tablet) e H (homologação). Primeira fatia depende de
  aprovação; decisões abertas na seção 13 do plano.
- Nenhum teste de runtime novo foi executado nesta fase; conclusões vêm da leitura de código,
  contratos e suítes existentes.

## Evolução operacional Web — Fase B: fundação (2026-12-04)

- Novo app `src/web/src/apps/operations` com `/pdv`, `/pedidos`, `/cozinha` e `/painel`; `/tablet`
  permanece no app atual. A sessão é preservada entre módulos e o token continua só em memória.
- Login, seleção de estabelecimento, tema e módulos visíveis por permissão; módulo sem autorização
  mostra bloqueio, e nenhuma função futura é apresentada como operacional.
- Tokens compartilhados trocados para a identidade vermelho/creme/grafite, com estados semânticos
  e teste de contraste AA; PWA do tablet recebeu as novas cores. Shell e estados do tablet foram
  verificados visualmente.
- Proxy do Vite passou a permitir apenas escritas operacionais explícitas
  (`orders`, `cash-sessions`, `service-requests`), mantendo cadastros administrativos bloqueados.
- OpenAPI atualizado para as rotas implementadas de comandas, caixa, impressão e fiscal
  (107 caminhos, 126 schemas), com permissões, concorrência, idempotência e erros; teste de
  contratos agora exige as operações operacionais.
- Validação: TypeScript sem erros; Vitest 84/84; build React; contratos 7/7; segurança 8/8.
  Playwright da Fase B: 4/4 (login, PDV, pedidos, cozinha e painel em 390/768/1440, claro/escuro,
  teclado e overflow). Evidências em `build/evidence/operational-web/phase-b/`.
- Pendência resolvida na Fase C: os quatro testes E2E antigos do tablet
  (`tablet.spec`, `tablet-real`, `tablet-session-real`, `tablet-order-real`) foram reconciliados
  com os fluxos 9.7/9.9 sem remover as verificações de segurança.
- Sem release, sem migração e sem alteração no Desktop nesta fase.

## Evolução operacional Web — Fase C: PDV (2026-12-04)

- PDV Web em `/pdv` reutilizando `OperationsShell`, AuthContext, MUI, React Query, `MoneyText`,
  `StateView` e os componentes de conexão. Catálogo com busca por nome/código, categorias, fotos,
  visualização em cartões/lista, complementos, observações e inclusão de itens.
- Comanda lateral com identificação, itens, quantidades, remoção do que ainda não foi enviado,
  totais do servidor, saldo, envio à produção, divisão e recebimento. Em celular, alternância
  Catálogo/Comanda com contagem e total no próprio seletor.
- Caixa: consulta do caixa atual, abertura, suprimento, sangria, movimentações, fechamento e
  contagem por forma; o caixa é o mesmo da API/Desktop, sem sessão paralela. Conflitos de versão
  chegam como 409/412 e são exibidos.
- Recebimento: fechamento com taxa de serviço/desconto, formas ativas, valor, troco estimado,
  pagamentos parciais/combinados, referência, fiado com busca de cliente, confirmação explícita,
  idempotência e consulta do estado real após timeout. NFC-e aparece com o estado real; pendência
  fiscal não é apresentada como autorizada. TEF/PIX não são simulados.
- Filtros de comandas no backend: `status=active`, `table_id`, `channel` e `limit` (1..500), com
  índice existente; erro de status inválido agora é 422. OpenAPI atualizado.
- Estabilização dos testes antigos do tablet: início de atendimento, etapa de CPF e metadados de
  pareamento foram incorporados sem remover as verificações de segurança. A suíte Playwright
  completa passou 26/26.
- Build React servido diretamente pelo servidor Horse/HTTP.sys validado: `/pdv`, `/pedidos`,
  `/cozinha`, `/painel`, `/tablet/menu` e `/admin` retornam o `index.html` no acesso e no reload;
  assets usam cache imutável; `/v1/*` inexistente continua 404 JSON.
- Validação: TypeScript, Vitest 87/87, build, contratos 7/7, segurança 8/8, comandas 4/4,
  caixa 2/2, DUnitX 125/125 e 48/48, Playwright 26/26. Evidências em
  `build/evidence/operational-web/phase-c/` e `phase-b/`.
- Limitações registradas: código de barras não existe no contrato do cardápio; alteração de
  quantidade de item pendente é feita por cancelamento + reinclusão (resolvido na Fase D com
  endpoint transacional); a divisão é apenas cálculo do servidor; TEF/PIX integrados não existem;
  a garantia fiscal segue as configurações e a emissão automática já existentes.
- Sem release, migração ou alteração do Desktop.

## Evolução operacional Web — Fase D: produção e KDS (2026-12-04)

- **D.1 — Quantidade transacional:** nova operação
  `POST /v1/establishments/{e}/orders/{o}/items/{i}/quantity` altera itens ainda não enviados numa
  única transação, com bloqueio da comanda, versão (`If-Match`), validação de estado/permissão,
  ajuste dos complementos, recálculo de totais e auditoria. A identidade do item é preservada e
  itens enviados não são alterados silenciosamente. O PDV passou a usar o endpoint; não há mais
  cancelar + reincluir para uma correção comercial.
- **D.2 — Domínio e migração 024:** `production_items` (item comercial, setor snapshot, estados
  independentes, quantidade, quantidade entregue, setor ausente, entrega direta, pedido de
  cancelamento, timestamps e versão) e `production_events` imutável com `seq`, ator, terminal,
  motivo, desperdício, estados e horário do servidor. `products.requires_preparation` e
  `production_sectors.attention_minutes/critical_minutes` (padrão 15/25, crítico > atenção) e as
  permissões de produção. Migração incremental, sem editar as publicadas e sem recriar o banco.
- **D.3 — Serviço e API:** quadro ativo com filtro por setor/status/limite, histórico por item,
  iniciar, pronto, entregar total/parcial, solicitar/autorizar/negar cancelamento. Idempotência,
  concorrência por versão, autorização e isolamento por estabelecimento. Pagamento/fiscal não
  iniciam preparo; comanda paga continua visível; cancelamento de item pago é bloqueado.
- **D.4 — Integração:** envio do Desktop/PDV e submissão do tablet criam a produção antes da
  impressão; a falha da impressora não remove o item da fila. Setor resolvido pelo mapeamento
  existente, com "Sem setor" para preparo sem configuração e entrega direta separada. Polling de
  4 s no KDS, com pausa em aba oculta, backoff e leitura desatualizada.
- **D.5 — KDS `/cozinha`:** três colunas, abas móveis, filtros por setor/Sem setor, cartões com
  comanda, mesa/chamada, tempos por relógio do servidor, produtos, complementos, observações,
  estados e ações. Modos interativo e visualização, alerta visual e som opt-in. Sem valores
  financeiros; atraso indicado por texto e cor.
- **Permissões:** `production.read/start/complete/cancel.request/cancel.authorize/
  delivery.confirm/configure`; o módulo `/cozinha` deixou de usar `orders.read` provisório.
- **Contratos:** OpenAPI `0.5.0-production`, com schemas de item/evento e as operações de quadro,
  histórico, transições, entrega e quantidade. Teste de contratos exige as operações novas.
- **Validação:** TypeScript e build; Vitest 89/89; Playwright 27/27; produção 6/6, comandas 5/5,
  caixa 2/2, segurança 8/8; contratos 7/7; DUnitX 129/129 e 48/48. Evidências em
  `build/evidence/operational-web/phase-d/` (390, 768, 1024, 1440 e 1920; claro/escuro; atraso;
  vazio; desconectado; multi-setor; visualização; entrega).
- **Limitações:** o cancelamento autorizado no KDS é de produção, não estorna o comercial/fiscal;
  sem preparo parcial (só entrega parcial); sem cursor incremental na fila; `terminal` vazio nas
  ações Web; configuração de setores/limites continua no Desktop; comandas antigas não têm
  projeção retroativa. Pendências anteriores (barcode, divisão, TEF/PIX, fiscal, periféricos,
  serviço instalado, paginação) permanecem.
- **Sem release automático.** Alterações Android alheias à fase foram preservadas e não commitadas.
- ADR: [`docs/adr/0020-production-and-kds.md`](../adr/0020-production-and-kds.md).

## Evolução operacional Web — Fase E: pedidos e salão (2026-12-04)

- **E.1 — Migração e terminal:** `scripts/test-migration-upgrade.py` cria banco populado, remove
  apenas as estruturas/histórico 024/025, reinicia e confirma que empresas, produtos, comandas,
  pagamentos e permissões anteriores permanecem; o segundo reinício confirma reexecução segura.
  Eventos Web passam a gravar `session:<hash>`, sem IP nem terminal físico inventado. Procedimento
  de backup/atualização/recuperação documentado em `docs/deployment.md`.
- **E.2 — APIs:** quadro agregado do salão, timeline da comanda e regularização comercial de
  produção cancelada. A timeline inclui abertura, itens, envios, produção, chamados,
  cancelamentos, fechamento e pagamento (pagamentos/valores somente com permissão financeira).
- **E.3 — Dashboard e atendimento:** `/pedidos` com resumo de mesas, filtros por ambiente/
  ocupação/pendências, detalhe lateral no desktop e abas Itens/Histórico/Chamados/Consumo. Abrir
  atendimento, adicionar produtos com complementos, alterar quantidade transacional, enviar,
  acompanhar produção, entregar e solicitar fechamento.
- **E.4 — Registro de pedidos:** reutiliza catálogo e complementos do PDV; o envio do salão cria
  produção pelo mesmo caminho dos outros canais e aparece no KDS. Sem cálculo comercial no React.
- **E.5 — Entregas e chamados:** fila de itens prontos por tempo, entrega total/parcial e central
  de chamados com assumir/concluir; concorrência permanece no servidor.
- **E.6 — Timeline e regularização:** migração 025 adiciona `commercial_resolution` e o bloqueio
  de fechamento com pendência. O salão cancela o item ou mantém a cobrança com justificativa
  autorizada; a decisão gera evento e auditoria. Timeline somente leitura com filtros.
- **Permissões:** `orders.read/write/cancel_item/close`, `floor.read`, `production.read/start/
  complete/delivery.confirm`, `service_requests.read/write` e `payments.read`; o salão não exige
  as permissões financeiras do PDV para operar.
- **Contratos:** OpenAPI `0.6.0-salon` com quadro, timeline, regularização e campos de pendência.
- **Validação:** TypeScript e build; Vitest 89/89; Playwright 28/28; atualização de banco populado
  1/1; produção 9/9; comandas 5/5; caixa 2/2; segurança 8/8; contratos 7/7. Evidências em
  `build/evidence/operational-web/phase-e/` (390/768/1024/1440, claro/escuro, dashboard, detalhe,
  catálogo, entregas, chamados, timeline, pendência, vazio e desconexão).
- **Limitações:** chamados continuam sendo criados pelo tablet; atribuição nominal usa
  `acknowledged_by/resolved_by`; sem cursor incremental na fila; timeline é leitura de marcos, não
  Event Sourcing; pagamento/estorno/fiscal permanecem no PDV/Desktop; preparo parcial no backlog.
- **Sem release automático.** Alterações Android alheias à fase foram preservadas e não commitadas.
- ADRs: [`0020`](../adr/0020-production-and-kds.md) e
  [`0021`](../adr/0021-salon-board-commercial-pending.md).

## Evolução operacional Web — Fase F: painel público e rastreamento (2026-12-04)

- **Painel:** `/painel` pareia um terminal `display` pelo mesmo código do Desktop e exibe Em
  preparação/Prontos com códigos grandes, destaque de pronto, concluídos recentes, relógio, tema
  configurável, tela cheia e áudio opt-in. Polling de 4 s com reconexão e leitura desatualizada;
  sem login ou CRUD.
- **Projeção:** o servidor devolve apenas código público, estado consolidado, tempos e contagens;
  nunca id de pedido/mesa, cliente, valores, pagamento, eventos internos, ator ou terminal. Pronto
  só aparece sem itens aguardando/preparando; pronto não desaparece por tempo.
- **Credencial:** `table_terminals.kind='display'`, cookie `rf_panel` HttpOnly/SameSite=Strict/
  Secure em HTTPS e restrito a `/v1/public/panel`; revogação invalida na próxima leitura. O cookie
  de display não abre as rotas do tablet.
- **Rastreamento:** token opaco de 256 bits por pedido, só hash no banco, fragmento `/rastreio#t=`
  trocado por cookie HttpOnly restrito e removido da URL. Expiração absoluta configurável (7 dias
  padrão) e 24 h após entrega; inválido/expirado/revogado respondem genericamente e tentativas são
  limitadas. Timeline pública só com marcos.
- **Configuração:** `public_panel_settings` + `GET/PUT /public-panel/settings` com
  `terminals.read/write`; defaults seguros quando não há linha. Emissão/revogação do token no
  PDV/salão (`orders.read`).
- **Chamados:** nomes de apresentação de quem assumiu/concluiu são devolvidos em uma única consulta
  e exibidos no salão.
- **QR:** geração local no navegador, sem serviço externo; aviso quando o endereço é localhost.
- **Migração 026:** tipo do terminal, configuração pública e tokens; upgrade 023→026 ensaiado em
  banco populado.
- **Validação:** TypeScript e build; Vitest 90/90; Playwright 29/29; painel/rastreamento 3/3; DUnitX 129/129 e 48/48;
  atualização de banco populado 1/1; contratos 7/7; regressão das suítes anteriores. Evidências em
  `build/evidence/operational-web/phase-f/` (painel 1280/1920/3840, claro/escuro, vazio, muitos
  pedidos, desconexão, revogação; rastreio 390/768/1440 e estados).
- **Limitações:** falta a tela Desktop específica para editar a configuração pública (cadastro do
  display e pareamento já estão lá, e a API/defaults operam); sem cursor incremental, rastreamento
  fora da rede local, envio por mensageria ou QR em comprovante; timeline pública agregada.
- **Sem release automático.** Alterações Android alheias à fase foram preservadas.
- ADRs: [`0022`](../adr/0022-public-panel-and-tracking.md).

## Evolução operacional Web — Fase G: autoatendimento e consolidação (2026-12-04)

- **Suítes do tablet:** pedidos e consumo/chamados migrados para o fluxo 9.7/9.9 real; nenhuma
  checagem de segurança removida. Cobertura nova de expiração de código/token, validade e renovação
  da credencial do painel, reinício/reconexão, logs sem credenciais e isolamento.
- **Desktop:** tela Rhema de configuração do painel público (todos os campos, logotipo, TV
  `kind=display`, criar/ativar/inativar, parear/renovar, revogar, endereço, prévia); limites de
  atenção/crítico no setor e `requires_preparation` no produto, com validação e persistência.
- **Tablet:** navegação fixa com quatro destinos; acompanhamento de produção por item e agregado,
  incluindo entrega parcial, sem percentual/previsão ou dados internos; entrega continua exclusiva
  do funcionário; confirmação leva a "Acompanhar meu pedido"; conta e chamados com estado real.
- **Comprovante não fiscal:** endpoint de impressão com QR de rastreamento, aviso não fiscal,
  migração 027 para `kind=tracking`, emissão/renovação de token e QR ESC/POS no Desktop; sem tocar
  em XML/NFC-e.
- **Validação:** Vitest 92/92; Playwright 30/30; APIs do tablet 6/6 + 3/3 + 9/9; painel 7/7;
  migração 1/1; contratos 7/7; DUnitX 129/129 e 48/48; captura Desktop aprovada. Evidências em
  `build/evidence/operational-web/phase-g/`.
- **Limitações:** aparelho físico/impressora/QR em papel não homologados nesta sessão; rastreamento
  local; comprovante acionado pelo operador; painel sem vencimento absoluto de servidor; sem release.

## Evolução operacional Web — Fase H: homologação e release candidata (2026-12-04)

- **Segurança:** validade absoluta do display, cookie limitado, renovação/revogação; permissões
  `tracking.issue/revoke`; token do comprovante cifrado por DPAPI, retenção e reimpressão; HTTP de
  TV só com opt-in explícito. Migração 028.
- **Instalação:** PowerShell 5.1 aprovado ponta a ponta (serviço, HTTPS, firewall, atualização,
  desinstalação). PowerShell 7, reboot real e cliente de outra máquina pendentes.
- **Atualização:** 023→028 com backup, dados/perfis/terminal preservados e backfill de display
  testado; recuperação documentada.
- **Operação:** mapa dos cenários restaurante/balcão/exceções; NFC-e simulada 3/3; checklists
  físicos e fiscais criados.
- **Desempenho:** 10/25/50 pollers sem erros, com latências e recursos registrados; sem alegação
  de capacidade máxima.
- **Runner/release:** timeouts com tree-kill e logs; release candidata 0.9.28 local, sem upload.
- Evidências comerciais em `build/evidence/commercial/phase-h/`; limites em
  `docs/homologation/README.md`.
