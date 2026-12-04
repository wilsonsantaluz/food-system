# ADR-0021: Salão Web, timeline e regularização comercial

- **Status:** aceito e implementado na Fase E (2026-12-04)
- **Relaciona-se:** ADR-0020, `operational-web-plan.md`

## Contexto

O KDS já separa produção de estado comercial. Isso deixa um caso que não pode ser ignorado: a
cozinha autoriza o cancelamento de produção, mas o item comercial continua `sent` e entraria
normalmente na conta. O salão também precisava de uma projeção de mesas sem carregar todas as
comandas no browser e de uma timeline que reunisse os marcos persistidos.

## Decisão

1. Criar `GET /v1/establishments/{e}/salon/board`, com uma linha por mesa ativa: ocupação, comanda,
   contagens independentes de produção (`waiting/preparing/ready`), chamados, pedido de conta e
   pendência comercial. A consulta é agregada no Firebird; o React apenas filtra por ambiente,
   ocupação e presença de pendências.
2. A produção cancelada não altera automaticamente o item comercial. A migração 025 adiciona
   `commercial_resolution` (`none/pending/cancelled/kept`) ao item de produção e marca como
   `pending` o que já estava cancelado com item comercial ativo. O fechamento da comanda é
   bloqueado com `commercial_pending`.
3. A regularização é explícita e autorizada (`orders.cancel_item`): cancelar o item comercial ou
   manter a cobrança com justificativa. A decisão, o usuário e o horário ficam no item de produção
   e geram evento imutável (`commercial_cancelled`/`commercial_kept`). A ação é auditada na comanda.
4. A timeline (`GET .../orders/{id}/timeline`) é somente leitura e deriva de dados já persistidos:
   abertura, itens, envios, eventos de produção, chamados, cancelamentos, fechamento/pagamento.
   Valores e pagamentos só aparecem com `include_financial=1`, que exige também `orders.close`.
   Nada é inventado para comandas anteriores ao histórico.
5. Ações Web registram no evento o identificador estável da **sessão** (`session:<hash>`), não IP
   nem um terminal físico presumido. O ator continua em `actor_id`. Quando um terminal pareado
   existir no fluxo, seu identificador próprio prevalece.
6. O salão reutiliza catálogo, complementos, quantidade transacional, envio e entrega parcial das
   fases anteriores. O polling é de 4 s, com React Query invalidando após mutações locais.
7. Chamados continuam sob `service_requests`, com trava e transições no servidor; a central apenas
   assume/conclui conforme as permissões existentes.

## Consequências

- O KDS continua sem poder financeiro/fiscal. A regularização comercial fica no salão/PDV.
- Comandas antigas sem projeção de produção permanecem comerciais e não são reenviadas à cozinha.
- A timeline não é Event Sourcing: é uma leitura consistente de marcos já gravados.
- Preparo parcial continua no backlog; apenas entrega parcial é suportada.
