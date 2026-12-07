# ADR-0026: arquitetura por feature (padrão delphi-ai-blueprint)

Status: aceito (proprietário, 2026-12-07).

Adotar `src/delphi/<anel>/<Feature|Core>/RhemAliceFood.<Anel>.<Feature|Core>.<Papel>.pas`, um caso
de uso por unit, módulo por feature na API e frame + controller + gateway no desktop. Persistência
com SQL FireDAC parametrizado, Trysil só para a conexão (substitui o mapeamento do ADR-0014).
Regras verificadas por `scripts/check_architecture.py` com catraca sobre a dívida atual.
