# RhemAliceFood — Auditoria arquitetural (Fase 0)

- **Data:** 2026-11-29
- **Escopo:** servidor Delphi (Domain, Application, Infrastructure, API, composição),
  migrações, testes e dados de exemplo. Desktop VCL e web foram verificados apenas
  quanto às fronteiras de dependência.
- **Base:** commit `8973a8d` (`main`, árvore limpa).
- **Natureza:** diagnóstico. Nenhum código de produção, banco ou arquivo de projeto
  foi alterado. As propostas abaixo são insumo para a Fase 1 e dependem de aprovação.

## 1. Síntese

O servidor é pequeno (≈ 5.000 linhas em 19 units), compila sem avisos e tem testes
automatizados reais. As restrições de segurança e integridade já documentadas
(SQL parametrizado, `BEGIN IMMEDIATE`, versão otimista no `UPDATE`, FKs compostas
por empresa, auditoria na mesma transação, dinheiro em centavos `Int64`) estão de
fato implementadas. A separação em pastas Domain/Application/Infrastructure/API
existe e a regra de dependência é respeitada na maior parte do código.

Os problemas estão sobretudo na **modelagem** e na **orquestração**, não na pasta
onde cada arquivo está:

1. **O domínio quase não existe como modelo.** Há uma única entidade real
   (`TOrganizationEntity`) e um Value Object (`TCnpj`). Catálogo, cardápios,
   preços, ambientes e mesas são tratados por um motor genérico guiado por
   metadados (`TResourceRule`), conforme o ADR-0008. Identidade e RBAC não têm
   tipos de domínio: as invariantes estão nos serviços de aplicação.
2. **Autorização está implementada três vezes, em SQL, dentro da infraestrutura**,
   com duas variantes diferentes de "sessão viva" e "concessão".
3. **Cada requisição abre duas conexões e duas transações de escrita** (autenticação
   e operação). Como toda transação usa `BEGIN IMMEDIATE`, até leituras serializam
   o banco. O login verifica Argon2 com o bloqueio de escrita adquirido.
4. **A composição das dependências está espalhada** em quatro *factories* dentro da
   Infrastructure, que também montam serviços de aplicação, e não há Bootstrap.
5. **As mesmas tabelas são escritas por repositórios diferentes**, com SQL e
   regras divergentes (`users`, `sessions`, `audit_events`).
6. **Pedidos, pagamentos, fiscal e estoque não existem** no código, no esquema nem
   nas regras aprovadas. `TOrder` não pode ser avaliado. Esses módulos dependem de
   requisitos de negócio que `docs/business-rules.md` registra como não especificados.

**Recomendação de piloto:** módulo **Organization** (grupos, empresas,
estabelecimentos). Justificativa na seção 7. O Catalog é o segundo alvo, mas exige
antes uma decisão sobre o futuro do motor genérico do ADR-0008.

## 2. Método e evidências de execução

Foram lidos integralmente: os três `.dpr` do servidor/ferramentas, todas as units de
`domain/`, `application/`, `infrastructure/` e `api/`, o `RhemAliceFood.Tests.dpr`,
os scripts de build/teste e os documentos `architecture.md`, `requirements.md`,
`business-rules.md`, `database-model.md`, `api-contracts.md`, `phase-3-report.md`,
`roadmap.md` e os ADRs 0001, 0002, 0004, 0005, 0006 e 0008. As dependências entre
camadas foram verificadas por busca textual nos `uses`.

### Linha de base de compilação e testes (2026-11-29, nesta máquina)

O servidor e o desktop do usuário estavam em execução a partir de `build\delphi`,
bloqueando `RhemAliceFood.Server.exe`; por isso `scripts\test-delphi.cmd` falhou com
`F2039 Could not create output file` antes de compilar. Os processos **não** foram
encerrados. A mesma sequência de `dcc32` foi repetida com saída em diretório
temporário isolado.

| Item | Resultado |
|---|---|
| `RhemAliceFood.Server.dpr` (dcc32, Win32) | compila; 0 erros, 0 avisos, 5 hints H2443 |
| `RhemAliceFood.AdminTool.dpr` | compila; 0 erros, 0 avisos |
| `RhemAliceFood.Tests.dpr` (DUnitX) | 59 encontrados, 59 aprovados, 0 falhas |
| `RhemAliceFood.Desktop.TestRunner.dpr` | 38 encontrados, 38 aprovados, 0 falhas |
| `test-contracts.py` (OpenAPI) | 6/6 |
| `test-security-api.py` (Indy + SQLite reais, porta e diretório temporários) | 8/8 |
| `test-organization-api.py` | 8/8 |
| `test-catalog-api.py` | 12/12 |
| `test-sample-data.py` | 1/1 |

Os testes Python foram executados duas vezes: contra os binários de `build\delphi`
(compilados às 11:53, antes do último commit) e contra binários recém-compilados do
`HEAD` no diretório isolado. Ambos os resultados foram idênticos. Web (Vitest/build)
não foi executado: nenhum código web foi lido ou alterado nesta fase.

Todos os testes Delphi usam bancos em `%TEMP%` com GUID próprio e os removem no
*teardown*; nenhum toca o banco de demonstração em `%LOCALAPPDATA%\RhemAliceFood`.
"Tests Leaked: 0" do DUnitX não equivale a verificação de vazamento: o projeto não
habilita relatório do gerenciador de memória.

