---
name: delphi-vcl-mvc
description: Build or change a VCL desktop screen in this blueprint with MVC — passive TFrame/TForm with DFM layout, dedicated controller, per-feature HTTP gateway, generic grid binder, screen registration and correct ownership. Use for any work on src/delphi/desktop .pas/.dfm files, grids, editors, navigation or the shell.
---

> RhemAlice-Food: o código fica em `src/delphi/`. Build: `scripts\build-delphi.cmd`; testes: `scripts\validate.py`; arquitetura: `python scripts/check_architecture.py`. Ignore comandos do blueprint que não existam aqui.

# VCL screens (MVC)

Read only what applies:
- roles and boundaries: `docs/architecture/FEATURE-STRUCTURE.md` (desktop rows);
- lifecycle: `docs/standards/desktop-crud-lifecycle.md`;
- visuals: `docs/standards/desktop-design-system.md`;
- ownership: `docs/architecture/MEMORY-MANAGEMENT.md`.

**Never launch the application, automate the GUI, move the mouse or capture
the screen.** Visual review belongs to the owner.

## Responsibilities

| Unit | Does | Never |
|---|---|---|
| `Desktop.<F>.Frame` (.pas/.dfm) | fixed layout in the DFM; render typed data; forward each event in one or two lines | HTTP, JSON, paging policy, business rules, `case` over screens |
| `Desktop.<F>.Controller` | browse/edit state, selection, paging policy (through `TListController<T>`), validation feedback, commands through the gateway | reference VCL controls, JSON or `THTTPClient` |
| `Desktop.<F>.Gateway` | `I<F>Gateway` + `THttp<F>Gateway` over `Desktop.Core.Http`; JSON ⇄ `T<Entity>Row` | hold UI state |
| `Desktop.<F>.Grid` | `T<Entity>GridMapper`: row → grid JSON, row key | know the grid control or other features |
| `Desktop.<F>.Module` | `T<F>Module.Register(ARegistry)` with id, title, icon, permission, frame class | create objects at unit initialization |
| `Desktop.Shell.Main` | host the current frame, menu from the screen registry | know a feature by name |

Controllers depend on the gateway **interface**, so they are unit-tested with a
fake gateway and without a window. Do not add an `I<F>View` interface unless the
controller has to call back into the view.

## DFM rules

- Fixed controls, layout, icons, captions and event bindings live in the DFM.
  Create controls at runtime only for data-driven content.
- Grid columns go in the DFM through `TRhemDataGrid.Header.Columns`
  (`TRhemGridColumn`). Confirm in the designer that `FieldName`, `Kind`,
  `Width` and `Sortable` stream before relying on it.
- Menu buttons carry the screen id in `HelpKeyword`; never identify a screen by
  `Tag`.
- No `TabOrder` on the root object; only properties published by the pinned
  Rhema VCL release or the VCL (`python scripts/check_dfm.py`).
- Customers is the reference screen `scripts/new_feature.py` copies; fix
  structural defects there first.
- Spacing is mandatory: follow *Spacing* in the design system (gaps, padding,
  no clipped cards, no `TPanel`) before reporting a screen as done.
- Rhema components and icons only; no `TActionList` business logic.

## Ownership checklist

- The frame frees its controller in `destructor Destroy; override;`, or the
  controller is a `TComponent` with the frame as Owner.
- `TGridBinder<T>` is created with the frame as Owner.
- The gateway is an interface (reference counted). The HTTP client and session
  belong to the composition root and outlive every frame.
- Queued anonymous methods (`TThread.ForceQueue`) must not outlive the form
  they capture.
- A debug run reports no leaks (`ReportMemoryLeaksOnShutdown`).

## Evidence

Compile the desktop after every `.pas`/`.dfm`/`.dproj` change:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/build.ps1 -Target Desktop -RhemaVclRoot <rhema>
python scripts/validate.py fast
```

Report that the designer and visual check are still pending for the owner.
Never claim "IDE-validated".
