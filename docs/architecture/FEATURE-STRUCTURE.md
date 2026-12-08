# Feature structure

> Para o servidor, o [ADR-0028](../adr/0028-business-contexts.md) governa: contextos de negócio com serviços coesos, sem caso de uso ou controller obrigatório por operação ou entidade. Este arquivo descreve o layout legado dos contextos ainda não migrados e o desktop. Ordem e estado: [CONTINUATION](CONTINUATION.md).

Normative for new code ([ADR-0026](../adr/0026-feature-first-architecture.md), revisto para o servidor pelo ADR-0028).
Names: [NAMING-CONVENTIONS](NAMING-CONVENTIONS.md). Allowed references:
[DEPENDENCY-RULES](DEPENDENCY-RULES.md).

## Target tree

```
src/
  domain/
    Core/            Errors, Paging (TPageQuery, TPage<T>), UnitOfWork (IUnitOfWork, IIdGenerator), Audit (IAuditWriter)
    Identity/        Identity, Sessions, Passwords (ports), Permissions (catalog — registration point)
    <Feature>/       <Entity>, Repository (ports for the feature)
  application/
    Core/            Authorization (IIdentityPolicy), Transactions (RunInTransaction)
    <Feature>/       Types, one unit per use case (Create<Entity>, Update<Entity>, Delete<Entity>, Get<Entity>, List<Feature>)
  infrastructure/
    Core/            Persistence (connection, UoW, ids, audit — no entity), Repository (base: paging, sort whitelist)
    Security/        Passwords
    <Feature>/       Repository
  api/
    Core/            Host, Middleware, Transport, Errors, RequestContext
    <Feature>/       Contracts, Controller, Module
    RhemAliceFood.Api.Modules.pas          request composition (persistence, log, authentication)
    RhemAliceFood.Api.Server.dpr
  desktop/
    Core/            Http, Session, Grid (TGridBinder<T>, TGridRowMapper<T>), ListController (TListController<T>), Frame, Screens
    Shell/           Main (.pas/.dfm), Login (.pas/.dfm)
    <Feature>/       Gateway, Grid, Controller, Frame (.pas/.dfm), Module
    RhemAliceFood.Desktop.Modules.pas      registration point
    RhemAliceFood.Desktop.dpr
tests/delphi/
  Core/  <Feature>/  Architecture/
database/migrations/                  NNN_name.sql
```

Features: `Organization`, `Identity`, `Users`, `Roles`, `Audit`, `Customers`, `Catalog`, `Floor`, `Orders`, `Cash`, `Production`, `Printing`, `Stock`, `Fiscal`, `SelfService`, `PublicPanel`, `Reports`, `Operations`.

Neste projeto os frames são `inline` no `Main.dfm` (criá-los em execução falha na VCL), então
`Desktop.Shell.Main` e `Desktop.Shell.Login` são os pontos de registro das telas.

## What a feature contains

A feature includes only the roles it needs. A read-only screen has no edit use
cases; a feature without persistence has no repository.

| Ring | Role | Responsibility | Must not |
|---|---|---|---|
| domain | `<Entity>` | identity, invariants, behavior; raises `Domain.Core.Errors` | know persistence, HTTP or JSON |
| domain | `Repository` | ports the feature needs (commands and queries) | expose FireDAC, SQL or rowid |
| application | `Types` | typed inputs and results (`TCreate<Entity>Input`, `T<Entity>Result`, `TPage<T<Entity>Result>`) | contain JSON or storage types |
| application | use case or cohesive service (ADR-0028) | Legado: `Execute` per use case. ADR-0028: one service per context grouping its related operations, each with permission check, transaction, audit; a separate use case only for a complex flow | commit inside repositories; call other services' or use cases' internals |
| infrastructure | `Repository` | implements the domain ports with parameterized SQL and a sort whitelist | begin/commit transactions; hold its own connection |
| api | `Contracts` | wire records and explicit mapping from application results | contain business rules |
| api | `Controller` | Horse controller: register routes, bind, call one use case, write the response | build SQL, construct repositories, name an action `Create` |
| api | `Module` (legado) | registration point of a legacy feature: class functions that compose each use case from `TApiRequestContext` (caller owns the result). Contexts migrated to ADR-0028 have no `Module`: the controller goes in `Api/Controllers` and the factories in `Bootstrap.Services` | be referenced outside its own feature's controller and the composition root (`Api.Modules`, `.dpr`) |
| desktop | `Gateway` | `I<Feature>Gateway` + HTTP implementation; JSON ⇄ typed rows | hold UI state |
| desktop | `Grid` | `T<Entity>GridMapper` (row → grid JSON, key) | define columns in code if the DFM can hold them |
| desktop | `Controller` | browse/edit state, paging policy, validation feedback, commands | touch VCL controls, JSON or HTTP directly |
| desktop | `Frame` (.pas/.dfm) | passive view: fixed layout in DFM, render, forward events | call HTTP, parse JSON, decide paging, apply business rules |
| desktop | `Module` | `TScreenDescriptor` (id, title, icon, permission, frame class) | create anything at unit initialization |
| tests | `<Feature>/…Tests` | domain, use cases with fakes, desktop controller with fake gateway | open a VCL window or a business database |

## Adding a feature (checklist)

1. Migration `database/migrations/NNN_<feature>.sql`: additive; no
   `COMMIT`/`ROLLBACK`/`CONNECT`; never edit a shipped migration.
2. Domain: entity and ports in `src/domain/<Feature>/`; permission codes in the
   permission catalog.
3. Application: `Types`; one cohesive service per business context (ADR-0028, modelo: People,
   `Application/Services/People`); a use case unit only for a complex flow. Legado: one unit per use
   case until the context is migrated ([CONTINUATION](CONTINUATION.md), "Como migrar um contexto").
4. Infrastructure: repository in `src/infrastructure/<Feature>/`.
5. API: ADR-0028 contexts take one controller in `src/delphi/Api/Controllers/` and factories in
   `Bootstrap.Services` (see CONTINUATION, "Como migrar um contexto"). Legado: `Contracts`,
   `Controller`, `Module` in `src/delphi/api/<Feature>/`. `uses` +
   `DCCReference` in the API project (`scripts/sync_project_units.py`).
   Register the controller in the composition root.
6. Desktop: `Gateway`, `Grid`, `Controller`, `Frame` (.pas/.dfm), `Module`;
   one line in `RhemAliceFood.Desktop.Modules`; menu button in the Main DFM with
   `HelpKeyword = '<screen-id>'`; `uses` + `DCCReference` + `<Form>` in the
   desktop project.
7. Tests in `tests/delphi/<Feature>/`; update `docs/api/contracts.md` and
   `docs/api/openapi.yaml`.
8. Build evidence (AGENTS.md): `scripts/build.ps1 -Target All`, DUnitX,
   `scripts/integration.ps1` when the HTTP surface changed, and
   `python scripts/validate.py fast`.

If step 5 or 6 forces an edit to any other shared unit, stop. Either that unit
is an aggregator (see below), or the change belongs in Core as a generic type.

## Migration debt

See [refactoring-roadmap](refactoring-roadmap.md) and `scripts/architecture-baseline.json`.

