---
name: delphi-code-review
description: Review Delphi changes in this blueprint for architecture (dependency direction, Core genericity, aggregators, registration points), ownership and memory, VCL MVC boundaries, DFM rules, tests and build evidence. Use when asked to review a diff, branch, PR or set of Delphi units, or before reporting Delphi work as done.
---

> RhemAlice-Food: o código fica em `src/delphi/`. Build: `scripts\build-delphi.cmd`; testes: `scripts\validate.py`; arquitetura: `python scripts/check_architecture.py`. Ignore comandos do blueprint que não existam aqui.

# Reviewing Delphi changes

Review the diff (`git diff <base>...HEAD`), opening only the changed ranges plus
the declarations they depend on. Report findings as
`path:line — rule — problem — fix`, most severe first. Put defects first,
risks second and nits last. If nothing is wrong, say so.

## 1. Evidence (blocking)

- Was every changed `.pas`/`.dpr`/`.dfm`/`.dproj` compiled with
  `scripts/build.ps1`, and is the output recorded? If not: **not verified**.
- Is every warning, hint and error for this repository's code fixed?
  Third-party hints are recorded as upstream, not edited.
- New units listed as `DCCReference` (forms with `<Form>`/`<FormType>`)?

## 2. Architecture (`docs/architecture/DEPENDENCY-RULES.md`)

- Ring direction respected in both `uses` clauses; the desktop references no
  server unit.
- No `Core` unit names an entity, route, JSON field or permission.
- No non-registration unit references two features.
- Shared files edited are only registration points. Any other shared file that
  changes per feature = aggregator (ANTI-PATTERNS AP-01). A cohesive service of one
  business context (ADR-0028) is not an aggregator; it may use several repositories of
  that context in one transaction.
- A legacy unit from FEATURE-STRUCTURE *migration debt* may only shrink.
- Folder matches the unit name's ring and feature or context (DEPENDENCY-RULES, ADR-0028
  layout); names follow NAMING-CONVENTIONS (no method named `Create`/`Destroy`).

Quick read-only probes (Git Bash, or the Grep tool):

```bash
rg -n "^\s*Blueprint\.(Domain|Application|Infrastructure|Api)\." src/delphi/desktop
rg -n "Blueprint\.Infrastructure\." src/delphi/api --glob "!*Module.pas" --glob "!*.dpr"
rg -n "function Create\(|procedure Create\(" src/delphi/api
```

## 3. Ownership (`docs/architecture/MEMORY-MANAGEMENT.md`)

- Every `X := T….Create(` into a field: where is it freed? Is it a
  `TComponent` with Owner? Is it an interface?
- Every local object in `try/finally`; no `Free` on interface-held instances.
- No object and interface references to the same instance.
- Returned objects: is the transfer of ownership documented, and does the
  caller free it?
- Lifetime order: long-lived services outlive their users; no FireDAC
  connection crosses threads; no Dext Transient class registration.
- Anonymous methods: no captured `Result` (E2555); no capture of an object
  that can die first.

## 4. Behavior and contracts

- Use case or service operation: permission check before writes, `RunInTransaction`,
  audit inside the transaction, typed result. Repositories never commit.
- SQL parameterized; sort/search fields whitelisted.
- HTTP: status codes, `ETag`/`If-Match`, `request_id`, no secrets or stack
  traces; `docs/api/*` updated when the surface changed.
- Desktop: view passive, controller owns state, the server is the authority on
  validation.

## 5. Tests

- New behavior has DUnitX tests in the feature's test folder (fakes for
  ports, a fake gateway for desktop controllers).
- Integration run when the HTTP surface changed.
- No test opens a VCL window or a business database.

## 6. Simplicity (`docs/architecture/ANTI-PATTERNS.md`)

Flag abstractions without two consumers or a used test seam, repeated
per-entity shapes that should be generic, and libraries used for a single
call.
