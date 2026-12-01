# CLAUDE.md

As instruções permanentes do projeto estão em [AGENTS.md](AGENTS.md) e valem integralmente.
Pontos de entrada:

- Arquitetura: `docs/architecture.md`; progresso e próxima ação: `docs/architecture/progress.md`.
- **Retomada por fases (pedidos, caixa, fiscal): `docs/architecture/phase-handoff.md`** —
  uma sessão nova por fase.
- **PWA de autoatendimento por mesa (Fase 9): `docs/architecture/pwa-phase-handoff.md`.**
- Novo módulo: `docs/architecture/module-development-guide.md`.
- Stack: Delphi 13 Florence (Win32), Horse 3 + HTTP.sys (ADR-0015), Trysil + FireDAC,
  Firebird 5 Embedded (ADR-0016), React/TypeScript.
- Implantação, rede local e serviço do Windows: `docs/deployment.md`.
- Build isolado (app aberto): defina `RHEMALICE_FOOD_BUILD_DIR` antes de
  `scripts\build-delphi.cmd`; os testes Python usam a mesma variável.
- Nunca limpar ou recriar o banco de demonstração; testes usam diretórios temporários.