## 3. Inventário

### Projetos

| Projeto | Arquivo de projeto | Observação |
|---|---|---|
| Server | `RhemAliceFood.Server.dpr` + `.dproj` | `.dproj` declara Android64, iOS, Linux64 etc.; o build real é só `dcc32` (Win32) |
| AdminTool | `RhemAliceFood.AdminTool.dpr` (sem `.dproj`) | bootstrap, recover, sample |
| Desktop | `RhemAliceFood.Desktop.dpr` + `.dproj` | não referencia nenhuma unit do servidor (verificado) |
| Testes | `tests/delphi/*.dpr` (sem `.dproj`) | core, desktop, galeria, probes HTTP/crypto |
| Grupo de projetos | inexistente | build só por `scripts\build-delphi.cmd` |

### Units do servidor

| Camada | Unit | Linhas | Conteúdo |
|---|---|---|---|
| Domain | `Domain` | 24 | `TCompany` (record com `TGUID`) — **usado só por `Domain.Tests`** |
| Domain | `Domain.Organization` | 157 | `TCnpj`, `TOrganizationEntity` (grupo/empresa/filial num só tipo) |
| Domain | `Domain.Resources` | 338 | `TResourceRule`, `TFieldRule`, validador genérico, catálogo de 9 cadastros |
| Domain | `Domain.Images` | 92 | inspeção PNG/JPEG |
| Application | `Application.Persistence` | 16 | `IUnitOfWork` |
| Application | `Application.Security` | 357 | `TSecurityService`, `IIdentityRepository`, `IPasswordHasher`, `IClock`, DTOs |
| Application | `Application.Organization` | 187 | `TOrganizationService`, `IOrganizationRepository` |
| Application | `Application.Access` | 436 | `TAccessService`, `IAccessRepository` (usuários, perfis, vínculos) |
| Application | `Application.Records` | 444 | `TRecordService`, `IRecordRepository`, `IAuthorizer`, `IImageStore` |
| Infrastructure | `Infrastructure.Database` | 139 | `TSqliteUnitOfWork` (uma `TFDConnection`), configuração |
| Infrastructure | `Infrastructure.Migrations` | 121 | executor com checksum |
| Infrastructure | `Infrastructure.Schema` | 199 | migrações 001–006 |
| Infrastructure | `Infrastructure.SampleData` | 167 | migração de exemplo (gerada) |
| Infrastructure | `Infrastructure.Identity` | 239 | repositório de identidade, `TSystemClock`, factory |
| Infrastructure | `Infrastructure.Organization` | 250 | repositório + factory |
| Infrastructure | `Infrastructure.Access` | 406 | repositório + factory |
| Infrastructure | `Infrastructure.Records` | 625 | repositório genérico, `TScopedAuthorizer`, `TFileImageStore`, factory |
| Infrastructure | `Infrastructure.Sodium` | 146 | Argon2id/RNG via libsodium **Win32** |
| API | `ApiServer` | 329 | listener Indy, rotas de sessão, mapa global exceção→HTTP |
| API | `Api.Common`, `Api.Organization`, `Api.Access`, `Api.Records` | 200/196/278/281 | adaptadores |

### Módulos funcionais existentes × solicitados

| Módulo pedido | Situação no código |
|---|---|
| Shared | implícito: `IsCanonicalId`, `NewId` e exceções espalhados por Domain.Resources, Application.Access e Application.Records |
| Identity | existe (sessões, usuários, perfis, vínculos), sem modelo de domínio |
| Organization | existe, com entidade e VO |
| Catalog | existe, via motor genérico (categorias, unidades, produtos, imagens, disponibilidade) |
| Menus/Prices/Floor | existem, via motor genérico |
| Orders, Payments, Fiscal, Inventory | **inexistentes**; regras não aprovadas (`business-rules.md` § "Regras ainda não especificadas") |
| Integração NFEServer | inexistente; não há contrato do NFEServer no repositório |

## 4. Pontos fortes a preservar

Estes itens foram verificados e **não** devem ser perdidos na refatoração:

- **Concorrência otimista correta:** todo `UPDATE` compara `version` na própria
  instrução e trata `RowsAffected <> 1` como conflito
  (`Infrastructure.Records.pas:387-397`, `Infrastructure.Organization.pas:215-219`,
  `Infrastructure.Access.pas:145-146`). API exige `If-Match` (428/412).
- **Isolamento por tenant no banco:** FKs compostas `(id, company_id)` e
  `(id, establishment_id)` em todas as tabelas de catálogo/salão
  (`Infrastructure.Schema.pas:124-195`); escopo vem da rota, nunca do corpo.
- **SQL parametrizado:** valores sempre por parâmetro. Nomes de tabela/coluna
  interpolados vêm só de constantes (`TResourceRule`, `TableName`).
- **Dinheiro sem ponto flutuante:** nenhum `Double`/`Extended`/`Currency` no
  servidor (busca sem ocorrências). Centavos `Int64` validados contra JSON não
  inteiro (`Api.Common.pas:113-115`) e `CHECK` no banco.
