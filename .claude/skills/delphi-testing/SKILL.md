---
name: delphi-testing
description: Write and run automated tests for the Delphi blueprint — DUnitX unit tests per feature with fakes, persistence tests on a disposable Firebird database, desktop controller tests with fake gateways, HTTP integration, leak detection and architecture conformance checks. Use when adding tests, running suites, or proving a Delphi change works.
---

> RhemAlice-Food: o código fica em `src/delphi/`. Build: `scripts\build-delphi.cmd`; testes: `scripts\validate.py`; arquitetura: `python scripts/check_architecture.py`. Ignore comandos do blueprint que não existam aqui.

# Testing

Headless only. Never launch the desktop, automate the GUI or touch a business
database.

## Suites and commands

| Suite | Project | Command | Needs |
|---|---|---|---|
| Core DUnitX (domain, application, desktop controllers) | `tests/delphi/RhemAliceFood.Tests.dproj` | `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/build.ps1 -Target CoreTests -Run` | Delphi 13 |
| Persistence DUnitX | `tests/delphi/RhemAliceFood.Persistence.Tests.dproj` | same with `-Target PersistenceTests -Run` | `BLUEPRINT_TEST_DB` = fresh migrated disposable DB, `BLUEPRINT_FB_CLIENT` |
| HTTP integration (51 assertions) | `scripts/integration.ps1` | `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/integration.ps1` | built API, `build/firebird-5.0.4-x86` |
| Static / architecture | `scripts/validate.py` | `python scripts/validate.py fast` | Python |
| Full profile | `scripts/validate.py` | `python scripts/validate.py full` with `BLUEPRINT_TEST_EXE` | owner authorization for release closure |

Disposable database for persistence tests (confined to
`build/database-tests`):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/migrate-test-db.ps1 -FirebirdRoot build/firebird-5.0.4-x86 -Database build/database-tests/unit-<guid>.fdb -Create
```

Set the environment variables, run, then remove the variables and the file in
a `finally` block.

## Where tests go

`tests/delphi/<Feature>/RhemAliceFood.Tests.<Feature>.<Subject>.pas`, fixture
`T<Subject>Tests`, methods named after the behavior. Core tests in
`tests/delphi/Core/`. Register each unit in the right `.dpr` and as a
`DCCReference` in its `.dproj`. `RhemAliceFood.Management.Tests.pas` is legacy: add
new cases to the feature folder instead.

## What to test per role

| Role | Test | Seam |
|---|---|---|
| Domain entity | invariants, behavior, error type | none |
| Use case or service operation | permission denied, validation, success, version conflict, rollback on failure, audit written | fake repository, fake UoW (records begin/commit/rollback), fake ids, fake audit, fake policy |
| Repository | SQL behavior, sort whitelist, version predicate, unique conflict | disposable Firebird (persistence suite) |
| API | status codes, ETag/If-Match, RBAC, request_id | integration script |
| Desktop controller | state transitions (new/edit/cancel), paging policy, validation feedback, gateway calls | fake `I<Feature>Gateway`; no VCL window |
| Grid mapper / gateway JSON | round trip of every field, nulls, arrays, Unicode | recorded JSON strings |

Fakes are small classes implementing the port; prefer them over a mocking
framework. Shared fakes live in `tests/delphi/Core/RhemAliceFood.Tests.Core.Fakes.pas`.

## Memory

- Test runners and debug builds set `ReportMemoryLeaksOnShutdown := True`.
- DUnitX "Tests Leaked: 0" means something only if a leak monitor is linked.
  Check the test `.dpr` before relying on it, and say so in the report.
- Free everything a test creates: `try/finally` or `[TearDown]`.

## Architecture conformance

`scripts/check_architecture.py` runs in `validate.py fast`. Rules and status:
`docs/architecture/DEPENDENCY-RULES.md#enforcement`. When adding or changing a
rule, add a failing fixture under `tests/architecture/fixtures/` that proves the
rule fires, and a clean case that proves it does not over-match.

## Reporting

Record the exact command, counts (found/passed/failed/errored/ignored/leaked)
and blockers in `docs/validation.md`. A suite that could not run is
**not verified**, with the reason. Skipped is never passed.
