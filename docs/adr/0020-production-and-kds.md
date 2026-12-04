# ADR-0020: Produção por item e KDS separados do estado comercial

- **Status:** aceito e implementado na Fase D (2026-12-04)
- **Relaciona-se:** [operational-web-plan.md](../architecture/operational-web-plan.md), ADR-0011
  (arquitetura híbrida), ADR-0015 (Horse/HTTP.sys)

## Contexto

O envio da comanda marcava o item comercial como `sent` e gerava a comanda de impressão, mas não
havia estado de preparo, estação, prontidão, entrega parcial ou histórico. O KDS precisa operar sem
alterar pagamento, fiscal ou o ciclo comercial existente.

## Decisão

1. Manter `order_items.status` (`pending|sent|cancelled`) como estado comercial. A produção usa
   `production_items`, com estados `waiting|preparing|ready|delivered|cancelled`, quantidade e
   quantidade entregue.
2. Criar `production_events` imutável para cada transição, na mesma transação do item, com ator,
   quantidade, estado anterior/novo, motivo, horário do servidor e setor. `seq` dá ordem
   determinística quando os horários coincidem.
3. No envio, criar os itens de produção na mesma transação da comanda e antes da impressão. A
   impressão continua sendo gerada, mas a produção não depende do resultado da impressora.
4. Resolver o setor pelo mapeamento categoria → setor existente e gravar um snapshot no item.
   `products.requires_preparation` distingue preparo obrigatório de entrega direta. Produto com
   preparo e sem setor fica em `sector_missing`, nunca é marcado pronto automaticamente.
5. Limites de atenção/crítico ficam em `production_sectors` e são copiados para a projeção do KDS;
   são parâmetros configuráveis, não regras fixas.
6. KDS é somente leitura financeira. Ações usam `production.read/start/complete/cancel.request/
   cancel.authorize/delivery.confirm` e `If-Match`/versão. A cozinha pode solicitar cancelamento;
   a autorização é separada. O evento de autorização registra desperdício potencial quando o item
   já estava em preparo ou pronto.
7. A fila é atualizada por polling de 4 s com snapshot ativo por filial/setor; não foram
   introduzidos SSE/WebSocket nem Event Sourcing. O modo visualização usa a mesma leitura e
   esconde as ações.

## Consequências

- Pagamento e fiscal continuam independentes; uma comanda paga mantém itens na produção até a
  entrega.
- O cancelamento autorizado nesta fase é de **produção**. O ajuste comercial/financeiro/fiscal
  continua nos fluxos existentes do PDV/Desktop; o item comercial não é apagado.
- Comandas enviadas antes da migração não recebem itens/histórico de produção inventados.
- O estado consolidado é derivado dos itens no KDS; não existe um estado de pedido que substitua o
  estado de cada item.
- A evolução incremental da fila (`updated_since`/cursor) fica para quando o volume medido exigir;
  o snapshot ativo atual atende à operação inicial.