- **Migrações imutáveis com checksum** e lote transacional (`Infrastructure.Migrations.pas:46-119`);
  dados de exemplo em histórico separado (`sample_migrations`).
- **Ciclo de vida de conexão por operação**, sem conexão global compartilhada
  entre threads do Indy. As *factories* compartilhadas guardam apenas estado imutável
  e o `TSodiumCrypto`, protegido por semáforo.
- **Gerenciamento de memória simples:** repositórios recebem e devolvem *records*
  (tipos-valor). Não há entidade-objeto cuja posse precise ser transferida. Os únicos
  objetos de vida longa são serviços com dono explícito (comentário "caller owns").
- **Desktop isolado:** nenhuma referência a Domain/Application/Infrastructure.
- **Domínio livre de FireDAC/JSON/HTTP/VCL** (verificado nos `uses`).

## 5. Achados

Severidade: **Alta** bloqueia os critérios de aceitação ou o crescimento para pedidos;
**Média** gera duplicação, acoplamento ou risco de divergência; **Baixa** é pontual.

### 5.1 Domínio

**D-01 — Motor de cadastro genérico no lugar de entidades (Alta)**
- *Local:* `domain/RhemAliceFood.Domain.Resources.pas:17-77` (`TResourceRule`,
  `TFieldRule`, `TRawValue`, `TFieldValue`), `:129-173` (`TResourceCatalog.All`).
- *Evidência:* nove cadastros são linhas de uma tabela de metadados. Valores
  circulam como `TArray<TFieldValue>` com `Text`/`Number` genéricos. Regras
  específicas são `if` por nome no validador genérico: `ARule.Route = 'prices'`
  (`:330`) e `Field.Name <> 'capacity'` (`:323`).
- *Impacto:* não há `TProduct`, `TPrice` ou `TMenu` com invariantes, operações de
  negócio ou testes próprios. Qualquer regra nova de produto (composição, tributação,
  NCM) cai no validador genérico ou em ganchos por nome. Pedidos precisarão
  referenciar produtos e preços como tipos, e eles não existem.
- *Proposta:* decisão da Fase 1 (ver D1 na seção 8). Manter o motor apenas para
  cadastros de apoio sem comportamento, e modelar como agregados explícitos os
  conceitos com regras: `Product`, `Price` (vigência, não sobreposição),
  `Menu`/`MenuItem`. Isso altera o ADR-0008 e exige novo ADR.

**D-02 — Metadados de persistência e HTTP dentro do domínio (Média)**
- *Local:* `Domain.Resources.pas:33` (`Route, Table, Permission`), `:34-35` (`OrderBy`).
- *Evidência:* o mesmo record carrega nome de rota HTTP, nome de tabela SQLite,
  cláusula `ORDER BY` e código de permissão RBAC. `Infrastructure.Records`
  concatena esses valores em SQL (`Infrastructure.Records.pas:272,293,318,369,387`).
- *Impacto:* viola a regra de dependência por conteúdo, ainda que não por `uses`.
  Renomear uma tabela muda uma unit de domínio. Trocar a persistência exige editar
  o domínio.
- *Proposta:* mover `Table`/`OrderBy` para um mapeamento na Infrastructure e
  `Route`/`Permission` para a Application/API, mantendo no domínio só campos e regras.

**D-03 — Identidade e RBAC sem modelo de domínio (Média)**
- *Local:* `Application.Security.pas:42-66` (`TSecurityUser`, `TStoredSession`,
  `TLoginAttempt`); `Application.Access.pas:14-55` (`TUserView`, `TRoleView`,
  `TBindingView` usados como entidades).
- *Evidência:* invariantes de negócio estão nos serviços: perfil protegido
  (`Application.Access.pas:355`), último vínculo do administrador (`:414-415`),
  compatibilidade permissão×escopo (`:309-312`), não inativar a si mesmo (`:233-234`),
  bloqueio após 5 falhas em 15 min (`Application.Security.pas:266-288`),
  expiração ociosa/absoluta (`:317-318`). Os "views" são DTOs mutáveis com campos públicos.
- *Impacto:* regras só testáveis com banco e libsodium (os testes de identidade usam
  SQLite real). Duplicação de validação de nome (`CleanName` × `TOrganizationEntity.Restore`).
- *Proposta:* `Domain.Identity` com `TUser`, `TRole` (escopo + permissões),
  `TRoleBinding`, `TSession` (política de expiração pura com relógio injetado) e
  `TLoginThrottle`. **Não** alterar algoritmo, hash ou políticas aprovadas (ADR-0005/0006);
  só mover as regras e cobri-las com testes unitários.

**D-04 — Uma entidade para três agregados (Média)**
- *Local:* `Domain.Organization.pas:20-44,122-147`.
- *Evidência:* `TOrganizationEntity` com `Kind` representa grupo, empresa e
  estabelecimento; regras dependem de `if AKind = ...` (CNPJ só em filial, grupo sem pai).
- *Impacto:* tipos diferentes com regras diferentes compartilham construtor. Novas
  propriedades só de empresa (razão social, regime tributário para o fiscal) vão
  inflar o tipo comum.
- *Proposta:* `TEconomicGroup`, `TCompany`, `TEstablishment` como agregados
  distintos com VO `TOrganizationName` e `TCnpj`. É o núcleo do piloto (seção 7).

