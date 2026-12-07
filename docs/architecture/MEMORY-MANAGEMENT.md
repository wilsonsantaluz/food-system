> Padrão herdado do delphi-ai-blueprint. Exemplos de features são ilustrativos.

# Memory management and ownership

Normative. Delphi Win32 has no garbage collector: every object has exactly one
owner, and that owner is visible in the code.

## The rules

1. **One owner per instance.** An instance is owned by exactly one of the
   following: a field freed in the destructor, a local freed in `try/finally`,
   a VCL `Owner`, interface reference counting, or a container with
   `OwnsObjects`. Never by two.
2. **Do not mix object and interface references to the same instance.** If a
   class implements an interface through `TInterfacedObject`, keep only
   interface references to it, or derive from a non-counted base and free it
   explicitly. Holding both an object field and an interface "keep-alive" field
   is a defect (the former `TScopedRepository`, removed in phase 5), not a pattern.
3. **Free in reverse order of creation**, consumers before what they consume.
4. **Whoever creates, frees**, unless the creation function documents a
   transfer: `// Caller owns the returned object.` in the interface section.
   Borrowed parameters are never freed by the callee.
5. **Everything created in `Create`, `Bind` or `FormCreate` is released in
   `Destroy` or `FormDestroy`**, or is a `TComponent` created with `Self` as
   Owner.
6. **Records and dynamic arrays for data.** DTOs, inputs, results, rows and
   pages are records or `TArray<T>`: managed, copied, never freed. Use classes
   only for behavior or identity (entities, services, controllers, views).
7. **Debug builds report leaks.** Every executable and test runner sets
   `ReportMemoryLeaksOnShutdown := True` under `{$IFDEF DEBUG}`. A leak report
   is a defect, not noise.

## Patterns

| Situation | Pattern |
|---|---|
| Temporary object (`TJSONObject`, `TFDQuery`, `TStringList`) | local + `try/finally Free` |
| Object returned to the caller | document "caller owns"; caller uses `try/finally` |
| Port or service (repository, gateway, UoW, policy) | interface, reference counted; no `Free` |
| Use case in the API | created and freed by the caller (`try/finally`), or registered **Scoped** in Dext; never Transient |
| Screen controller | field of the frame, freed in the frame's destructor; or created with the frame as Owner if it is a `TComponent` |
| Generic helper attached to a view (`TGridBinder<T>`) | `TComponent` descendant with the frame as Owner |
| VCL control created at runtime (data-driven content only) | `Owner` = form/frame and `Parent` set |
| Collection of objects | `TObjectList<T>.Create(True)` or `TCollections.CreateObjectList<T>(True)`; state `OwnsObjects` explicitly |
| Domain entity from a repository | `FindById` transfers ownership; the use case frees it in `finally` |
| Trysil-tracked rows | owned by the Trysil context identity map; never freed manually |
| Back reference that would form a cycle | `[Weak]` interface reference, or a plain object pointer documented as borrowed |
| Anonymous method queued with `TThread.ForceQueue`/`Queue` | must not capture an object that can be destroyed first; check a guard or cancel on destroy |

## Lifetimes

| Scope | Lives | Examples |
|---|---|---|
| Process (API) | from start to stop | configuration, connection definition, dummy password hash |
| Request (API) | one HTTP request, one worker thread | `TApiRequestContext` (owned by `TApiRequestMiddleware`): persistence context (one FireDAC connection), identity, policy, log sink; repositories and use cases (owned by the action, `try/finally`) |
| Session (desktop) | sign-in to sign-out | HTTP client, session info |
| Screen (desktop) | while the frame is shown | frame, controller, grid binder |

A request-scope object never escapes its request. A FireDAC connection never
crosses threads (`TRequestPersistence.CheckThread` enforces it).

Long-lived objects outlive their users. The desktop HTTP client must be freed
**after** the main form and its frames, not before them.

## Dext lifetimes (referência do blueprint; Dext suspenso, não se aplica)

Verified experimentally on Dext v1.0.1 by `tests/delphi/RhemAliceFood.Api.Lifecycle.Tests.pas`
(constructor/destructor counters, `build.ps1 -Target ApiTests -Run`):

- Scoped class and scoped interface services are released when their scope is
  released; one instance per scope.
- **Transient class instances are never freed by the container**: whoever
  resolves one owns it. Never register a class-typed service as Transient.
- Attribute controllers (`AddControllers`) are created per request and freed
  by Dext after the action; their scoped constructor dependencies die with the
  request. Keep controllers plain `TObject` descendants and never re-register
  them as Scoped/Singleton (the invoker would double free them).
- **A missing constructor dependency is not reported**: the activator falls
  back to the parameterless constructor and the field stays nil. Register use
  cases and controllers through explicit factories, and keep a test that
  resolves every registration.
- Interface results hold hidden temporaries until the routine ends
  (`Scope.ServiceProvider`): keep providers and scopes in explicit locals and
  release them explicitly when lifetime matters.
- A request's scope is released at the end of the request: never keep a scoped
  service in a singleton, and never resolve a scoped service from the root
  provider (it would live until shutdown).

## Leak detection

- Every DUnitX runner registers `RhemAliceFood.Tests.LeakMonitor` (per-test byte
  delta) and sets `ReportMemoryLeaksOnShutdown`; `build.ps1 -Run` fails on a
  per-test leak or on the shutdown report on stderr.
- Process-wide caches created on first use (RTL time zone, FireDAC driver
  manager, Dext activator plans, Rhema theme resources) are warmed up in
  `[SetupFixture]` so per-test deltas show only the test's own allocations.
- The desktop and API executables set `ReportMemoryLeaksOnShutdown` in DEBUG
  builds.

## Known debt (audit 2026-12, §1.3)

| Id | Defect | Status |
|---|---|---|
| O1 | eight desktop screen controllers created in `Bind`/`Create` are never freed (leak on every navigation) | **fixed** (phase 0): destructors free the controller, rebinding frees the previous one; `RhemAliceFood.Desktop.Ownership.Tests` (a mutation removing one free fails the test) |
| O2 | `RhemAliceFood.Desktop.dpr` frees the HTTP client before the main form and its frames | **fixed** (phase 0): the main form is freed before the client |
| O3 | no `ReportMemoryLeaksOnShutdown` in debug builds | **fixed** (phase 0): DEBUG in both executables, always in test runners, plus the per-test monitor |
| O4 | `TApiScope` mixes object and interface references and frees manually in order | **fixed** (phase 4): `TApiScope` removed. `TApiRequestContext` holds the persistence only as an interface; feature modules borrow the object (`RequestPersistenceOf`) for the duration of one factory call. Phase 5: repositories hold only `IDbSession` (`TSqlRepository`). |
| O5 | `ForceQueue` closure in `Main` captures the form | **fixed** (phase 0): a posted window message replaces the closure |
| O6 | API controller actions named `Create` hide the constructor | **fixed** (phase 0): actions are `List/Get/Post/Put/Delete` |
| O7 | lifetime of Dext-activated controllers not verified | **fixed** (phase 0): measured, see *Dext lifetimes* |
| O8 | four frame DFMs declared form-only properties (`ClientHeight`, `ClientWidth`, `TextHeight`): every one of those screens raised `EReadError` when opened | **fixed** (phase 0): found by the ownership tests; `check_dfm.py` now rejects them |
