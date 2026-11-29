# ADR-0010: renomeação do produto para RhemAlice-Food

- **Status:** aceito
- **Data:** 2026-11-29
- **Origem:** pedido categórico do cliente, transmitido pelo responsável.

## Decisão

| Uso | Antes | Depois |
|---|---|---|
| Nome visível (telas, documentação, web) | Food System | RhemAlice-Food |
| Units, programas e executáveis Delphi (identificador sem hífen) | `FoodSystem.*` | `RhemAliceFood.*` |
| Variáveis de ambiente | `FOOD_SYSTEM_*` | `RHEMALICE_FOOD_*` |
| Pasta de dados | `%LOCALAPPDATA%\FoodSystem` | `%LOCALAPPDATA%\RhemAliceFood` |
| Banco SQLite | `food-system.sqlite3` | `rhemalice-food.sqlite3` |
| Pacote web / chave de tema no navegador | `@food-system/web`, `food-system.theme` | `@rhemalice-food/web`, `rhemalice-food.theme` |
| Porta padrão da API | 8080 | 8090 (8080 ocupada pelo sistema nesta máquina) |

O SQL das migrações não contém o nome do produto: checksums inalterados, bancos
existentes continuam válidos. O vetor de teste Argon2id mantém o texto original,
pois o hash foi calculado com ele.

## Consequências

Não há leitura automática dos nomes antigos: instalações existentes precisam copiar
`%LOCALAPPDATA%\FoodSystem\food-system.sqlite3` (e `images\`, se houver) para o novo
local e renomear as variáveis de ambiente. A pasta do repositório (`C:\Work\Genilson\FoodSystem`)
pode ser renomeada à parte; nenhum script depende dela.