**D-05 — Código morto e identificadores inconsistentes (Baixa)**
- *Local:* `domain/RhemAliceFood.Domain.pas:8-22`; referenciado apenas por
  `tests/delphi/RhemAliceFood.Domain.Tests.pas:24` e `RhemAliceFood.Tests.dpr:27`.
- *Evidência:* `TCompany` usa `TGUID`; o restante do sistema usa `string` canônica
  minúscula. `NormalizeId` (`Domain.Organization.pas:99`) e `IsCanonicalId`
  (`Domain.Resources.pas:111`) são duas validações de ID. O gerador
  `LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36))` aparece em 5 lugares.
- *Proposta:* VO `TEntityId` em `Domain.Shared` (validação, geração, igualdade);
  remover `RhemAliceFood.Domain.pas` junto com seu teste, em fatia própria.

**D-06 — Dinheiro, instantes e quantidades sem Value Objects (Média)**
- *Evidência:* montantes são `Int64` soltos (`TFieldValue.Number`,
  `TMenuViewItem.AmountCents`). A moeda é fixa em três lugares (`'BRL'` em
  `Api.Records.pas:221` e no `CHECK` de `Schema.pas:175`). Instantes são `string`
  ISO nas tabelas de catálogo e `Int64` Unix nas de identidade
  (`Schema.pas:59` × `:27`).
- *Impacto:* sem problema de precisão hoje, porque tudo é inteiro, mas pedidos
  exigirão soma, desconto, rateio e arredondamento. Sem `TMoney` essas regras vão
  se espalhar.
- *Proposta:* `TMoney` (centavos `Int64` + moeda, operações com verificação de
  overflow e arredondamento explícito por regra), `TInstant` (UTC),
  `TValidityPeriod` `[início, fim)`. `TQuantity`, `TPercentage`, `NCM`, `CPF`, `Email`
  e `Address` só quando um caso de uso aprovado os exigir.

### 5.2 Aplicação

**A-01 — Autorização dentro dos repositórios e em SQL (Alta)**
- *Local:* `Application.Organization.pas:39-40` (`IOrganizationRepository.Authorize`);
  `Infrastructure.Organization.pas:50-56,101-120,136-137,154-155,201-202,215-216`;
  `Infrastructure.Records.pas:80-97,118-150` (`TScopedAuthorizer`);
  `Infrastructure.Access.pas:397-398` (reusa `TScopedAuthorizer`).
- *Evidência:* existem duas implementações de "sessão viva" (`LiveSessionSql` e
  `LiveSession`, textualmente equivalentes) e duas de "concessão" com semânticas
  **diferentes**. A de Organization exige `p.scope_kind='installation'` e vínculo de
  instalação; a de Records aceita vínculos de empresa e filial. A de Organization é
  repetida como predicado em cada `SELECT/INSERT/UPDATE`.
- *Impacto:* a regra de acesso, que é de negócio, só é testável com banco. Uma
  mudança de RBAC precisa ser feita em dois dialetos SQL. O contrato de repositório
  de Organization não pode ser implementado sem RBAC.
- *Proposta:* um único serviço de autorização em Application (`IAccessPolicy`) que
  consulta um `IGrantReader` (infraestrutura, só leitura de vínculos e permissões) e
  decide em Pascal puro. Os repositórios de agregado deixam de receber
  `TOrganizationAccess`. A defesa em profundidade (filtro `company_id` no SQL)
  permanece, porque é escopo e não permissão.

**A-02 — Duas conexões e duas transações de escrita por requisição (Alta)**
- *Local:* `Infrastructure.Identity.pas:225-232` (`CreateService` cria um
  `TSqliteUnitOfWork`); `Infrastructure.Records.pas:609-623`,
  `Infrastructure.Organization.pas:239-248`, `Infrastructure.Access.pas:390-404`
  (cada factory cria outro); `Application.Records.pas:198-204`,
  `Application.Organization.pas:114-119`, `Application.Access.pas:172-176`
  (`Authenticate`, depois `BeginTransaction`).
- *Evidência:* `TSecurityService.Authenticate` abre transação, adquire bloqueio de
  escrita (`AcquireWriteLock`, `Application.Security.pas:310`), grava
  `last_used_at` e confirma. Depois o serviço abre outra transação noutra conexão.
  Ambas são `BEGIN IMMEDIATE` (`Infrastructure.Database.pas:97`). A sessão é
  revalidada uma segunda vez em SQL no autorizador (`Infrastructure.Records.pas:129-134`).
- *Impacto:* (a) toda requisição, inclusive GET, adquire o escritor do SQLite
  duas vezes, e o banco processa uma requisição por vez; (b) `SignIn` executa
  Argon2 (≈ 0,11–0,14 s medidos, ADR-0005) com o escritor bloqueado
  (`Application.Security.pas:254-271`), parando todas as demais requisições durante
  cada login; (c) não há "um contexto transacional por requisição", como pede o § 10
  da especificação. Isso não afeta a correção de hoje (ADR-0006 aceitou o custo),
  mas é o principal risco de capacidade para tablets/garçons na fase de pedidos.
