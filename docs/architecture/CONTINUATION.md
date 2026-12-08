# Continuação: migração para contextos de negócio

Retrato em 2026-12-08. Decisão: [ADR-0028](../adr/0028-business-contexts.md). Histórico anterior
(feature-first, ADR-0026): [refactoring-roadmap.md](refactoring-roadmap.md).

## Onde está

- **People migrado** (referência): entidades `Domain/Entities/People`, contratos
  `Domain/Repositories/People`, `TCustomerService` e `TSupplierService` com DTOs e mappers em
  `Application/Services/People`, `ReceiveCustomerPayment` em `Application/UseCases/People`,
  repositórios Trysil e conta-corrente em `Infrastructure/Repositories/People`,
  `TPeopleController` em `Api/Controllers`, composição em `Bootstrap/RhemAliceFood.Bootstrap.Services`.
  Migração 033 dá `rowid` + `seq_<tabela>` a customers, customer_addresses e suppliers.
- Base compartilhada criada: `TScopedEntity` (Domain.Core.Entity), `IScopedRepository<T>`
  (Domain.Core.Listing), `TScopedService`/`TCaller` (Application.Core.Service),
  `TEntityRepository`/`TScopedRow`/`TListSpec` (Infrastructure.Core.TrysilRepository),
  `TJson` (Api.Core.Json), `RequestCaller` (Api.Core.RequestContext).
- Demais contextos ainda no formato do ADR-0026 (um caso de uso por unit, `Api.<Feature>.Module`).

## Como migrar um contexto (um lote compilável)

1. Migração aditiva: `rowid` + `seq_<tabela>` + gatilho de carimbo (`Migration033` é o modelo).
2. Entidades `TScopedEntity` com `Define`/`Change`/`Restore` e validação no domínio.
3. Contratos `I<Entidade>Repository = interface(IScopedRepository<T>)`; especializados só para o
   que não é CRUD.
4. Linhas `TScopedRow` + `TEntityRepository` com `ListSpec` reproduzindo busca, filtros, ordenação
   e ordem padrão atuais (o contrato HTTP não muda).
5. Serviços coesos sobre `TScopedService`, com DTOs e mapper; use cases só para fluxos próprios.
6. Um controller por contexto em `Api/Controllers`, usando `TJson`; registrar em
   `Bootstrap.DependencyInjection` e as factories em `Bootstrap.Services`.
7. Apagar as units antigas, atualizar `.dpr`/`.dproj`, portar os testes, compilar, rodar DUnitX,
   `scripts/test-<area>-api.py` e `python scripts/check_architecture.py`.

Ordem sugerida: Financial (Cash), Dashboard (Reports), Floor, Catalog, Stock, Fiscal, Sales,
Administration (Organization/Users/Roles; unifica `Domain.Core.Repositories.TListQuery` e o
`List` antigo do repositório genérico), Printing, PublicPanel.

## Legado que sai com o último contexto

`Application.Core.ScopedUseCase`, `Infrastructure.Core.ScopedTable`, `Api.Core.Resources.TBodyReader`,
`Api.<Feature>.Module`, `Domain.Core.Repositories`.

## Decisões em aberto

- Consolidar as migrações num esquema único descarta bancos existentes: não foi feito.
- `GetSalesReport` perde a auditoria de acesso negado por causa do rollback.
- Corpo inválido enviado por usuário sem permissão pode responder 422 em vez de 403.

## Armadilhas

- Genérico declarado na interface não pode chamar rotina local da implementation (E2506): o
  trabalho vai para método de classe não genérico.
- `FireDAC.ExecSQLScalar` sem linhas devolve `Empty`, não `Null`.
- `scripts\build-delphi.cmd` atualiza a instalação local; só compilar: `RHEMALICE_FOOD_NO_DEPLOY=1`.
- Texto opcional nas linhas Trysil é `TTNullable<String>` (`NullIfEmpty`): vazio vira NULL, como antes.

## Validar

```text
scripts\build-delphi.cmd
build\delphi\RhemAliceFood.Tests.exe -exit:Continue
python scripts/check_architecture.py
python scripts/test-<area>-api.py
```
