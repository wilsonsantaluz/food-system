# Tablet do salão: várias comandas por mesa e fluxo "tablet livre"

Documento de continuidade. Quem abrir uma sessão nova deve ler este arquivo antes de mexer em tablet,
comandas de salão, chamados de mesa ou no cardápio digital. Estado em 2026-12-09.

## 1. Origem e decisões do dono

Referência funcional: app Goomer (vídeos do cliente em `C:\Users\mslix\Downloads\genilson\`, APK
`C:\goomer-2.25.17.apk`, só para entender o fluxo; não copiamos código, imagens nem textos, nem
acessamos servidores deles). O que o sócio observou: numa mesa, três grupos fizeram três pedidos,
cada um com a sua comanda, e o tablet não ficou preso a uma comanda só.

Decisões do dono (valem até ele mudar):

1. **Comanda = pedido = tabela `orders`.** Não existe entidade separada.
2. **Várias comandas abertas por mesa.** O cliente cria e alterna entre elas no próprio tablet; cada
   uma tem carrinho, consumo, conta e pagamento próprios.
3. **O garçom abre a mesa com o PIN, uma vez**, e entrega o tablet pronto (como no vídeo). O cliente
   **não** escolhe a mesa sozinho (tentamos, foi recusado por risco). Se o garçom mudar o tablet de
   mesa, faz isso na tela: botão da comanda > "Garçom: trocar de mesa" (código da mesa + PIN).
4. **Dentro da mesa aberta, criar comanda não pede PIN** quando a opção `tablet_self_open` está
   ligada (padrão). Desligada, a nova comanda exige o PIN do garçom.
5. **Receber é só por TEF/smart POS.** Nada de Pix nem pagamento no tablet. O cliente pede a conta da
   sua comanda; o garçom leva a maquininha à mesa ou o cliente paga no caixa. Cada comanda é paga
   separadamente. A amarração do TEF com a comanda ainda não foi feita (ver pendências).
6. O tablet mostra só o nome ou número das comandas (sem valores de outras comandas).

### 1.1 Cartão-comanda (2026-12-09): supera as decisões 2, 3, 4 e 6

Regras completas em `business-rules.md`, seção "Cartao-comanda". Resumo: cartão físico com código
digitado (sem câmera/QR), cadastrado por estabelecimento; um código = no máximo uma comanda aberta,
liberado ao pagar/pendurar/cancelar; o tablet só conhece a mesa e **pergunta o código ao confirmar**
cada operação; a comanda acompanha o cartão e passa para a mesa atual; unir, mover itens e liberar
cartão exigem PIN, com motivo. Flexibilidade vence rigidez.

Continuam valendo: comanda = `orders`, várias por mesa, garçom abre a mesa com PIN, receber só por
TEF/smart POS, pagamento por comanda.

**Fatia 1 feita em 2026-12-09, compilada e testada** (build sem erros; DUnitX `TTabCardRuleTests` 8/8;
`test-tab-cards-api.py` 5/5; `test-orders-api.py` 5/5; `check_architecture.py` PASS; `tsc` e Vitest do admin
verdes; sem commit ainda):

- Migração `051_tab_cards`: tabela `tab_cards` (`code`, `code_key`, único por filial), coluna
  `orders.tab_card_id` e índice único `ux_orders_open_card` (um cartão por comanda aberta). Ninguém grava
  `tab_card_id` ainda. Reaproveita as permissões `floor.read/write`.
- Domínio (`Domain.Floor.Entities`): `TTabCard`, `TTabCardRules` (`Normalize`, `Key`, `Expand`, `Suggest`) e
  a porta `ITabCardLookup`. A chave ignora maiúsculas, separadores e zeros à esquerda do número final
  (`rest 001` = `REST-1`); `Suggest` aponta o código cadastrado a um engano de distância.
- `TTabCardService` (`Application.Floor.Services`): CRUD, `Generate` (faixa idempotente, até 500) e `Check`
  (`unknown`/`inactive`/`free`/`in_use`, com sugestões). Rotas no `Api.Floor.Controller`:
  `/v1/establishments/{e}/tab-cards[/{id}]`, `POST .../tab-card-batches`, `GET .../tab-card-check?code=`.
- Web admin: recurso `tab-cards` e item "Cartões de comanda" em Salão (CRUD simples). **Falta** o botão
  "Gerar faixa" (hoje só pela API) e a tela de salão/PDV mostrar o código.
- Testes: `TTabCardRuleTests` (em `RhemAliceFood.OrderTabs.Tests.pas`) e `scripts/test-tab-cards-api.py`. O
  estado `in_use` só pode ser coberto quando a comanda gravar o cartão. Não verificado: aparência da tela
  nova (o dono confere) e a suíte completa do DUnitX.

**Fatia 2 feita em 2026-12-09** (build sem erros; APIs `test-tablet-cards-api.py` 7/7 e as suítes vizinhas
do tablet verdes; `tsc` e Vitest 231/231). A comanda grava `tab_card_id` e o tablet pergunta o código:

- Quando a filial tem algum cartão ativo (`tab_code_required` em `GET /v1/tablet/attendance`), o envio de
  pedido e o pedido de conta exigem `tab_code`; o fluxo antigo (`attendance_id` da sessão) é recusado com
  `422 required_field:tab_code`. Sem cartões cadastrados, o fluxo antigo continua igual.
- Código livre abre a comanda (`tab_name` = código, canal salão); com comanda aberta acrescenta nela, em
  qualquer mesa, e a comanda **muda para a mesa do tablet** (auditoria `tablet.orders.move`); inexistente ou
  inativo → `422 tab_card_unknown`/`tab_card_inactive` com sugestões. A chave de idempotência fica presa ao
  código (`409 idempotency_key_reused` se mudar).
- `POST /v1/tablet/tab-cards/check` confere o código antes do envio e só devolve estado e sugestões (nada
  de outra comanda). `GET /v1/tablet/attendance?tab_code=` devolve a conta dessa comanda.
- Tablet web: o código é pedido na revisão do pedido (confere, sugere "Quis dizer ...?" e só então envia) e
  em "Minha conta" (digita o código, vê a conta e pede o fechamento). O botão de alternar comandas some
  quando não há comanda de sessão. O código não é preenchido de antemão.
- Não verificado: aparência no tablet (o dono confere), a suíte completa do DUnitX e o fluxo no navegador.
  "Meus pedidos" com cartões ainda não mostra o consumo por código.

**Fatia 3 feita em 2026-12-09, só no servidor** (migração `052_order_item_moves`; build sem erros; `test-order-merge-api.py` 5/5 e as suítes de pedidos e tablet verdes):

- `POST .../orders/{id}/merge` (If-Match = destino; `{source_order_id, source_version, reason}`): os itens da origem passam para a comanda `{id}` mantendo os ids (a cozinha, os adicionais e o histórico acompanham), a origem é encerrada como `cancelled` sem cobrança ("Unida à comanda N") e o código dela fica livre. Recusa: origem com pagamento (`order_has_payments`), com desconto (`order_has_discount`), comanda que não esteja aberta ou fora do salão (`order_not_open`), motivo ausente (`required_field:reason`), versão velha (412).
- `POST .../orders/{id}/move-items` (If-Match = origem; `{to_order_id, to_version, item_ids, reason}`): move só os itens principais escolhidos (com os adicionais). Recusa item cancelado (`item_cancelled`), já pago por item (`item_paid`) ou que não é da origem. Devolve `{source, target}`.
- Cada item movido grava uma linha em `order_item_moves` (origem, destino, motivo, autor, hora) e a auditoria `orders.merge`/`orders.move_items`. Permissão: `orders.write` (o login do garçom ou gerente no PDV já é a identificação; sem tela de PIN extra).
- Cozinha: a fila de produção acompanha o item movido (mesmo id de produção, agora na comanda nova), testado com mover e unir (`test-order-merge-api.py`, 7/7).
- **Processo de cozinha opcional por filial** (migração `053_kitchen_flow`, padrão ligado): `GET/PUT /v1/establishments/{e}/production/settings` `{kitchen_flow}` (ler: `production.read`; salvar: `production.configure`, com auditoria). Desligado, o envio não cria itens de produção (sem fila, KDS vazio, tablet sem acompanhamento de preparo, sem alerta de "sem produção" no mapa do salão); comanda, impressão, unir e mover seguem iguais. Vale para os próximos envios; o que já está na fila continua. Web: Configurações > Cozinha.
- PDV web: botão "Unir / mover itens" no painel da comanda do salão (permissão `orders.write`), com motivo obrigatório: "trazer outra comanda para esta" ou "mover itens desta".
- Não verificado: o rateio por item depois de mover, a aparência das telas novas (PDV e Configurações) e o Desktop (ainda sem unir/mover). Com a cozinha desligada, o menu do KDS continua visível (fica vazio).

**Fatia 4 feita em 2026-12-10** (DUnitX completo 192/192; `test-order-merge-api.py` 8/8; `tsc` e Vitest 234/234): o código da comanda (`tab_name`, que no cartão é o próprio código) aparece onde a comanda é identificada:
- Impressão: cupom de produção, conta e demais tickets ganham a linha `COMANDA REST-001` (só quando a comanda tem nome/código).
- Fila e KDS: o item de produção traz `tab_name` e o cartão do KDS mostra "· Comanda REST-001".
- Tablet: a confirmação do envio diz "comanda REST-001" em vez do número interno.
- O mapa do salão e os chamados já mostravam o nome da comanda. Não verificado: a aparência (KDS e tablet), o comprovante de pagamento no PDV e o Desktop.

**Fluxo antigo de comandas por sessão removido em 2026-12-10** (build sem erros, DUnitX 192/192, Vitest 228/228, suítes de sessão, atendimento, pedidos e cartões do tablet verdes):
- Servidor: saíram `GET/POST /v1/tablet/tabs`, `POST /v1/tablet/tabs/{id}/select`, `BindTab`, `SelectTableTab`, `OpenTableTab`, `ListTableTabs` e os tipos `TTableTab(s)`. A sessão do tablet passa a ser só mesa + garçom.
- Tablet web: o botão de comandas deu lugar a "Trocar mesa" (garçom com PIN e código da nova mesa), sempre visível. O cliente não escolhe nem abre comanda: ela é a do cartão informado ao enviar.
- Removido o teste `test-tablet-tabs-api.py`. **Mantidos de propósito:** `tablet_self_open` (abertura da mesa sem PIN na filial sem cartões), a sessão de atendimento na mesa e o fluxo por `attendance_id` para filiais sem cartões; comandas antigas por nome seguem até encerrar. O índice `ux_orders_open_tab` e os testes de persistência (`TableTabs.Tests`) continuam valendo.

**Pendente de implementação:**

- Histórico de mesas por onde a comanda passou (hoje só a auditoria registra a troca).
- "Meus pedidos" no tablet por código.
- Remover a dependência da sessão de atendimento por comanda: `BindTab`, `SelectTableTab`,
  `OpenTableTab`, `tablet_self_open` e o diálogo de alternar comandas (`TabsButton`). `tab_name`
  vira apelido opcional. Comandas antigas por nome seguem até encerrar, sem migração de dados.
- Unir comandas e mover itens (API, salão, PDV, Desktop); código no KDS, cozinha e comprovantes.
- Painel e mapa admin ainda assumem uma comanda por mesa.

## 2. Banco (migrações; as publicadas não se editam)

- **048 `048_table_tabs`**: `orders.tab_name VARCHAR(40)`; troca o índice `ux_orders_open_table` por
  `ux_orders_open_tab` (computado: `table_id|lower(tab_name)` só para `open`/`closing`). Resultado: uma
  comanda principal sem nome por mesa (clientes antigos continuam recebendo `table_occupied`) e as
  demais únicas por nome sem diferenciar caixa. `ux_service_requests_open` passa a incluir o
  `order_id` quando `kind='bill'`: um pedido de conta por comanda; `waiter`/`help` seguem um por mesa.
- **049 `049_tablet_free`**: `orders.opened_by` e `table_attendance_sessions.employee_id` aceitam NULL.
  Foi criada para o "tablet livre" sem garçom; esse caminho foi **descartado** (o início da mesa
  exige PIN), mas a migração ficou porque o banco local já a aplicou. Hoje nada grava NULL em produção.
  Os leitores já toleram NULL (`LEFT JOIN users`).

## 3. Servidor (Delphi)

- Domínio: `TOrderRules.ValidTabName`, `TabLimitReached`, constantes `MaxTabNameLength = 40` e
  `MaxTabsPerTable = 20` (`Domain.Orders.Rules.pas`).
- `Orders.Services.ApplyDetails` valida `tab_name` (só canal salão). `OpenTabletOrder`/
  `GetTabletAttendance` usam o `AttendanceId` do ator do tablet (`TTabletActor.AttendanceId`).
- `OrderRepository`: `CurrentTableOrder` prefere a comanda sem nome e depois a mais antiga; o mapa do
  salão traz `tab_count` e `table_pending_cents`; ao pagar/cancelar uma comanda de mesa, as sessões de
  tablet nela migram para outra comanda aberta da mesma mesa (senão terminam como antes).
- `SelfService.Services`: `ListTableTabs`, `SelectTableTab`, `OpenTableTab` (nome 1..40, máximo 20,
  PIN com limitação de tentativas quando `self_open` está desligado, `tab_name_taken` em duplicado),
  `BindTab` (encerra a sessão com `tab_switched` e abre outra na comanda escolhida). Chamados de mesa
  usam a comanda da sessão. O chamado carrega `tab_name`.
- **Cuidado aprendido:** não mover sessões dentro de `EndStaleSessions`; isso levava o tablet para a
  comanda do cliente seguinte. A migração de sessão acontece só no instante em que a comanda fecha
  (`TOrderRepository.Update`).
- Rotas (`Api.SelfService.Controller`): `GET /v1/tablet/tabs`, `POST /v1/tablet/tabs {name, pin?}`
  (201), `POST /v1/tablet/tabs/:order_id/select`. `POST /v1/tablet/session {pin, table_code}` continua
  exigindo o PIN (também é como o garçom troca de mesa).
  Ordens: `tab_name` em abrir/alterar detalhes e na resposta; mapa do salão com `tab_count`.

## 4. Web

- Tablet: `apps/tablet/TabsButton.tsx` (botão no topo + diálogo: alternar, nova comanda, PIN só se
  `self_open` desligado, "Garçom: trocar de mesa"); `features/cart/CartContext.tsx` mantém um carrinho
  por comanda (`switchTab`); `features/cart/api.ts` (`tabs`, `openTab`, `selectTab`, `tabLabel`);
  "Minha conta" explica que o pagamento é na maquininha e por comanda.
- Salão web: `SalonPage.tsx` mostra "N comandas" na mesa, chips para escolher a comanda e o nome da
  comanda nos chamados.

## 5. Testes (rodar tudo após mexer neste tema)

| Camada | Arquivo | Como rodar |
| --- | --- | --- |
| API real, banco temporário | `scripts/test-tablet-tabs-api.py` (3 casos: três grupos, PIN do garçom/troca de mesa, PIN com `self_open` desligado) | `python scripts/test-tablet-tabs-api.py` |
| Regressão de API vizinha | `test-tablet-session-api.py`, `test-tablet-attendance-api.py`, `test-tablet-orders-api.py`, `test-orders-api.py` | idem |
| DUnitX, regras | `tests/delphi/RhemAliceFood.OrderTabs.Tests.pas` | `scripts\test-delphi.cmd` |
| DUnitX, banco (índices 048/049) | `tests/delphi/RhemAliceFood.TableTabs.Tests.pas` | idem |
| Vitest | `features/cart/tabs.test.tsx`, `apps/tablet/TabsButton.test.tsx` | `npx vitest run` em `src/web` |

Estado: DUnitX 180/180 (núcleo) e 89/89 (desktop), Vitest verde, checagem de arquitetura verde.
Não há teste de clique no diálogo (o projeto não tem biblioteca de componente interativo; adicioná-la é
dependência nova e precisa de aprovação). O teste do desktop `ShellNavigatesAndCollapses` estava
defasado (esperava 10 cartões na Central de acesso; o código tem 7 por desenho) e foi corrigido.
Verificação visual nas telas: **feita pelo dono**, não por automação.

## 6. Pendências conhecidas

- Receber no TEF **por comanda**: a cobrança precisa nascer da comanda escolhida (id e nome) e a
  maquininha devolver o estado para a API. O botão de cobrar do salão ainda não mostra o nome da comanda.
- Painel do desktop (`Desktop.Reports.DashboardController`, mapa admin `FloorMapPage`) ainda considera
  uma comanda por mesa. Cozinha/KDS e comprovantes não mostram o nome da comanda.
- Nenhuma tela de salão/PDV/desktop abre uma segunda comanda (a API aceita `tab_name`).
- Desktop: a tela de produtos/preços ainda não edita tamanho nem composição (só a web).
- Estorno de cartão segue bloqueado enquanto houver comanda aberta na mesa (conservador).

## 7. Fatias 2-4: tamanhos, etapas no tablet e "Montar cardápio" (feitas)

**Banco** — `050 050_product_sizes`: `products.composition VARCHAR(500)`; tabela `product_sizes`
(`name`, `code`, `position`; índice único por produto ativo + `lower(name)`); `prices.size_id` (nulo =
preço do produto sem tamanho); trigger `prices_no_overlap` passa a olhar produto+tamanho+canal e a
exceção `price_size_mismatch` recusa tamanho de outro produto; `order_items.size_id`.

**Servidor**
- Catálogo: `TProductSize` + rota `/v1/companies/{c}/product-sizes`; `Composition` no produto; `SizeId`
  no preço; `ConflictRules` = `price_overlap`, `price_size_mismatch`.
- `menu-view` (funcionário, `Api.Catalog.Controller`) e `/v1/tablet/menu` devolvem `composition`,
  `has_sizes` e `sizes[{id,name,code,amount_cents}]` (só tamanhos com preço vigente). `amount_cents` do
  item = menor preço entre os tamanhos ("A partir de").
- Item do pedido: produto com tamanhos **exige** `size_id` (`size_required`); tamanho de outro produto
  dá `invalid_field:size_id`. A descrição vira "Produto - Tamanho" e o preço fica congelado no do tamanho.
  Vale para `POST .../orders/{id}/items` e para o envio do tablet (linha com `size_id`).

**Web**
- Tablet: `ProductDialog.tsx` é um assistente em etapas (tamanho primeiro, uma pergunta por etapa,
  contador "2 de 6", Voltar/Avançar/Pular, observação e quantidade por último; foto, composição, preço e
  total fixos). A lógica fica em `features/cart/steps.ts` (`buildSteps`, `stepCounter`, `canSkip`,
  `stepComplete`, `firstIncomplete`, `nextLabel`). `cart.ts` guarda `sizeId`/`sizeName` na linha e o preço
  do tamanho; `menu/api.ts` tem `hasSizes` e `priceCaption` ("A partir de" só com mais de um tamanho).
- PDV e salão web: `ProductOptionsDialog.tsx` pergunta o tamanho; `ProductGrid.tsx` mostra "A partir de".
- Admin: recurso `product-sizes` e campo `composition`; preços aceitam `size_id`.
  **Montar cardápio** (`/admin/catalogo/montar`, `MontarCardapioPage.tsx`): categorias à esquerda,
  cartões de produto (`ProductCard.tsx`) à direita; o editor abre com descrição/composição, tamanhos e
  preços por canal, perguntas e cardápios. Regras puras em `montarCardapio.ts`.
- Desktop VCL: o seletor "Lançar item" (`Desktop.Orders.ItemPickerForm`) lista **uma linha por tamanho**
  ("Pizza · Grande", preço do tamanho) via `ExpandMenuBySize` e envia `size_id`
  (`TItemPickerController.SelectProduct(produto, tamanho)`). Sem alteração de DFM.

**Testes novos**: `scripts/test-product-sizes-api.py` (inclui `menu-view`), DUnitX
`RhemAliceFood.ProductSizes.Tests.pas` (banco) e dois casos em `Desktop.Orders.Tests.pas`
(`PickerListsOneRowPerSize`, `PickerSendsTheChosenSize`), Vitest `features/cart/steps.test.tsx`,
`apps/admin/montarCardapio.test.ts`, `apps/admin/MontarCardapioPage.test.tsx` (renderiza o cartão).
Lição: `adminApi.ts` usa `window` na importação, então componentes testados em ambiente node não podem
importá-lo (por isso `ProductCard` ficou em arquivo próprio).

**Não verificado por automação**: aparência das telas novas (o dono confere), cliques nos diálogos
(sem biblioteca de componente interativo) e o seletor do desktop abrindo na janela real.

## 8. Como analisar um APK de concorrente (prompt para reaproveitar)

```
Quero usar o APK em <caminho> como REFERÊNCIA FUNCIONAL para modelar <funcionalidade>.
Análise estática apenas: não execute o app, não acesse servidores dele e não copie código, imagens,
textos ou identidade visual. Trabalhe numa pasta temporária.
Levante: (1) AndroidManifest e recursos; (2) strings dos .dex: rotas /v1/..., nomes de classes de
modelo, CREATE/ALTER TABLE, enums; (3) campos das classes de modelo; (4) fluxos (telas e rotas).
Entregue só sobre <funcionalidade>: tabela "o que o app faz" com a evidência (classe ou rota),
separando certeza de inferência; comparação com o nosso sistema (o que temos, falta, muda no modelo);
proposta em fatias pequenas e o que depende de decisão do negócio. Não implemente antes de aprovação.
```

Achados do APK usados aqui: rotas separadas de comanda (`/v1/order/tab/{id}` e `/close`) e de mesa
(`/v1/order/table/{id}` e `/close`); `TabOrTable` no pagamento; `/callwaiter`, `/closetab`;
registro do tablet por código da mesa; preços nomeados por item (tamanhos) e grupos de escolha com
obrigatório/quantidade.

**Comanda obrigatória + QR + impressão de série (2026-12-10)**
- Servidor: `GetTabletAttendance` devolve sempre `tab_code_required = true`; envio de pedido e pedido de conta sem
  `tab_code` dão `422 required_field:tab_code` mesmo em filial sem cartões (fluxo por `attendance_id`/`tablet_self_open`
  removido do serviço; `OpenTabletOrder` apagado). Filial sem cartões cadastrados: o código digitado volta
  `tab_card_unknown`; cadastrar a faixa resolve. A demonstração ganhou a migração 6 (`REST-001..020` em cada unidade).
- PDV: `POST .../orders` aceita `tab_code`: cartão livre abre comanda (nome = código, mesa opcional, balcão sem mesa); cartão
  aberto devolve a comanda e, com mesa, move para ela. Tela: `ComandaDialog` em "Nova venda" e no toque numa mesa livre;
  a lista mostra o código; mesa com várias comandas filtra a lista.
- Impressão: Salão > Cartões de comanda > "Imprimir série" (prefixo, dígitos, de/até até 500, 6/8/12/21 por folha A4, opção de
  cadastrar os códigos que faltam). QR = só o código. Prévia e impressão pelo navegador.
- Leitura: tablet com botão "Ler QR Code do cartão" quando o navegador tem BarcodeDetector e câmera (HTTPS); o PDV aceita leitor
  que digita no campo do código. Não verificado: câmera em tablet real.
- Pendente: Desktop (VCL) pedir o código; "Meus pedidos" por código; histórico de mesas.