- *Proposta:* medir antes de mudar. Opções para a Fase 1: uma conexão por
  requisição compartilhada por autenticação, autorização e operação; transações de
  leitura `DEFERRED` para GET; atualização de `last_used_at` com granularidade
  (ex.: só se passou ≥ 60 s). As três tocam o ADR-0006 e políticas de sessão e
  exigem aprovação explícita (§ 2 da especificação: não alterar autenticação sem
  necessidade comprovada).

**A-03 — Contratos de repositório largos e orientados a tabela (Média)**
- *Local:* `Application.Access.pas:57-81` (`IAccessRepository`, 22 métodos para
  usuários, perfis, permissões, vínculos, contextos e auditoria);
  `Application.Records.pas:96-116` (`IRecordRepository`: CRUD genérico + cardápio
  resolvido + resumo + imagens + auditoria + resolução de escopo).
- *Impacto:* não são repositórios de agregado nem serviços de consulta; misturam
  ambos. Qualquer implementação alternativa precisa cobrir tudo.
- *Proposta:* por agregado (`IUserRepository`, `IRoleRepository`, `IProductRepository`…),
  mais serviços de consulta para leituras compostas (`IMenuViewQuery`,
  `ICatalogSummaryQuery`, `IUserContextsQuery`) retornando DTOs, e um `IAuditLog`
  único.

**A-04 — Acoplamento entre módulos via `Application.Records` (Média)**
- *Local:* `Application.Access.pas:10-11,127-128`.
- *Evidência:* Access (identidade) importa `Application.Records` (catálogo) para
  usar `TAccessContext`, `IAuthorizer`, `ERecordNotFound`, `ERecordConflict` e
  `Domain.Resources.IsCanonicalId`.
- *Impacto:* o módulo de identidade depende do módulo de catálogo, o que inverte a
  direção esperada.
- *Proposta:* mover `TAccessContext`, `IAuthorizer` e exceções comuns para
  `Application.Abstractions` (ou `Application.Shared`).

**A-05 — Famílias de exceção paralelas (Baixa)**
- *Evidência:* `EOrganizationNotFound`/`ERecordNotFound`,
  `EOrganizationForbidden`/`EAccessForbidden`,
  `EOrganizationDuplicate`/`ERecordDuplicate`, `EOrganizationConflict`/`ERecordConflict`,
  e ainda `EApi*`. `ApiServer.pas:214-231` mapeia 18 tipos.
- *Proposta:* hierarquia comum (`EDomainValidation`, `ENotFound`, `EConflict`,
  `EForbidden`…) em Shared, com o mapa HTTP num único `ExceptionHandling`.

**A-06 — Limpeza de imagem usa ID que pode ter sido apagado (Baixa, pré-existente)**
- *Local:* `Application.Records.pas:393-402`.
- *Evidência:* o código já evita passar `Result` diretamente como `out` (`:393`),
  mas no `except` usa `FImages.Delete(Result.Id)`. Se `FindImage` (parâmetro `out`
  de record gerenciado, finalizado pelo chamador antes da chamada) levantar exceção
  ou não encontrar a linha, `Result.Id` já está vazio. `Delete('')` falha em
  `PathOf`, o erro é engolido e registrado (`Infrastructure.Records.pas:590-598`), e
  o arquivo fica órfão.
- *Impacto:* arquivo órfão num caminho raro. Não há metadado apontando para ele.
- *Proposta:* usar `NewImageId` no `except`. Correção de uma linha, em fatia própria.

**A-07 — Autenticação duplicada nas rotas de Organization (Média, acrescentado na Fase 1)**
- *Local:* `Api.Organization.pas:97-98` e `Application.Organization.pas:118`.
- *Evidência:* o adaptador cria um `TSecurityService` e chama `Authenticate`; em
  seguida o serviço autentica de novo. Cada requisição de Organization usa três
  conexões e três transações `BEGIN IMMEDIATE`, não duas como em A-02.
- *Impacto:* custo adicional de serialização. A primeira autenticação também define
  a precedência de erro: um token inválido com corpo inválido responde 401 antes de 400.
- *Proposta:* preservar até o estágio S3 do ADR-0013, que exige medição e aprovação.
  A precedência 401 deve ser mantida por teste (RT-10).

### 5.3 Infraestrutura e persistência

**I-01 — Composição das dependências dentro da Infrastructure (Alta)**
- *Local:* `TIdentityServiceFactory`, `TOrganizationServiceFactory`,
  `TAccessServiceFactory`, `TRecordServiceFactory` (refs. em A-02);
  `RhemAliceFood.Server.dpr:47-76`.
- *Evidência:* as factories implementam interfaces declaradas na Application
  (`IRecordServiceFactory`…) e instanciam `TRecordService`, `TAccessService` etc.
  `TSessionPolicy.FromEnvironment` é relido a cada requisição (4 ocorrências).
  `TDatabaseConfig.FromEnvironment` é chamado 5 vezes no `.dpr`.
- *Impacto:* não existe Composition Root. Lifetimes estão implícitos. Trocar a
  persistência exige reescrever as factories.
- *Proposta:* unit(s) `Bootstrap` com composição explícita, sem container
  (seção 8, D6). Configuração lida uma vez e injetada. Factories de requisição
  (`IRequestScope`) que criam uma conexão e todos os repositórios/serviços do escopo.

