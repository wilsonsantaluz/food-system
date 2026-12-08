---
name: delphi-architecture
description: Decide where Delphi code belongs in this blueprint (ring, feature or Core, registration point) and whether a dependency is allowed. Use before creating or splitting a unit, adding a shared/generic type, touching a legacy aggregate unit, or answering "where should this go?" / "may A use B?".
---

> RhemAlice-Food: o código fica em `src/delphi/`. Build: `scripts\build-delphi.cmd`; testes: `scripts\validate.py`; arquitetura: `python scripts/check_architecture.py`. Ignore comandos do blueprint que não existam aqui.

# Placing code in the architecture

Canonical rules: `docs/architecture/ARCHITECTURE.md` and the document it routes
to; for server business contexts, `docs/adr/0028-business-contexts.md` (it supersedes
the one-unit-per-use-case rule of ADR-0026). Read only the section you need.

## 1. Classify the change

Answer in order and write the answers down:

1. **Ring.** Is it a business rule (domain), an operation with permission,
   transaction and audit (application), storage or OS service
   (infrastructure), HTTP transport (api), or VCL presentation (desktop)?
2. **Feature.** Which single feature owns it? If the answer is "several",
   go to step 3.
3. **Core or feature.** Does the code name a concrete entity, route, JSON field
   or permission? Then it belongs in that feature. Is it identical for every
   feature? Then it belongs in `Core`, as a **generic** type
   (`TPage<T>`, `TGridBinder<T>`, `TListController<T>`) with no entity in any
   member name.
4. **Registration.** Does adding it require editing a shared unit? Only the
   registration points in `ARCHITECTURE.md` may change. Any other shared unit
   is an aggregator: stop and redesign. A cohesive application service of one
   business context (ADR-0028) is not an aggregator: it groups that context's
   operations and may use several of its repositories in one transaction.

## 2. Check the dependency

Use `docs/architecture/DEPENDENCY-RULES.md`:

- §1 ring direction; the desktop never references server units.
- §2 Core never references a feature; non-registration units reference at
  most one feature.
- §3 libraries per ring.
- §4 the explicit list of allowed cross-feature dependencies.

A forbidden dependency is not fixed by moving it to the `implementation`
`uses` clause.

## 3. Legacy units

`docs/architecture/FEATURE-STRUCTURE.md#migration-debt` lists the legacy
aggregators and their targets.

- Never copy one as a template.
- They may only shrink. If a planned registration point does not exist yet,
  make the smallest edit in the listed legacy unit and say so in the commit.
- Moving code out of a legacy unit is refactoring work. Do it only inside an
  owner-authorized phase.

## 4. Prefer the simpler design

Before adding an abstraction, check `docs/architecture/ANTI-PATTERNS.md`
(AP-20). An abstraction needs two real consumers or a test seam that is
actually used. Do not add interfaces for use cases, mediators, universal
`IRepository<T>`, view interfaces the controller never calls, or
`initialization`-section self-registration.

## 5. Verify and report

- Compile what changed (AGENTS.md *Build evidence*). `python scripts/validate.py fast`
  alone is not evidence.
- In the report, state the ring, the feature, the registration points edited
  and any legacy unit touched.
