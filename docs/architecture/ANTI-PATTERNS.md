> Padrão herdado do delphi-ai-blueprint. Exemplos de features são ilustrativos.

# Anti-patterns

Each entry: how to recognize it, why it hurts, what to do instead, and where it
still exists (legacy debt; do not copy). Evidence: audit 2026-12.

## Structure

### AP-01 Aggregator unit
- **Smell:** one unit or class gains a member, record or `case` branch for
  every new entity (`ShowCustomers`, `ShowUsers`, `ListRoles`, …).
- **Why:** every feature edits the same file; merge conflicts; recompiles
  everything; the unit grows without bound.
- **Instead:** generic type in `Core` + specialization in the feature. Only
  registration points grow, one line per feature.
- **Seen in:** none open. Removed:
  `Infrastructure.Management` (phase 5),
  `Desktop.Grid.Adapter`, `Desktop.Api`, `Api.Contracts`, `Domain.Management`.

### AP-02 "One X for everything" rule
- **Smell:** a guideline that says a concern lives in *one* adapter, client or
  helper, without saying it must be entity-agnostic.
- **Why:** it reads as permission to centralize entity code. The former
  contract line "grid JSON conversion belongs to one adapter" created AP-01.
- **Instead:** "one **generic** mechanism in Core; entity mapping in the
  feature".

### AP-03 Service locator
- **Smell:** code asks a context for its dependencies
  (`ScopeOf(AContext).CreateCustomer`, `Container.Resolve<T>` inside business
  code, global getters).
- **Why:** dependencies are hidden; the locator grows with every use case;
  ordering bugs (a use case built before authentication keeps an anonymous
  policy).
- **Instead:** constructor injection, with composition done by the feature's
  `Module` at the registration point.
- **Seen in:** `Api.Scope` (removed in phase 4).

### AP-04 Magic numbers as identity
- **Smell:** `case Tag of 0: … 1: …`, loops `for Tag := 0 to 5`, the same
  integer kept in sync in several units and the DFM.
- **Instead:** a `TScreenDescriptor` with a string id; DFM buttons carry the id
  in `HelpKeyword`.
- **Seen in:** `Desktop.Main`, `Desktop.Navigation`.

### AP-05 Cross-feature reach-in
- **Smell:** feature A uses feature B's repository, controller or frame.
- **Instead:** depend on B's domain port only, listed in
  [DEPENDENCY-RULES §4](DEPENDENCY-RULES.md#4-allowed-cross-feature-dependencies),
  or give A its own read port.

### AP-06 Moving files and calling it architecture
- **Smell:** a "refactoring" that renames folders but leaves the same
  aggregators, the same locator and the same ownership.
- **Instead:** measure coupling (fan-in, units edited per feature) before and
  after; a structural change must reduce those numbers.

## Presentation (VCL)

### AP-10 Smart view
- **Smell:** the frame decides paging mode, retries `Reload` recursively,
  builds JSON, validates business rules or calls HTTP.
- **Instead:** the controller owns state and policy; the view renders and
  forwards events. Paging policy lives once, in `TListController<T>`.
- **Seen in:** `Customers.Frame.Reload` (client/server mode switch).

### AP-11 Fixed layout built in code
- **Smell:** `AddColumn(...)`, `TButton.Create(Self)` for controls that never
  change.
- **Why:** kills designer editing and RAD productivity.
- **Instead:** serialize fixed controls in the DFM (grid columns included, via
  `Header.Columns`); create controls at runtime only for data-driven content.

### AP-12 JSON round trip for selection
- **Smell:** rebuilding a typed record from the grid's JSON row
  (`RowTextArray`, `RowInt`) to learn what the user selected.
- **Instead:** the binder keeps the typed page (`TArray<T>`) and finds the
  selected item by key.

### AP-13 Duplicated business rules on the desktop
- **Smell:** the desktop re-implements domain validation, and the two drift
  apart (desktop: `Pos('@') = 0`; domain: `Pos('@') > 1`, no spaces).
- **Instead:** the desktop checks presence and format for UX only; the server
  is the authority, and its 422 message is shown to the user.

## Application and API

### AP-20 Interface for everything
- **Smell:** `ICreateCustomer` with a single implementation, a mediator or
  command bus, `IRepository<T>` for every entity, `I<Feature>View` when the
  controller does not need to call the view.
- **Instead:** interfaces only at real boundaries (ports, gateways) or where
  they enable a test seam that is used.

### AP-21 Repeated per-entity shapes
- **Smell:** `TCustomerListResult`, `TUserListResult`, `TRoleListResult`, …
  with identical fields; five near-identical `XxxPageOf` functions.
- **Instead:** `TPage<T>` and one generic mapper (verify Dext serialization of
  generic records first).

### AP-22 Parallel exception hierarchies
- **Smell:** `ECustomerNotFound` and `EResourceNotFound`; the error mapper
  grows with every entity.
- **Instead:** a closed hierarchy in `Domain.Core.Errors` (`EValidation`,
  `ENotFound`, `EStaleVersion`, `EConflict`, `EUnauthenticated`, `EForbidden`),
  mapped to HTTP by base class.

### AP-23 Shadowing constructors
- **Smell:** a method named `Create` (or `Destroy`) that is not a
  constructor/destructor, e.g. a controller action.
- **Instead:** verb names (`Post`, `Put`, `Delete`).

### AP-24 Library used for one call
- **Smell:** a framework pulled in for a single operation while everything
  else bypasses it (Trysil: one `Get` + `Refresh`, three round trips to read one
  row; all other access is FireDAC SQL).
- **Instead:** adopt it consistently or keep only the part that is used; record
  the decision in an ADR. Never replace a library without a technical reason.

## Memory

### AP-30 Created in `Bind`, never freed
- **Smell:** `FController := T…Controller.Create(...)` in `Bind`/`FormCreate`
  with no destructor.
- **Seen in:** eight desktop screens (MEMORY-MANAGEMENT, O1).

### AP-31 Owner dies first
- **Smell:** a long-lived service freed while forms still reference it.
- **Seen in:** `RhemAliceFood.Desktop.dpr` (O2).

### AP-32 Mixed ownership
- **Smell:** an object field and an interface field to the same instance.
- **Seen in:** `TApiScope` (O4, removed in phase 4); `TScopedRepository` (removed in phase 5).

## Process

### AP-40 Static checks as proof
- **Smell:** "validate.py fast passed, so it works".
- **Instead:** compile with `scripts/build.ps1`, run DUnitX and integration, and
  record the output (AGENTS.md *Build evidence*).

### AP-41 Generator that emits a different architecture
- **Smell:** scaffolding produces names, folders or dependencies that the real
  code does not use (`Domain.Interfaces.*`, `src/generated/`, a dependency on
  `Domain.Management`).
- **Instead:** the generator emits the reference feature's structure, and CI
  compiles a generated sample.