**I-02 — Mesmas tabelas escritas por repositórios distintos, com regras divergentes (Média)**
- *Local:* `Infrastructure.Identity.pas:83-88,134-138,202-203` ×
  `Infrastructure.Access.pas:136-140,149-157`; auditoria em
  `Infrastructure.Identity.pas:205-211`, `Infrastructure.Records.pas:144-147,401-408`,
  `Infrastructure.Organization.pas:223-234`, `Infrastructure.Access.pas:377-382`.
- *Evidência:* `ReplacePassword` da Identity faz `active=1`; o da Access não.
  `InsertUser` existe nas duas. `audit_events` é inserido por 5 SQLs diferentes;
  só alguns preenchem `company_id`/`establishment_id`.
- *Impacto:* o agregado Usuário não tem um dono de persistência; a trilha de
  auditoria não é uniforme.
- *Proposta:* um repositório por agregado e um `IAuditLog` único. A diferença em
  `ReplacePassword` é intencional na recuperação (reativa o administrador inicial,
  ADR-0006), e deve virar operação de domínio explícita (`TUser.RecoverAccess`).

**I-03 — Construção de SQL e mapeamento espalhados (Média)**
- *Evidência:* cada repositório tem seu `Query`/`NewQuery`/`Open`/`Execute`, seu
  mapeamento manual campo a campo e sua tradução de `EFDDBEngineException`
  (`Infrastructure.Records.pas:232-247`, `Infrastructure.Organization.pas:180-193`,
  `Infrastructure.Access.pas:83-98,223-236`). Violação de regra do gatilho é
  reconhecida por texto: `Pos('price_overlap', E.Message)` (`Infrastructure.Records.pas:239`).
  `SELECT *` em `Infrastructure.Identity.pas:112,115,147,182`.
- *Impacto:* duplicação técnica e mapeamento implícito por nome de coluna. `SELECT *`
  contraria o § 9 da especificação.
- *Proposta:* uma camada fina de mapeamento FireDAC (helper de comando parametrizado
  + tradutor de erro + mapeadores por agregado), escolhida após a avaliação de ORM
  (Fase 2). Não é um ORM próprio.

**I-04 — `IUnitOfWork` expõe a conexão concreta (Média)**
- *Local:* `Infrastructure.Database.pas:15-28`.
- *Evidência:* repositórios recebem `TFDConnection` "emprestada" do UoW. A validade
  depende da contagem de referências da interface `IUnitOfWork` guardada pelo
  serviço. Não há registro de repositórios nem garantia de que pertençam ao mesmo UoW.
  `TRhemAliceFoodApiServer` libera `TSqliteUnitOfWork` com `.Free` direto
  (`Server.dpr:58-64`), o que funciona só porque nenhuma interface foi obtida.
- *Proposta:* contexto de persistência por requisição dono da conexão, que cria os
  repositórios (`IUnitOfWork.Products`, `.Prices`… ou factory de repositório
  recebida pelo caso de uso). Documentar a posse explicitamente.

**I-05 — Migrações compostas de constantes compartilhadas (Média)**
- *Local:* `Infrastructure.Schema.pas:17-37` (`IdConstraint`, `Fields`, `Common`,
  `Instant`, `PriceOverlap`) usadas por 001–006; `Infrastructure.Migrations.pas:46-54`.
- *Evidência:* o checksum é calculado sobre o texto final. Alterar qualquer
  constante muda o checksum de migrações já aplicadas, e o servidor recusa iniciar
  em bancos existentes ("Histórico ou checksum de migração divergente").
- *Impacto:* armadilha de manutenção. Uma "limpeza" inocente quebra todas as
  instalações. Hoje não há teste que congele o texto das migrações.
- *Proposta:* teste que fixa o SHA-256 esperado de cada migração publicada.
  Migrações novas com SQL literal autocontido. Uma unit por migração quando
  houver muitas.

**I-06 — Dados de exemplo acoplados ao esquema corrente (Média)**
- *Local:* `Infrastructure.SampleData.pas:27` (migração `001_sample_restaurant`),
  `RhemAliceFood.AdminTool.dpr:57-58`.
- *Evidência:* a migração de exemplo, também imutável, roda **depois** de todas as
  migrações de produção. Seus `INSERT` nomeiam colunas de `products`, `prices`,
  `menus` etc.
- *Impacto:* qualquer migração futura que renomeie ou torne obrigatória uma coluna
  dessas tabelas fará `AdminTool sample` falhar em bancos novos. Bancos que já têm
  o exemplo não são afetados. A restrição "não apagar dados de demonstração" vale
  para as linhas, mas o mecanismo precisa de política.
- *Proposta:* regra registrada em ADR: migrações de produção só aditivas nessas
  tabelas, ou nova migração de exemplo versionada quando o esquema mudar. O teste
  `test-sample-data.py` já detecta a quebra.

**I-07 — Relógio do sistema instanciado dentro da infraestrutura (Baixa)**
- *Local:* `Infrastructure.Records.pas:123`, `Infrastructure.Organization.pas:107`,
  `Infrastructure.Access.pas:399`; implementação em `Infrastructure.Identity.pas:63-66`.
