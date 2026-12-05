# Estoque — checklist de implementação

Fonte de continuidade após compactação de contexto. Atualizar ao concluir cada conjunto
funcional. Nenhum item é marcado como concluído sem código, migração, endpoint, tela ou teste
realmente implementados. Especificação de referência: `docs/architecture/inventory-domain.md`.

## Decisões arquiteturais

- **Banco:** Firebird 5 Embedded (ADR-0016), não SQLite. O documento cita SQLite; os nomes
  lógicos foram adaptados às convenções reais (Trysil/FireDAC, migrações versionadas).
- **Precisão:** quantidades em inteiros escalados — `*_milli` = milésimos da unidade base
  (BIGINT). Custos em centavos por unidade base (BIGINT). Nenhum ponto flutuante em saldo,
  custo ou movimento. Arredondamento do custo médio documentado no serviço.
- **Escopo:** depósitos, políticas, conversões e fichas são por **filial** (estabelecimento),
  derivados da URL autenticada; nunca do corpo.
- **Saldo** é projeção do razão, mantida na mesma transação de cada movimento. O razão é
  imutável (trigger bloqueia UPDATE/DELETE).
- **Idempotência** por `idempotency_key` única por estabelecimento em movimentos e documentos.
- **Produtos existentes** permanecem `NONE`; nenhuma baixa retroativa.
- **VCL** preservado; nenhuma tela/forma/controlador removido.

## Matriz ST01–ST09

| ID | Entrega | Estado |
|---|---|---|
| ST01 | Políticas, depósitos, migração | concluído |
| ST02 | Razão, saldo, conversões e custo | concluído |
| ST03 | Entrada manual/XML | parcial — entrada manual concluída; importação de XML NF-e pendente |
| ST04 | Integração pedido/venda | pendente |
| ST05 | Perdas, inventário e estorno | parcial — estorno e perdas por saída concluídos; inventário pendente |
| ST06 | Transferências | concluído |
| ST07 | Fichas e produção | parcial — fichas e linhas como cadastro; explosão/produção pendentes |
| ST08 | React e permissões | pendente |
| ST09 | Indicadores e regressão | pendente |

## Evidências por entrega

### ST01 — Políticas, depósitos, migração

- Migração `030_stock` em `RhemAliceFood.Infrastructure.Migrations.Schema.pas`: tabelas
  `warehouses`, `stock_policies`, `stock_conversions`, `stock_balances`, `stock_movements`,
  `stock_receipts`, `stock_receipt_lines`, `stock_transfers`, `stock_transfer_lines`,
  `stock_recipes`, `stock_recipe_lines`; índices únicos por estabelecimento; trigger de
  imutabilidade do razão; permissões `stock.read/write/receive/adjust/transfer/cost/reverse/configure`.
- Cadastros declarativos em `RhemAliceFood.Domain.Rules.Resources.pas` (depósitos, políticas,
  conversões, fichas e linhas), com escopo de filial derivado da rota autenticada.

### ST02 — Razão, saldo, conversões e custo

- Serviço `RhemAliceFood.Application.Services.Stock.pas`: `ApplyMovement` atualiza o saldo como
  projeção do razão na mesma transação, com bloqueio (`WITH LOCK`) e controle de versão.
- Regras puras em `RhemAliceFood.Domain.Rules.Stock.pas` e testes DUnitX em
  `tests/delphi/RhemAliceFood.Stock.Tests.pas`: 10 caixas x 12 = 120 unidades, custo por unidade
  base arredondado ao centavo, total de linha, custo médio ponderado e saldo negativo.
  Execução: 6 testes, 6 aprovados.
- Aritmética inteira (milésimos/centavos); nenhum `Double`/`Currency` no saldo ou custo.

### ST03 — Entrada manual (parcial)

- `POST /v1/establishments/{e}/stock/receipts` com `idempotency_key`, cabeçalho e até 200 linhas;
  validação completa antes de gravar; `stock_receipts.total_cents` calculado no serviço.
- Falta: importação de XML NF-e e conferência com o documento fiscal.

### ST05 — Estorno e perdas (parcial)

- `POST .../stock/movements/{id}/reverse`: movimento compensatório rastreável, bloqueio de
  estorno de estorno e de estorno duplicado.
- Saídas manuais (`POST .../stock/issues`) atendem perdas com motivo obrigatório.
- Falta: inventário/contagem com ajuste reconciliado.

### ST06 — Transferências

- `POST .../stock/transfers`: valida depósitos de origem/destino distintos e existentes, aplica
  saída na origem e entrada no destino na mesma transação, preservando o custo de origem;
  idempotente por `idempotency_key`.

### ST07 — Fichas (parcial)

- Tabelas `stock_recipes`/`stock_recipe_lines` e cadastros declarativos prontos.
- Falta: explosão de ficha, detecção de ciclo, produção em lote e baixa dos componentes.
