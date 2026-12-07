# Feature structure

Normative for new code ([ADR-0026](../adr/0026-feature-first-architecture.md)).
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
| application | use case | `Execute` with permission check, transaction, audit | commit inside repositories; call other use cases' internals |
| infrastructure | `Repository` | implements the domain ports with parameterized SQL and a sort whitelist | begin/commit transactions; hold its own connection |
| api | `Contracts` | wire records and explicit mapping from application results | contain business rules |
| api | `Controller` | Horse controller: register routes, bind, call one use case, write the response | build SQL, construct repositories, name an action `Create` |
| api | `Module` | registration point: class functions that compose each use case from `TApiRequestContext` (caller owns the result) | be referenced outside its own feature's controller and the composition root (`Api.Modules`, `.dpr`) |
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
3. Application: `Types` and one unit per use case.
4. Infrastructure: repository in `src/infrastructure/<Feature>/`.
5. API: `Contracts`, `Controller`, `Module` in `src/delphi/api/<Feature>/`; `uses` +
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