- *Evidência:* `TSecurityService` recebe `IClock`, mas o autorizador cria seu próprio
  `TSystemClock`, e a mesma sessão é avaliada com dois relógios na mesma requisição.
  `TSystemClock` converte hora local para UTC
  (`TTimeZone.Local.ToUniversalTime(Now)`). Num fuso com horário de verão, a hora
  ambígua do fim do horário de verão pode gerar salto de 1 h. Isso faria
  `last_used_at > now` e revogaria sessões válidas (`Application.Security.pas:318`).
  É plausível; não foi reproduzido. O Brasil não adota horário de verão desde 2019.
- *Proposta:* injetar `IClock` em todos os pontos e obter UTC diretamente do sistema.

### 5.4 API

**H-01 — Sessões tratadas dentro do servidor HTTP (Média)**
- *Local:* `ApiServer.pas:114-192`.
- *Evidência:* `/v1/sessions` tem parsing JSON, validação de `Host`/`Origin` e
  `Content-Type` reimplementados inline, embora `Api.Common` já tenha
  `CheckLocalRequest`, `ReadJsonObject` e `BearerToken`.
- *Proposta:* `Api.Sessions` como adaptador próprio. O `ApiServer` fica só com
  roteamento, middleware (request ID, headers, limites) e tratamento de exceções.

**H-02 — Mapa de exceções depende de FireDAC (Baixa)**
- *Local:* `ApiServer.pas:50,232-237`.
- *Evidência:* único `uses FireDAC` fora da Infrastructure.
- *Proposta:* a infraestrutura traduz falhas do driver para uma exceção técnica
  própria (`EPersistenceFailure`) e a API mapeia esta.

**H-03 — Roteamento manual em métodos longos (Baixa)**
- *Local:* `Api.Records.pas:93-279` (um método `Handle` de ~185 linhas com 20
  variáveis locais e rotas especiais em sequência).
- *Proposta:* controllers por módulo com tabela de rotas (método + padrão →
  handler). Indy preservado, conforme AGENTS.md. Contratos REST inalterados,
  verificados por `test-*-api.py` e `test-contracts.py`.

### 5.5 Testes, build e verificação arquitetural

**T-01 — Serviços de Records/Access sem testes Delphi (Média)**
- *Local:* `tests/delphi/RhemAliceFood.Tests.dpr:5-27`.
- *Evidência:* o projeto de testes não inclui `Application.Records`,
  `Application.Access`, `Infrastructure.Records`, `Infrastructure.Access` nem
  qualquer unit `Api.*`. Essas units são cobertas apenas pelos testes Python de
  ponta a ponta. Não há *fakes* de repositório: os testes de serviço usam SQLite real.
- *Proposta:* com repositórios por agregado (A-03), testes unitários dos casos de uso
  com repositórios em memória, mantendo os testes Python como testes de contrato.

**T-02 — Nenhuma verificação automatizada da regra de dependência (Média)**
- *Evidência:* a conformidade atual foi confirmada por busca manual. Nada impede
  que um `uses FireDAC` entre no domínio amanhã.
- *Proposta:* script (Python, como os demais) que analisa os `uses` de cada unit
  por prefixo de camada e falha o build em dependências proibidas (Domain →
  Application/Infrastructure/API/FireDAC/Data.DB/JSON/Indy/VCL). Também é útil um
  `.dpr` de teste que compile **só** o domínio.

**T-03 — Build diverge do `.dproj` e falha com o app aberto (Baixa)**
- *Evidência:* `Server.dproj` declara 10 plataformas; `build-delphi.cmd` só usa
  `dcc32` e grava em `build\delphi`, o mesmo diretório de onde o usuário executa o
  servidor e o desktop. Hoje o build falhou por arquivo bloqueado.
  A libsodium é qualificada só para Win32 (ADR-0005), então Win64 também exige
  qualificar uma DLL x64.
- *Proposta:* diretório de saída configurável no script. Registrar Win32 como
  plataforma suportada até decisão contrária.

**T-04 — Documentação: nome da versão do Delphi (Baixa)**
- *Evidência:* `AGENTS.md` e `architecture.md` dizem "Delphi 13 Athens". O
  compilador instalado é Studio 37.0 (Delphi 13), cujo codinome é Florence. Athens
  é o Delphi 12. A especificação de refatoração usa "Florence".
- *Proposta:* corrigir o texto na Fase 1.

## 6. Conformidade com a especificação

| Seção da especificação | Situação atual | Achados |
|---|---|---|
| §5 Entidades/VOs/agregados | parcial: só Organization | D-01, D-03, D-04, D-06 |
| §5 `TOrder` como Aggregate Root | não aplicável: pedidos inexistentes e sem regras aprovadas | §3 |
| §5 sem `Double` para dinheiro | conforme | §4 |
| §6 Domain sem FireDAC/JSON/HTTP/VCL | conforme nos `uses`; violado por conteúdo (tabela/rota no domínio) | D-02 |
| §6 verificação automatizada | ausente | T-02 |
| §7 repositórios por agregado, sem TDataSet/SQL | sem TDataSet nos contratos; contratos largos e com autorização | A-01, A-03 |
| §7 posse de memória documentada | implícita (records); não documentada | I-04 |
| §9 sem `SELECT *`, mapeamento centralizado | 4 `SELECT *`; mapeamento espalhado | I-03 |
| §10 UoW por requisição, mesmo contexto | UoW por serviço; duas conexões por requisição | A-02, I-04 |
| §10 commit/rollback/concorrência | conforme (otimista + `BEGIN IMMEDIATE`) | §4 |
| §11 DI por construtor, Composition Root | construtor sim; composição na Infrastructure | I-01 |
| §12 NFEServer | inexistente | §8 D10 |
| §14 testes de domínio sem banco | só Organization/Resources/Images | T-01 |

