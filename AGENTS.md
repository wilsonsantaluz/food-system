# Development instructions

## Repository scope

- Preserve the modular boundaries: Domain, Application, Infrastructure, API,
  Desktop, web clients, and automated tests.
- Read `docs/requirements.md` and `docs/business-rules.md` before introducing
  application behavior. Distinguish approved requirements from hypotheses and
  open questions.
- Add an ADR under `docs/adr/` when changing a documented architectural
  decision.

## Delphi

- Target Embarcadero Delphi 13 Athens and keep Delphi code compatible with the
  compiler installed for the project.
- Keep VCL forms free of business rules and database access. Access persistence
  through application services and repository interfaces.
- Design every VCL form and screen in the Delphi designer (`.pas` + `.dfm`): one
  `TFrame` unit per screen, standard VCL controls only, layout via Align/Anchors,
  events wired in the `.dfm`. Do not build screen structure in code nor create
  custom-painted controls; the project must stay maintainable by beginner Delphi
  programmers (ADR-0007).
- Use FireDAC for persistence, parameterized SQL for queries, versioned SQLite
  migrations, and transaction-safe fixed-precision monetary values.
- Do not add a commercial dependency without approval.

## Web

- Use React and TypeScript for web clients. Client applications must use the
  application API and must never connect directly to SQLite.
- Preserve strict TypeScript checking and add or update Vitest tests for
  behavioral changes.

## General

- Keep changes focused, typed, and covered by the smallest relevant tests.
- Surface errors instead of silently ignoring them or substituting success
  responses.
- Never add credentials, local database files, generated build outputs, or
  customer data to version control.
- Run `npm test` and `npm run build` in `src/web`; run
  `scripts\test-delphi.cmd` for Delphi changes when Delphi is installed.

## Current implementation phase and UI conventions

- For phase 2, read `docs/phase-2-implementation.md` before changing persistence, HTTP adapters, desktop appearance, or web UI.
- Preserve the current Indy HTTP adapter; do not require Horse unless its installation, license, and decision have been validated.
- Implement themeable UI: central theme selection for VCL Styles (only installed styles), CSS design tokens with light/dark variants for React, and semantic component styling independent of business rules.
- Treat color tokens, UI mockups, and business modules in the phase-2 plan as provisional until validated; do not claim operational functionality from static demonstrations.

## Visual reference library
Before implementing or changing UI, consult `docs/ui-mockups/README.md`, `index.html`, the relevant HTML mock and `design-tokens.css`. Preserve existing VCL Styles and React architecture. Mockups are illustrative, not executable business requirements. Compare actual screenshots in both themes and document deviations; phase-3 implementation and security contracts take precedence.

## Delphi visual designer convention
Use paired `.pas` and text `.dfm` resources (`{$R *.dfm}`) for static VCL forms and frames, including login, setup, shell and CRUD screens. Keep controls, layout, anchors, alignment, tab order and event bindings editable in the IDE designer. Keep behavior in Pascal and business logic in application services. Dynamic controls are permitted for data-driven collections (tables, products, charts) with documented justification. Preserve ThemeManager and DPI support; avoid constructor-built static layouts. Consult `docs/ui-mockups/login.html` for login; no hardcoded credentials or simulated authentication in production. Validate opening forms in the IDE when possible and report limitations.
