# Continuação da refatoração por feature

Retrato em 2026-12-07. Histórico e decisões: [refactoring-roadmap.md](refactoring-roadmap.md)
(as seções de andamento prevalecem sobre o texto da proposta).

## Onde está

- Integrado em `main` em 2026-12-07. Os próximos lotes são feitos direto em `main`.
- Servidor sobre Horse. Dext suspenso (branch `spike/dext-transport`); não retomar.
- Desktop: view + controller + gateway em todas as telas.
- Servidor: `Customers` (fatia de referência) e o lote 5A (`Organization`, `Identity`, `Users`, `Roles`,
  `Audit`) no formato novo.
- Trysil fica (restrito à infraestrutura). CRUD genérico sai. Componentes `RhemAliceFood.UI.*` ficam.

## Próximos lotes (um por vez, com build, testes e commit)

| Lote | Features | O que desmontar |
| --- | --- | --- |
| 5B | Catalog, Floor | recursos genéricos `categories`, `units`, `products`, `product-availability`, `menus`, `menu-items`, `prices`, `tax-profiles`, `product-fiscal`, `option-groups`, `option-group-items`, `product-option-groups`, `rooms`, `tables`; imagens, cardápio e resumo em `Services.Records` |
| 5C | Stock, Production, Printing | `stock-*` (5), `suppliers`, `production-sectors`, `sector-categories`; `Services.Stock`, `Services.Production`, `Services.Printing` |
| 5D | Orders, Cash | `delivery-zones`, `payment-methods`; `Services.Orders`, `Services.Cash` |
| 5E | SelfService, PublicPanel, Reports | `Services.TableTerminals`, `Services.PublicPanel`, `Services.Reports` |
| 5F | Fiscal, Operations | `Services.FiscalDocuments`, `Services.FiscalSettings`; Backup, Deployment e Notifications sem infraestrutura no controller |

Depois: `Api.Common`, `Api.Middlewares` e `Api.Server` sem conhecer features; apagar
`Services.Records` e `TResourceCatalog`; gerador de feature; Fase 6.

## Receita (a partir de Customers)

1. Ler os testes de API da área e rodá-los antes (linha de base).
2. `Domain/<F>`: tipos, validação e porta do repositório.
3. `Application/<F>`: um caso de uso por unit; base comum para sessão, transação e autorização
   (`Customers.RegistryUseCase`); portas para o que for de outra feature.
4. `Infrastructure/<F>`: SQL parametrizado, sempre filtrando o escopo; sem commit.
5. `Api/<F>`: contracts, controller e module; registrar o controller no Bootstrap.
6. Registrar units no `.dpr` e `.dproj`; testes de caso de uso com fakes.
7. Remover o recurso de `TResourceCatalog` e o código morto do agregado.

Contrato HTTP não muda: mesmas rotas, campos, códigos de erro, `ETag`/`If-Match`, `Location`,
paginação, `?q=`, `?sort=` e filtros. O Desktop e a web dependem disso.

## Armadilhas

- `TRecordRepository.CheckReferences` resolve o alvo por `TResourceCatalog.ByRoute`. Tirar um
  recurso que outro recurso genérico referencia (ex.: `products`) quebra o dependente em execução:
  migrar os dependentes no mesmo lote ou dar ao motor a consulta do alvo.
- `scripts\build-delphi.cmd` atualiza a instalação local (para e reinicia o serviço). Para só
  compilar: `RHEMALICE_FOOD_NO_DEPLOY=1`.
- Vários arquivos têm BOM e CRLF; `build-delphi.cmd` não é UTF-8.

## Validar

```text
scripts\build-delphi.cmd
build\delphi\RhemAliceFood.Tests.exe -exit:Continue
build\delphi\RhemAliceFood.Desktop.TestRunner.exe -exit:Continue
python scripts\check_architecture.py
powershell -ExecutionPolicy Bypass -File scripts\check-dfm.ps1
python scripts\test-<area>-api.py
```

Referência: servidor 160/160; Desktop 84 passam e 1 falha antiga (`ShellNavigatesAndCollapses`).
Também falhavam antes da refatoração: `test-web-e2e.py` (16), `test-migration-upgrade.py`,
`test-sample-data.py` e `test_local_network_access`.

## Pendências do proprietário

- `check_architecture.py` acusa R3 111 contra baseline 104 desde o lote 5A (units novas que importam
  `Domain.Exceptions`/`Rules`/`ValueObjects`, contados como feature): aceitar com `--update-baseline` ou
  classificar esses segmentos como Core em `architecture_rules.py`.

- Aprovação visual das telas (espaçamento e cards).
- Substituir ou não o DPAPI.
- Artefatos versionados em `src/delphi/android/Android64/`.
