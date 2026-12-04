# Cenários operacionais — execução da Fase H

Os cenários foram executados em 2026-12-04 com API real, banco descartável e React de produção.
Para evitar duplicação, cada passo é coberto pela suíte indicada; o conjunto foi executado no
gate da fase (suítes tablet, salão, PDV, KDS, painel, migração, contratos, Vitest e Playwright
30/30). Não há um teste monolítico único: a composição abaixo é o cenário integrado executado.

## Restaurante

| # | Passo | Cobertura executada |
| --- | --- | --- |
| 1 | Estabelecimento, ambientes e mesas | `test-web-e2e.py` (seed), `test-terminals-api.py` |
| 2 | Produtos, preços, imagens e complementos | seed E2E, `test-options-api.py`, `test-printing-desktop.py` |
| 3 | Setores de produção e categoria→setor | seed E2E, `test-production-api.py`, captura Desktop fase G |
| 4 | Usuários, perfis e permissões | `test-security-api.py`, `test-tablet-session-api.py`, seed E2E |
| 5 | Parear tablet | `tablet-real.spec.ts`, `tablet-session-real.spec.ts` |
| 6 | Abrir atendimento pelo garçom (PIN + mesa) | `test-tablet-session-api.py` (9/9), `tablet-session-real.spec.ts` |
| 7 | Pedido pelo tablet | `test-tablet-orders-api.py` (6/6), `tablet-order-real.spec.ts`, `phase-g.spec.ts` |
| 8 | Pedido adicional pelo garçom | `salon.spec.ts`, `test-orders-api.py` |
| 9 | Itens no KDS | `kds.spec.ts`, `test-production-api.py` |
| 10 | Iniciar preparação em setores distintos | `kds.spec.ts` e `test-production-api.py` |
| 11 | Concluir preparação | `kds.spec.ts`, `test-production-api.py` |
| 12 | Atualização no tablet | `test-tablet-attendance-api.py` (3/3), `phase-g.spec.ts` |
| 13 | Entrega parcial | `test-production-api.py`, `test-tablet-attendance-api.py`, `phase-g.spec.ts` |
| 14 | Entrega total | `test-production-api.py`, `phase-g.spec.ts` |
| 15 | Chamar garçom | `test-tablet-attendance-api.py`, `phase-g.spec.ts`, `tablet-order-real.spec.ts` |
| 16 | Assumir e concluir chamado | `test-tablet-attendance-api.py`, `salon.spec.ts` |
| 17 | Solicitar conta | `test-tablet-attendance-api.py`, `tablet-order-real.spec.ts`, `phase-g.spec.ts` |
| 18 | Consultar comanda no PDV | `pdv.spec.ts`, `test-orders-api.py` |
| 19 | Dividir a conta | `test-split-api.py`, `test-split-desktop.py` |
| 20 | Registrar recebimentos | `pdv.spec.ts`, `test-cash-api.py`, `test-orders-api.py` |
| 21 | Encerrar atendimento | `tablet-order-real.spec.ts` (pagamento e encerramento), `test-cash-api.py` |
| 22 | Limpeza do contexto do tablet | `tablet-order-real.spec.ts` volta à tela “Iniciar atendimento” sem conta/carrinho |
| 23 | Novo atendimento no mesmo terminal | `test-tablet-session-api.py` (encerra e reabre a mesma mesa) |

## Balcão e retirada

| # | Passo | Cobertura executada |
| --- | --- | --- |
| 1 | Abrir caixa | `pdv.spec.ts`, `test-cash-api.py` |
| 2 | Registrar venda | `pdv.spec.ts`, `test-orders-api.py` |
| 3 | Senha pública | `test-split-api.py` (`call_number`) e projeção do painel |
| 4 | Receber antecipadamente | `test-orders-api.py`, `pdv.spec.ts` |
| 5 | Enviar à produção | `pdv.spec.ts`, `test-production-api.py` |
| 6 | Visualizar no painel público | `panel.spec.ts`, `test-public-panel-api.py` |
| 7 | Comprovante não fiscal com QR | `test-public-panel-api.py` (kind `tracking`, QR, token cifrado, reimpressão) |
| 8 | Consultar rastreamento | `test-public-panel-api.py`, `panel.spec.ts` |
| 9 | Concluir preparação | `test-production-api.py`, `panel.spec.ts` |
| 10 | Destaque no painel | `panel.spec.ts` (pronto/light/dark) |
| 11 | Confirmar retirada | `test-production-api.py` |
| 12 | Estado entregue | `test-public-panel-api.py`, `panel.spec.ts` |
| 13 | Expiração do rastreamento | `test-public-panel-api.py` (timestamps controlados) |
| 14 | Fechar caixa | `test-cash-api.py` |

## Exceções

| Cenário | Cobertura executada |
| --- | --- |
| Cancelamento antes do envio | `test-orders-api.py` |
| Cancelamento durante preparação | `test-production-api.py` |
| Pendência comercial e bloqueio de fechamento | `salon.spec.ts`, `test-production-api.py` |
| Regularização autorizada | `salon.spec.ts`, `test-production-api.py` |
| Cancelar item entregue ou pago | `test-production-api.py` (bloqueios) |
| Falha de impressão e reimpressão | `test-printing-api.py`, `test-printing-desktop.py` |
| Duplo envio / idempotência | `test-tablet-orders-api.py`, `test-orders-api.py` |
| Concorrência entre operadores | `test-tablet-orders-api.py`, `test-tablet-session-api.py`, `test-cash-api.py` |
| Perda de conexão | `tablet.spec.ts`, `phase-g.spec.ts`, `panel.spec.ts` |
| Reinício do servidor | `test-public-panel-api.py` (painel aberto) e reinícios da suíte de migração |
| Revogação de terminal | `tablet-real.spec.ts`, `test-tablet-session-api.py`, `test-public-panel-api.py` |
| Isolamento entre estabelecimentos | `test-tablet-orders-api.py`, `test-public-panel-api.py`, `test-terminals-api.py` |

## Resultado

Todas as suítes acima passaram no gate da fase. As lacunas são físicas/externas e estão listadas
em [README.md](README.md).
