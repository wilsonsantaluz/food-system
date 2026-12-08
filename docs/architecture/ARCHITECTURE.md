# Arquitetura

Anéis da Clean Architecture, organizados por feature dentro de cada anel, MVC no desktop.
Delphi 13 Florence, Win32. Monólito modular: um processo de API; clientes só falam HTTP.

| Pergunta | Documento |
| --- | --- |
| A unit A pode usar a B? | [DEPENDENCY-RULES](DEPENDENCY-RULES.md) |
| Onde vai um arquivo novo? | [FEATURE-STRUCTURE](FEATURE-STRUCTURE.md) |
| Contextos de negócio e serviços | [ADR-0028](../adr/0028-business-contexts.md) |
| Como nomear? | [NAMING-CONVENTIONS](NAMING-CONVENTIONS.md) |
| Quem libera o objeto? | [MEMORY-MANAGEMENT](MEMORY-MANAGEMENT.md) |
| É um erro conhecido? | [ANTI-PATTERNS](ANTI-PATTERNS.md) |
| Ordem e estado da migração | [refactoring-roadmap](refactoring-roadmap.md) |

Regras centrais: `Core` é genérico e não cita entidades; uma unit fora dos pontos de registro
referencia no máximo uma feature; agregados legados só diminuem e não servem de modelo.

A árvore está em migração. Código novo do servidor segue o
[ADR-0028](../adr/0028-business-contexts.md); [CONTINUATION](CONTINUATION.md) acompanha a migração.
O guia [module-development-guide](module-development-guide.md) descreve o legado.