## 7. Módulo piloto recomendado: Organization

| Critério | Organization | Catalog |
|---|---|---|
| Já tem entidade/VO a evoluir | sim (`TOrganizationEntity`, `TCnpj`) | não (motor genérico) |
| Depende de decisão arquitetural pendente | não | sim: futuro do ADR-0008 (D1) |
| Acoplamento de entrada | baixo: outros módulos só leem `companies`/`establishments` por SQL (`ResolveEstablishment`, `CompanyExists`, `EstablishmentCompany`) | alto: motor compartilhado com cardápios, preços, disponibilidade e salão |
| Rede de segurança existente | 18 testes DUnitX + 8 testes de API | 13 DUnitX (só validação) + 12 de API |
| Exercita problemas transversais | sim: autorização no repositório (A-01), UoW/conexões (A-02), composição (I-01), exceções (A-05) | sim, os mesmos, mais o motor |
| Tamanho | ≈ 790 linhas (4 units) | ≈ 1.700 linhas compartilhadas com outros 6 cadastros |

O piloto Organization permite definir e validar **todos os padrões transversais**
(Shared/IDs, VOs, agregados distintos, repositório sem autorização, política de
acesso em Application, contexto por requisição, Bootstrap, exceções, verificação de
dependências) sem antes decidir o destino do motor de cadastros. Os contratos
`/v1/economic-groups`, `/v1/companies` e `/v1/establishments` e o esquema 001/003 ficam
inalterados. (Corrigido na Fase 1: a versão inicial citava `/v1/groups`.)

**Limitação:** o piloto não exercita relacionamentos entre agregados, imagens nem
dinheiro. O Catalog (Product + Category + Unit + Price) deve ser o primeiro módulo
da Fase 5, depois da decisão D1, porque é a base de pedidos.

## 8. Decisões necessárias antes das próximas fases

| # | Decisão | Opções | Recomendação | Afeta |
|---|---|---|---|---|
| D1 | Futuro do motor declarativo (ADR-0008) | manter tudo; híbrido; substituir | **Híbrido**: agregados explícitos para Product, Price, Menu; motor só para cadastros sem comportamento, até serem migrados | Fases 3/5, novo ADR |
| D2 | Módulo piloto | Organization; Catalog | **Organization** (seção 7) | Fase 3 |
| D3 | Contexto transacional por requisição | manter duas conexões; uma conexão compartilhada por autenticação + operação | **Uma conexão**, preservando gravação da auditoria de negação | ADR-0002/0006 |
| D4 | Serialização de leituras e Argon2 sob bloqueio | manter; GET com transação `DEFERRED`; *touch* de sessão com granularidade | **Medir primeiro** (carga com N clientes simultâneos), decidir com números; mexe em política de sessão aprovada | ADR-0006, segurança |
| D5 | Escopo da PoC de ORM | Trysil, mORMot 2, FireDAC + mapeamento; Aurelius/EntityDAC só como referência (comerciais) | Avaliar contra o esquema real (IDs texto, FKs compostas, versão, gatilho) em **Win32**; Win64 depende de qualificar libsodium x64 | Fase 2 |
| D6 | Container de DI | Spring4D; composição explícita | **Composição explícita**: 4 serviços e ~8 repositórios não justificam container | Bootstrap |
| D7 | Renomeação/movimentação de units | por camada+módulo agora; gradual por módulo | **Gradual**, só nos módulos refatorados, com `.dpr`/testes atualizados na mesma fatia | todas |
| D8 | Política de migração × dados de exemplo | colunas só aditivas; nova migração de exemplo por mudança | registrar em ADR (I-06) | migrações |
| D9 | Modelagem de pedidos/pagamentos/estoque | — | **Bloqueada** até haver regras aprovadas (estados, cancelamento, rodízio, arredondamento) | Fase 5+ |
| D10 | Integração NFEServer | — | requer contrato do NFEServer (endpoints, idempotência, estados), ausente do repositório | Fase 6 |
| D11 | Convenção de idioma | identificadores em inglês, comentários/mensagens em português (atual) | **Preservar** | todas |

## 9. Riscos para as próximas fases

- Refatorar Organization muda o caminho de autorização de rotas de instalação;
  `test-organization-api.py` e `test-security-api.py` precisam rodar a cada fatia.
- Mudanças em autenticação e transação (D3/D4) atingem todas as rotas ao mesmo
  tempo; devem vir em fatia isolada, com o teste de concorrência de sessão
  (regressão citada em `phase-3-report.md`) executado.
- Mover units altera `RhemAliceFood.Server.dpr`, `AdminTool.dpr`, `Tests.dpr` e os
  caminhos `-U` de `build-delphi.cmd`. O `.dproj` do servidor também lista as units.
- O banco de demonstração do usuário não pode ser usado por testes. Os testes atuais
  já usam `%TEMP%`, e qualquer teste novo deve seguir o mesmo padrão.
