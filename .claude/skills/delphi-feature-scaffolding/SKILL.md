---
name: delphi-feature-scaffolding
description: Add a new feature/module (entity, CRUD, screen, endpoint, use cases) to the Delphi blueprint as a vertical slice across domain, application, infrastructure, API and VCL desktop, editing only registration points. Use when asked to create a new registry, module, cadastro, CRUD, use case set or desktop screen.
---

> RhemAlice-Food: o código fica em `src/delphi/`. Build: `scripts\build-delphi.cmd`; testes: `scripts\validate.py`; arquitetura: `python scripts/check_architecture.py`. Ignore comandos do blueprint que não existam aqui.

# Scaffolding a feature

Structure and checklist: `docs/architecture/FEATURE-STRUCTURE.md`. Names:
`docs/architecture/NAMING-CONVENTIONS.md`.

## 0. Preconditions: stop if they fail

1. Read `AGENTS.md` once.
2. **The target Core pieces must exist.** A target-layout feature needs
   `Domain.Core.Paging`, `Api.Core.RequestContext`, `RhemAliceFood.Api.Modules`,
   `Desktop.Core.Http`, `Desktop.Core.Grid`, `Desktop.Core.ListController`,
   `Desktop.Core.Screens` and `RhemAliceFood.Desktop.Modules`. Search for them
   (Git Bash, or the Grep tool):

   ```bash
   rg -l "unit Blueprint\.(Domain\.Core\.Paging|Api\.Modules|Desktop\.Core\.Grid|Desktop\.Core\.Screens|Desktop\.Modules)" src
   ```

   If any is missing, **stop and report**. Creating Core is refactoring work
   (audit §5, phases 1–4) and needs the owner's authorization. Do not
   improvise a Core type inside the feature, and do not add the feature to a
   legacy aggregator without the owner's decision.
3. **Generator.** For a CRUD feature, start with `python scripts/new_feature.py --name Supplier --plural Suppliers --dry-run`,
   then without `--dry-run`. It copies the Customers slice (fields name and
   e-mail) with migration, tests and registrations, and refuses an existing
   feature. Then adapt fields, captions and rules; the steps below are the
   checklist for that review.

## 1. Plan the slice

List the files from the "What a feature contains" table that this feature
needs, and nothing more: a read-only feature has no edit use cases and no
editor. Confirm with the user when scope is ambiguous: which fields, which
permissions, whether there is a desktop screen.

## 2. Create, inner rings first

1. `database/migrations/NNN_<feature>.sql`: next number, additive, no
   `COMMIT`/`ROLLBACK`/`CONNECT`.
2. Domain: entity with invariants and ports; permission codes in the
   permission catalog.
3. Application: `Types` and one unit per use case. Each use case checks its
   permission, runs `RunInTransaction`, audits, and returns typed results.
4. Infrastructure: repository with parameterized SQL and an explicit sort
   whitelist. It never commits and never interpolates client identifiers.
5. API in `src/delphi/api/<Feature>/`: `Contracts`, `Module` (class functions that
   compose each use case from `TApiRequestContext`; caller owns the result),
   `Controller` (actions `List/Get/Post/Put/Delete`, never `Create`; each
   obtains one use case from its module and frees it in `try/finally`).
   `RhemAliceFood.Api.Modules` is not edited. Reference: `src/delphi/api/Customers/`.
6. Desktop: use the `delphi-vcl-mvc` skill for `Gateway`, `Grid`,
   `Controller`, `Frame` (.pas/.dfm) and `Module`; one line in
   `RhemAliceFood.Desktop.Modules`; a menu button with `HelpKeyword` in the Main
   DFM.
7. Projects: `uses` + `DCCReference` (forms/frames also `<Form>`/`<FormType>`)
   in both `.dpr`/`.dproj`.
8. Tests: use the `delphi-testing` skill.
9. Docs: `docs/api/contracts.md`, `docs/api/openapi.yaml`.

If any step needs an edit outside the feature folders and the registration
points, stop: the design is wrong (`delphi-architecture` skill).

## 3. Evidence

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/build.ps1 -Target All -RhemaVclRoot <rhema>
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/build.ps1 -Target CoreTests -Run
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/integration.ps1
python scripts/validate.py fast
```

Fix every error, warning and hint emitted for this repository's code. Record
the commands and results in `docs/validation.md`. Visual review of the new
screen belongs to the owner: never launch the desktop or capture screens.
