# Guia: como adicionar um módulo

Exemplo real: **grupos econômicos** (`/v1/economic-groups`). Os passos são os mesmos para um
módulo novo (ex.: comandas). Leia os arquivos citados; este guia não repete o código inteiro.

## 1. Esquema (migração nova, nunca editar uma publicada)

Acrescente `TMigration.New(<próxima versão>, '<nnn>_<nome>', [...])` em
`Infrastructure/Migrations/RhemAliceFood.Infrastructure.Migrations.Schema.pas`, em SQL do
Firebird. Para entidade mapeada pelo Trysil:

- `id VARCHAR(36)` (UUID, chave de negócio) + `rowid INTEGER NOT NULL UNIQUE` (chave técnica);
- `CREATE SEQUENCE seq_<tabela>` e o gatilho `StampTrigger('<tabela>', True, True)`;
- `active SMALLINT`, `version INTEGER` (concorrência otimista), `created_at`/`updated_at`;
- dinheiro em centavos `BIGINT`; FKs compostas com `company_id`/`establishment_id` para o
  isolamento entre empresas; `"POSITION"`/`"VALUE"` entre aspas (palavras reservadas).

## 2. Entidade (Domain/Entities)

`RhemAliceFood.Domain.Entities.EconomicGroup.pas`: classe com `[TTable]`, `[TSequence]`,
`[TPrimaryKey] [TColumn('rowid')]`, `[TVersionColumn]`. Campos privados; alteração só por
métodos com regra (`Define`, `Change`, `Validate`, `Stamp`). Value Objects quando agregam
significado: `TEntityId`, `TDisplayName`, `TCnpj` (`Domain/ValueObjects`). O Domain só usa
`Trysil.Attributes`/`Trysil.Types`; nada de FireDAC, SQL, HTTP ou JSON. A entidade pertence
ao `TAppDbContext`: nunca chame `Free` nela.

## 3. Contrato do repositório (Domain/Interfaces)

`RhemAliceFood.Domain.Interfaces.EconomicGroupRepository.pas`: `New`, `FindById`, `List`,
`Add`, `Update`. Métodos com significado de negócio, não um CRUD genérico exposto.

## 4. Implementação Trysil (Infrastructure/Repositories)

`RhemAliceFood.Infrastructure.Repositories.EconomicGroup.pas` herda `TRepository<T>`
(`Repositories.Base`: paginação, filtro, versão, tradução de erro de FK/unicidade) e só
preenche os ganchos `Loaded`, `MarkCreated`, `MarkUpdated`. Consulta complexa, relatório ou
autorização: SQL parametrizado na mesma conexão (`FDb.Connection`), nunca concatenando
valores do cliente.

## 5. Serviço de aplicação (Application/Services)

`RhemAliceFood.Application.Services.Organization.pas`: recebe por construtor `IUnitOfWork`,
repositórios, acesso (`IOrganizationAccess`) e auditoria. Cada operação:
transação curta → autentica/autoriza → regra na entidade → repositório → auditoria → commit.
Sem chamadas HTTP externas ou operações demoradas dentro da transação. Erros de regra são
exceções do Domain (`EDomainValidation` 422, `EVersionConflict` 412, `EDuplicateRecord` 409).

## 6. Controller Horse (Api/Controllers)

`RhemAliceFood.Api.Controllers.EconomicGroups.pas` (+ base `Controllers.Organization`):
`RegisterRoutes` registra verbo e caminho (`THorse.Get('/v1/economic-groups/:id', ReadRow)`).
O handler lê parâmetros (`Req.Params`, `QueryValue`, `ReadJsonObject`, `ReadIfMatch`),
obtém o contexto (`TApiRequestContext.Current(Req)`) e o serviço do escopo
(`TApiScope.Resolve<TOrganizationService>(Req)`), chama o serviço e escreve
`WriteEtag` + `WriteJson`. Sem SQL, transação, regra de negócio ou criação de repositório.
Erros: levante a exceção; o middleware converte no contrato `{"error","request_id"}`.

## 7. Composition Root (Bootstrap/DependencyInjection)

- Factory do serviço (ex.: `TOrganizationServiceFactory.CreateOrganizationService`): cria o
  `TAppDbContext` da requisição e injeta os repositórios.
- No registrador de escopo: `ARequest.Services.AddFactory(TOrganizationService, ...)`.
- Na lista de controllers de `TRhemAliceFoodApiServer.Create`: `TEconomicGroupsController.Create`.
- Novas units também no `RhemAliceFood.Server.dpr` (e no `.dproj` pelo IDE).

## 8. Testes

- DUnitX (`tests/delphi`): repositório/entidade em Firebird temporário, como
  `RhemAliceFood.OrganizationRepository.Tests.pas` (versão 1, conflito de versão, FK,
  unicidade). Registre a unit em `RhemAliceFood.Tests.dpr`.
- API (`scripts/test-<módulo>-api.py`): servidor real + AdminTool em diretório temporário,
  como `scripts/test-organization-api.py` (status, ETag, If-Match, 401/403/404/409/412/422,
  auditoria). Consultas diretas ao banco pelo `fbdb.connect(...)`.
- Rode `scripts\test-delphi.cmd` e os scripts Python com `RHEMALICE_FOOD_BUILD_DIR`.
