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
| ST03 | Entrada manual/XML | concluído |
| ST04 | Integração pedido/venda | concluído |
| ST05 | Perdas, inventário e estorno | concluído |
| ST06 | Transferências | concluído |
| ST07 | Fichas e produção | concluído |
| ST08 | React e permissões | concluído — saldos, movimentações, entradas, perdas, transferências, inventários, produção, visão geral e cadastros no console |
| ST09 | Indicadores e regressão | concluído |

## Evidências por entrega

### ST01 — Políticas, depósitos, migração

- Migração `030_stock` em `RhemAliceFood.Infrastructure.Migrations.Schema.pas`: tabelas
  `stock_warehouses`, `stock_policies`, `stock_conversions`, `stock_balances`, `stock_movements`,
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

### ST03 — Entrada manual e XML NF-e

- `POST /v1/establishments/{e}/stock/receipts` com `idempotency_key`, cabeçalho e até 200 linhas;
  validação completa antes de gravar; `stock_receipts.total_cents` calculado no serviço.
- `POST /v1/establishments/{e}/stock/receipts/nfe` (permissão `stock.receive`, 201), corpo
  `{ warehouse_id, idempotency_key, xml }`: extrai fornecedor, número e chave de acesso (44
  dígitos), itens (`cProd`, `cEAN`, `uCom`, `qCom`, `vUnCom`) e grava pelo **mesmo** caminho da
  conferência manual (`ReceiveWithin`), sem segundo caminho de baixa/entrada.
- Parser `RhemAliceFood.Domain.Rules.Nfe.pas`: leitura por nome local (tolera namespace e
  `nfeProc`), rejeita `DOCTYPE`/`ENTITY` e XML malformado, converte quantidade para milésimos e
  custo para centavos com aritmética inteira (`ScaleDecimal`, arredondamento meio para cima).
- Produto é resolvido por `products.code` (`cProd`); como o cadastro não possui coluna de código
  de barras, `cEAN` é usado apenas como alternativa ao mesmo `code`. Unidade `uCom` é resolvida
  por `units.code`; se ausente, usa a unidade padrão do produto.
- Duplicidade: a chave de acesso é gravada em `stock_receipts.nfe_key` (índice único
  `ux_stock_receipts_nfe`) e uma reimportação retorna `duplicate_nfe_key` (409). Repetir a mesma
  `idempotency_key` devolve o mesmo recebimento, sem novo movimento. XML inválido/seguro retorna
  `invalid_field:xml`; produto desconhecido, `invalid_field:product_code`.
- Repositório `RhemAliceFood.Infrastructure.Repositories.Stock.pas` ganhou
  `ResolveProductByCode`, `ResolveUnitByCode` e `ReceiptIdByNfeKey`, e `InsertReceipt`/`LoadReceipt`
  passaram a persistir/retornar `nfe_key`.
- Testes DUnitX em `tests/delphi/RhemAliceFood.StockNfe.Tests.pas` (registrados em
  `RhemAliceFood.Tests.dpr`): leitura do fixture, conversão milésimos/centavos, XML malformado,
  XML com entidade externa, produto desconhecido, repetição idempotente e chave NF-e duplicada.

### ST04 — Integração pedido/venda

- `TOrderService.Pay` chama `ConsumeStock` na transição para pago (`BalanceCents <= 0`), antes de
  `Finish` (que faz o commit), portanto a baixa e o pagamento estão na **mesma transação**: falha
  na baixa desfaz o pagamento e vice-versa.
- `IOrderStockConsumer` (em `Services.Stock.pas`) é injetado em `TOrderService` pelo bootstrap com
  a **mesma** `IUnitOfWork`/conexão; `TStockService` interno não reautentica — o contexto já veio
  autorizado pela comanda.
- Modos por produto: `NONE`/sem política não movimenta (padrão dos produtos existentes, sem baixa
  retroativa); `DIRECT` debita o próprio produto; `BATCH` debita o acabado (o lote precisa existir
  e a falta de saldo controla o bloqueio); `RECIPE` explode a ficha e debita os insumos folha.
- Quantidade convertida da unidade comercial do item para milésimos da unidade base via conversão
  cadastrada (`OrderLineBaseMilli`, aritmética inteira).
- Idempotência: chave determinística `sale-<SHA-256(comanda|item|insumo)>` no razão e checagem
  prévia (`MovementIdByKey`); reenvio do pagamento não baixa duas vezes.
- Só itens principais (`kind = product`, sem `parent_item_id`, não cancelados) baixam estoque.
- Cancelamento financeiro posterior **não** devolve o produto: devolução exige comando explícito
  de estoque, conforme o invariante do domínio.

### ST05 — Estorno, perdas e inventário

- `POST .../stock/movements/{id}/reverse`: movimento compensatório rastreável, bloqueio de
  estorno de estorno e de estorno duplicado.
- Saídas manuais (`POST .../stock/issues`) atendem perdas com motivo obrigatório.
- Inventário: `POST .../stock/counts` (permissão `stock.adjust`, `idempotency_key`) confere cada
  produto contra o saldo bloqueado e gera, por diferença, um movimento `count_adjust` rastreável
  (`origin_type = count`, `origin_id` = documento, `origin_line_id` = produto); contagem igual ao
  saldo não movimenta; contagem negativa é recusada (`invalid_quantity`).
- Documento e linhas (`stock_counts`/`stock_count_lines`, migração 031) gravados na mesma
  transação dos ajustes; `GET .../stock/counts?limit=` lista as contagens confirmadas.
- Teste de regra `CountDifferenceMilli` (sobra, falta e igualdade) em
  `tests/delphi/RhemAliceFood.StockInventory.Tests.pas`.

### ST06 — Transferências

- `POST .../stock/transfers`: valida depósitos de origem/destino distintos e existentes, aplica
  saída na origem e entrada no destino na mesma transação, preservando o custo de origem;
  idempotente por `idempotency_key`.

### ST07 — Fichas e produção

- Tabelas `stock_recipes`/`stock_recipe_lines` e cadastros declarativos prontos.
- Explosão pura em `TStockRules.ExplodeRecipe`: escala por rendimento, agrega folhas iguais,
  permite diamante e trata produto sem ficha como folha; ciclo no caminho corrente falha com
  `recipe_cycle` (convertido a `EDomainValidation`).
- `GET .../stock/recipes/{recipe_id}/explosion?quantity_milli=` (permissão `stock.read`) devolve os
  insumos folha; sem quantidade, usa um rendimento da ficha.
- `POST .../stock/production` (permissão `stock.write`, `idempotency_key`): explode a ficha **antes
  de qualquer escrita**, baixa cada insumo (`production_out`) e dá entrada do acabado
  (`production_in`) com custo médio dos insumos rateado pela quantidade produzida — tudo em
  milésimos de centavo/centavos inteiros (`ProductionTotalCostCents`/`ProductionUnitCostCents`,
  arredondamento meio para cima) e na mesma transação.
- Documento e linhas (`stock_productions`/`stock_production_lines`, migração 031) referenciam os
  movimentos de saída de cada insumo; repetir a `idempotency_key` devolve a produção existente
  sem novo movimento.
- 7 testes DUnitX em `tests/delphi/RhemAliceFood.StockInventory.Tests.pas`: escala por rendimento,
  diamante/folha, ciclo, custo total/unitário e validações. Execução do servidor: 149/149.

### ST08 — React e permissões

- Menu Estoque no console: Saldos, Movimentações (somente leitura), Entradas (conferência
  manual), Perdas e ajustes, Transferências, além dos cadastros declarativos de Depósitos,
  Políticas, Conversões, Fichas técnicas e Insumos da ficha.
- Comandos usam `idempotency_key` gerada no cliente, invalidam saldos/movimentações após a
  gravação e exibem o erro do servidor; custos só aparecem com `stock.read` no contexto.
- Importação NF-e na tela Entradas (`StockReceiptsPage`): botão “Importar NF-e” sob
  `stock.receive`, modal com depósito + arquivo XML (limite de 20 MB, leitura local), grava por
  `POST .../stock/receipts/nfe` com `idempotency_key` gerada no cliente, exibe nota e número de
  itens e invalida saldos/movimentações. Erros do servidor (`duplicate_nfe_key`, XML inválido,
  produto desconhecido) aparecem no próprio modal.
- Console administrativo passou a cobrir Empresas, Filiais, Grupos, Usuários (senha, PIN,
  vínculos) e Perfis/permissões, reaproveitando o mesmo cliente e padrão de grid + modal.
  Salão ganhou mapa de mesas (SalonBoard com valor em aberto quando há `orders.read`) e lista
  somente leitura de atendimentos abertos.
- Inventários (`StockCountsPage`): grid das contagens com resumo de divergências, detalhe por
  produto (saldo/contado/diferença/ajuste) e “Nova contagem” sob `stock.adjust` com depósito,
  linhas produto + quantidade, bloqueio de produto duplicado e `idempotency_key` do cliente.
- Produção (`StockProductionPage`): grid do histórico com custo unitário, “Produzir” sob
  `stock.write` e prévia da explosão da ficha (`GET .../recipes/:id/explosion`) antes de
  confirmar. Ambas invalidam saldos, movimentações e a própria listagem após a gravação.
- Visão geral (`StockOverviewPage`): cartões de produtos controlados, abaixo do mínimo, ruptura,
  valor em estoque e reconciliação, com filtro opcional por depósito e lista dos produtos abaixo
  do mínimo levando a Saldos com o depósito já filtrado (`?warehouse_id=`).

### ST09 — Indicadores e reconciliação

- `GET .../stock/indicators?warehouse_id=` (permissão `stock.read`) devolve objeto plano:
  `products_tracked`, `below_minimum`, `out_of_stock`, `total_value_cents`,
  `reconciliation_mismatches`. Sem `warehouse_id`, agrega todos os depósitos ativos da filial.
- Semântica verificada no SQL (`TStockRepository.Indicators`): controlados = políticas ativas por
  estabelecimento; abaixo do mínimo/ruptura = políticas com mínimo > 0 e saldo abaixo dele (ou
  `<= 0`) nos depósitos ativos; valor = custo médio × saldo positivo (divisão inteira por 1000);
  reconciliação = saldos cuja `quantity_milli` diverge da soma dos movimentos do mesmo
  estabelecimento/depósito/produto.
- Consistência sob concorrência: a contagem de inventário lê o saldo já com `WITH LOCK`
  (`LockBalance`) antes de calcular a diferença, portanto um movimento concorrente bloqueia e é
  lido na sequência; não há janela em que o ajuste seja calculado sobre saldo obsoleto.
- Testes: `adminApi.test.ts` cobre URL, query opcional e validação de ids. Validação executada:
  servidor DUnitX 149/149, `tsc -b` limpo, Vitest admin 81/81.
