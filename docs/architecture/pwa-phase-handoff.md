# Retomada por fases: PWA de autoatendimento por mesa (Fase 9)

Documento de passagem entre sessões da Fase 9. Uma sessão nova por subfase. Ao terminar,
atualize "Estado", "Testes executados" e "Próxima ação" e faça commit.

**Prompt curto de retomada:**

> Leia `docs/architecture/pwa-phase-handoff.md` e execute a **Fase 9.N** inteira (migração,
> API, Desktop, React, testes, documentação, commit). Não refaça o estudo inicial.

Restrições permanentes (resumo do pedido do responsável, 2026-12-01): tablet Android da filial
com atendimento temporário por mesa, sem login do consumidor; só o servidor acessa o banco; sem backend Node/BFF; regras só no
Delphi (serviços existentes); dinheiro em centavos; migrações novas, nunca editar publicadas;
sem fila offline de pedidos; Service Worker só com estáticos; NFC-e, TEF e Pix reais fora do
escopo; o tablet não dá desconto, não cancela, não recebe e não fecha comanda.

## Estado

| Fase | Situação | Commit |
|---|---|---|
| 9.0 Reconciliação (matriz abaixo) | feito | "PWA Fase 9.0/9.1" |
| 9.1 Arquitetura React e PWA | feito | "PWA Fase 9.0/9.1" |
| 9.2 Cadastro, pareamento e autenticação dos terminais | feito (migração 018) | "PWA Fase 9.2" |
| 9.3 Cardápio digital real | feito (sem migração) | "PWA Fase 9.3" |
| 9.4 Carrinho e envio de pedidos | feito (migração 019) | "PWA Fase 9.4" |
| 9.5 Consumo, conta e solicitações de atendimento | feito (migração 020) | "PWA Fase 9.5" |
| 9.6 Implantação, HTTPS e rede | feito (sem migração) | "PWA Fase 9.6" |
| 9.7 Abertura do atendimento pelo garçom e mesa informada no tablet | feito (migração 022) — validação e commit pendentes | |

## 9.0 — Matriz de reconciliação (2026-12-01, HEAD `3ddb4ac`, árvore limpa)

Legenda: **impl.** = código no repositório; **auto** = suíte automatizada existente (não
reexecutada nesta sessão, salvo indicação); **manual** = validado pelo responsável;
**homol.** = homologado com serviço externo real.

| Funcionalidade | Estado | Backend | Interface | Automatizado | Manual | Pendência efetiva | Próxima ação |
|---|---|---|---|---|---|---|---|
| Organização, empresas, filiais | impl. | `organization` (Organization) | Desktop Organização | test-organization-api | sim | — | — |
| Usuários, perfis, sessões | impl. | sessions, roles, RBAC | Desktop Login/Usuários; web login | test-security-api | não informado | — | — |
| Catálogo, imagens, preços, cardápios | impl. | catalog, `menu-view` | Desktop Catálogo/Cardápios; web consulta | test-catalog-api | sim (produtos) | — | reutilizar na 9.3 |
| Ambientes e mesas | impl. | `rooms`, `tables` (declarativos) | Desktop Salão (Floor); web consulta | fixtures de test-orders-api | sim | ocupação no mapa | terminais na 9.2 |
| Pedidos e comandas (salão/balcão) | impl. (mig. 008) | Orders | Desktop Pedidos (abas) | test-orders-api | sim | — | fachada do tablet na 9.4 |
| Caixa | impl. (mig. 009) | `cash-sessions` | Desktop Caixa | test-cash-api | sim | CX-05 adiado | — |
| Formas de pagamento | impl. (mig. 010) | `payment-methods` | Desktop cadastro | test-cash/orders-api | sim | — | — |
| Recebimentos e fiado | impl. (mig. 011) | `Pay`, `receipts` | Desktop Receber/seletor de cliente | test-orders/customers-api | sim | sem estorno de pagamento | — |
| Clientes, endereços, conta-corrente | impl. (mig. 011) | `customers`, `customer-addresses`, `customer_ledger`, `customers.read/write` | **só** seletor de fiado e busca no Novo pedido; **sem tela de cadastro/consulta** | test-customers-api | conferência pendente | tela VCL de clientes | sessão pontual (fora da Fase 9) |
| Delivery e retirada | impl. (mig. 012) | delivery-zones, etapas | Desktop Pedidos | test-delivery-api | não informado | — | — |
| Complementos e perguntas | impl. (mig. 013) | `order-options/{product}` | Desktop Complementos/Personalizar | test-options-api/desktop | não informado | — | reutilizar na 9.4 |
| Impressão por setor | impl. (mig. 014/015) | print_jobs | Desktop Impressão | test-printing-api/desktop | não informado | — | pedidos do tablet entram no mesmo `Send` |
| Rachar conta e senha | impl. (mig. 016) | `split`, `payment_items` | Desktop Pedidos | test-split-api/desktop | não informado | — | — |
| NFC-e (Fase 8) | impl. (mig. 017, commit `196abb4`) | FiscalDocuments, provider ACBr r49437 + Simulated | Desktop aba Fiscal, DANFE Fortes | test-fiscal-api, test-nfce-api/desktop | não | **homologação SEFAZ** (certificado A1, CSC, credenciais) | standby; não emitir com dados fictícios |
| TEF, cartões, Pix | não impl. | — | — | — | — | plano abaixo | fase futura |
| Web administrativo (consulta) | impl. | mesmos endpoints | `/admin` (login, cardápio, mesas) | Vitest + Playwright (E2E com API semeada) | não informado | — | preservado na 9.1 |
| PWA do tablet | 9.1–9.7 feitas; homologação pendente | terminais e pareamento (mig. 018); cardápio `/v1/tablet/menu`; envio `/v1/tablet/orders/submissions` (mig. 019); consumo, conta e chamados (mig. 020); HTTPS nativo, `web` automático e diagnóstico `/deployment` (9.6); sessão de mesa iniciada pelo garçom com PIN e código da mesa (mig. 022, 9.7) | `/tablet/*` (`pair`, `start`, `menu`, `cart`, `orders`, `bill`); Desktop Salão › Terminais (+ Rede e tablets), Mesas (código) e Usuários (PIN) | DUnitX, test-terminals-api, test-tablet-orders-api, test-tablet-attendance-api, test-tablet-session-api, test-https, test-server-infra, Vitest, Playwright (inclusive API real) | não | tablet Android real; homologação no restaurante; 022 no banco real | validar a 9.7 e homologar |

Banco real: migrações até a **020** aplicadas em 2026-12-01 (019 e 020 nesta data, build oficial refeito em
`build\delphi` sem apps abertos e servidor iniciado com `--background`; `schema_migrations` = 20 conferido;
antes: até a 018 (build oficial refeito com os apps fechados,
servidor iniciado uma vez; `schema_migrations` e permissões `terminals.*` conferidos numa cópia).

## Decisões técnicas

- **9.1** React Router 7 (`createBrowserRouter`), apps carregados sob demanda: `/admin/*`
  (cliente web existente, CSS próprio, sem MUI) e `/tablet/*` (MUI 7 + TanStack Query 5).
  `/` redireciona para `/admin` preservando `#laboratorio`.
- **9.1** Tokens em `shared/theme/tokens.ts` (fonte única); `apps/admin/styles.css` replica as
  cores como variáveis e `tokens.test.ts` falha se divergirem. Sem fontes externas (rede pode
  estar sem internet). Tema claro/escuro: preferência no `localStorage`, senão o do sistema.
- **9.1** PWA com `vite-plugin-pwa` (generateSW), `registerType: "prompt"`, sem
  `skipWaiting`/`clientsClaim`; registro só no app do tablet. Precache só de JS/CSS/HTML/ícones;
  `runtimeCaching: []`; `/v1` e `/health` fora do fallback de navegação. Atualização: aplicada
  sozinha, sem o consumidor (revisado na 9.2, `features/pwa/updatePolicy.ts`): tablet não pareado →
  imediatamente; pareado → só sem atividade marcada (`useActivity`: pareamento; a 9.4 marca carrinho
  com itens e envio, a 9.5 o atendimento) e com a tela sem toque há 2 min. Não há aviso ao
  consumidor. Verificação de versão nova a cada 30 min.
- **9.1** Manifesto: `id`/`start_url`/`scope` `/tablet`, standalone, landscape, ícones 192/512 e
  maskable 512 (fonte `public/icons/icon.svg`, PNG por `node scripts/generate-pwa-icons.mjs`).
- **9.1** Servidor: `StaticFiles` envia `.webmanifest` como `application/manifest+json` e `.json`
  como `application/json` (a tabela MIME do Horse não conhece o primeiro e troca o segundo pelo
  formato do FireDAC). `sw.js` sai com `no-cache` (regra existente para arquivos fora de `assets/`).
- **Hospedagem e HTTPS (decisão do responsável, 2026-12-01,
  [ADR-0018](../adr/0018-self-hosted-web-and-native-https.md)):** o `RhemAliceFood.Server.exe` serve
  API, React administrativo, PWA e futuras telas de garçom e cozinha na mesma origem, pelo
  `StaticFiles` existente; Node/Vite só em desenvolvimento e build; HTTPS nativo do HTTP.sys (sem
  Caddy/IIS/nginx obrigatórios). Requisitos da 9.6 abaixo.

## 9.2 — como ficou

- **Migração 018** `018_table_terminals`: `table_terminals` (empresa, filial, mesa, nome, ativo,
  `last_seen_at`, versão; índice único "um ativo por mesa" e nome único por filial),
  `table_terminal_credentials` (SHA-256 do segredo, `revoked_at/by/reason`, uma válida por
  terminal), `table_terminal_pairing_codes` (SHA-256 do código, `expires_at`, `consumed_at`,
  `cancelled_at`, `created_by`); permissões `terminals.read`/`terminals.write` (escopo filial).
- **Três identidades separadas:** funcionário (Bearer, administra), terminal (cookie HttpOnly
  `rf_terminal`, segredo de 32 bytes da libsodium; no banco só o hash; conferido no banco a cada
  requisição, então revogar/inativar terminal, mesa, ambiente, filial ou empresa vale já na próxima
  requisição, sem depender do polling) e atendimento (comanda da mesa, 9.4/9.5).
- **Código:** 8 caracteres sem ambíguos (`ABCD-EFGH`), 10 min, uso único, consumido com a linha
  travada (`WITH LOCK`); gerar outro cancela o anterior; a credencial atual vale até o novo código
  ser usado (reparear) e o pareamento revoga a anterior. Falhas contam por IP em `login_attempts`
  (chave `tablet.pair`): 10 em 15 min bloqueiam o IP por 15 min (429 + `Retry-After`).
  Auditoria `tablet.pair` (success/denied/limited, sem usuário) e `terminals.*` (com usuário).
- **Rotas:** `GET/POST /v1/establishments/{e}/table-terminals`, `GET/PUT .../{id}` (If-Match;
  trocar mesa ou inativar revoga a credencial), `POST .../{id}/pairing-code`, `POST .../{id}/revoke`;
  `POST /v1/tablet/pairing {code}` (201 + Set-Cookie), `GET /v1/tablet/terminal` (renova o cookie,
  `last_seen_at` no máximo por minuto), `GET /v1/tablet/logo`. OpenAPI atualizado.
- **Cookie:** `Path=/v1/tablet; Max-Age=400 dias; HttpOnly; SameSite=Strict`, `Secure` quando a
  requisição chega por HTTPS. 401 `invalid_terminal` apaga o cookie.
- **CSRF e origem:** escrita do tablet exige `X-RhemAlice-Terminal: 1`; `Sec-Fetch-Site`
  cross-site/same-site é recusado; `Origin` estranho já era recusado e, em `/v1/tablet/`, nem as
  `AllowedOrigins` valem (`cross_origin_not_allowed`). A API não envia
  `Access-Control-Allow-Credentials`: nenhum outro site usa o cookie.
- **Transporte:** HTTP aceito só do loopback (proxy do Vite, navegador no servidor); na rede,
  HTTPS (por ora, proxy confiável com `X-Forwarded-Proto`; nativo na 9.6) ou `TabletAllowHttp=true`
  explícito (`RHEMALICE_FOOD_TABLET_ALLOW_HTTP`), senão 403 `https_required`.
- **Desktop:** aba **Terminais** em Salão e mesas (cartão 3 do `.dfm`, `TGridCrudController` +
  `TRhemDataGrid`, busca, situação, filtro por coluna — ambiente, mesa, pareamento —, exportação),
  editor (nome, mesa "Ambiente - Mesa", ativo) e faixa de pareamento abaixo da grade (código,
  validade, último acesso, Gerar código/Reparear, Revogar com confirmação); menu de contexto com
  editar, gerar código, revogar, ativar e inativar. Ícones novos `tablet` e `key`
  (`scripts/icons.py`). Captura: `python scripts/test-terminals-desktop.py` (`build/evidence/terminals`).
- **React:** `PairPage` com o formulário do código (formata `ABCD-EFGH`; mensagens para inválido,
  expirado, usado, terminal/mesa inativos, limite de tentativas e HTTPS), mutação TanStack Query
  que grava a identidade no cache em memória e abre o cardápio; logotipo da empresa no cabeçalho
  pela credencial do terminal. Nada no `localStorage` além do tema. Proxy do Vite: todos os métodos
  e o cookie só em `/v1/tablet/` (`shared/api/proxyRules.ts`); o administrativo segue só leitura.
- `scripts/capture-ui.ps1`: o tema agora é trocado pelo botão do cabeçalho (o combo saiu do
  `Main.dfm` na Fase 8) e há a página `terminals`.

## 9.3 — como ficou

- **Sem migração.** Fachada de leitura no `TTableTerminalService` (que já autentica pelo cookie):
  `Menu`, `ProductOptions` e `ProductImage` abrem a transação, conferem a credencial no banco
  (`BeginTablet`, 401 `invalid_terminal` se revogada/inativa) e usam a filial/empresa da credencial.
  O serviço recebe `IOrderRepository` (opções) e `IImageStore` (arquivos) pelo construtor.
- **Regras reaproveitadas, nada novo para o cardápio:** `IRecordRepository.MenuView(scope, 'salon', agora)`
  (preço vigente, cardápio/item/produto/categoria ativos, disponibilidade da filial) e
  `IOrderRepository.OptionGroups`. Um produto em dois cardápios do salão aparece uma vez (primeira
  ocorrência, `TTerminalRules.FirstOccurrences`, regra pura com DUnitX); categorias na ordem do menu-view.
- **Rotas:** `GET /v1/tablet/menu` → `{at, currency, categories[], items[{product_id, code, description,
  category, unit, available, amount_cents|null, image_url|null}]}` (`available=false` sem preço vigente;
  sem `menu_id`); `GET /v1/tablet/products/{id}/options` → `{data: grupos}` só para produto com preço no
  cardápio vigente (senão 404); `GET /v1/tablet/product-images/{id}` só para a imagem exibida de produto
  do cardápio vigente (senão 404), com `nosniff` e o `no-store` do pipeline. Todas exigem o transporte da
  9.2 (`https_required`). O token administrativo não abre essas rotas (401).
- **React:** `features/menu/api.ts` (cliente sobre o transporte comum `createTabletTransport`, extraído de
  `features/terminals/api.ts`; `canOrder`, `menuSections`, `normalizeSearch`, `optionRule`) e
  `apps/tablet/MenuPage.tsx` (`MenuPage` busca e reconsulta a cada 1 min; `MenuView` sem dados para
  teste; `ProductDialog` com perguntas/complementos só leitura). Estados: carregando (skeleton), vazio,
  sem resultado, erro/sem conexão com "Tentar novamente"; 401 invalida a identidade e volta ao
  pareamento. Item aberto que sai do cardápio vira "indisponível" no detalhe. Detalhe aberto marca
  atividade `menu-detail` (a atualização da PWA espera). `apps/tablet/queryKeys.ts` evita import circular.
- **Para a 9.4:** o detalhe já tem preço e perguntas; falta a escolha (seleção conforme `min/max`), a
  quantidade e o botão "Adicionar" (só quando `canOrder`). O servidor revalida tudo no envio.

## 9.4 — como ficou

- **Migração 019** `019_tablet_order_submissions`: `tablet_order_submissions` (empresa, filial, terminal,
  comanda, `idempotency_key`, SHA-256 do conteúdo, quantidade de linhas, total, instante; único
  `(terminal_id, idempotency_key)`); `order_items.origin` (`staff`|`tablet`, padrão `staff`) e
  `order_items.submission_id`; `print_jobs.created_by` passa a aceitar nulo, com `print_jobs.terminal_id`
  e a verificação "usuário ou terminal". Nenhuma migração publicada foi editada.
- **Sem subsistema novo:** o envio é `TOrderService.SubmitFromTablet`, o mesmo serviço do Desktop.
  `AddItem` foi fatiado em `NewProductItem` (cardápio do salão, preço vigente, IT-01..03), `PriceOptions`
  (`TOptionRules.Validate`, adicionais, média de sabores) e `InsertLine`; o Desktop e o tablet usam as
  três. O terminal é autenticado **na mesma transação** por `ITabletAuthenticator`
  (`TTabletAuthenticator`, sobre `table_terminals`, mesma conexão).
- **Transação do envio:** credencial válida (senão 401 e o cookie é apagado) → `SELECT ... WITH LOCK`
  da comanda (serializa com o Desktop e com o segundo toque) → chave já registrada? mesmo hash = devolve o
  resultado gravado (200, `replayed`), outro conteúdo = 409 `idempotency_key_reused` → comanda de salão da
  **mesa do terminal** (senão 409 `attendance_changed`: id de outra mesa/filial ou atendimento anterior) e
  aberta (senão 409 `attendance_closed`) → calcula todas as linhas (falha = 422 com `item_index`, nada
  gravado) → compara com `expected_total_cents` (diferente = 409 `price_changed` com os valores vigentes,
  rollback) → grava submissão e itens (`origin=tablet`, `created_by` = terminal) → marca enviados **só os
  itens do envio** (`MarkSubmissionSent`; pendentes do garçom continuam pendentes) → versão da comanda +1
  → fila de produção por setor (`TProductionQueue`, mesma do Send, cabeçalho "Salão (tablet)") → auditoria
  `tablet.orders.submit` (sem usuário; terminal em `resource_id`) → commit. O reenvio nunca reimprime.
- **Abertura de comanda:** por padrão (migração 021, `establishments.tablet_self_open = 1`) o primeiro
  envio do tablet sem comanda (`attendance_id: null`) abre a comanda de salão da mesa do terminal
  (`opened_by` = terminal, auditoria `tablet.orders.open`); se a mesa já tiver comanda, o envio entra nela.
  `ux_orders_open_table` continua garantindo uma comanda por mesa (corrida = 409 `attendance_changed`).
  Desligado (Desktop › Salão e mesas › Terminais › "Autoatendimento"; `GET/PUT
  /v1/establishments/{e}/tablet-settings {self_open}`, `terminals.read`/`terminals.write`), vale a regra
  anterior: só o funcionário abre (CM-01/02) e o envio sem comanda recebe 409 `attendance_required`.
  `GET /v1/tablet/attendance` informa `self_open` para o tablet liberar o carrinho.
- **Rotas:** `GET /v1/tablet/attendance` → `{attendance: null | {id, number, status: open|closing,
  opened_at}}`; `POST /v1/tablet/orders/submissions {idempotency_key (16–64, [A-Za-z0-9-]), attendance_id,
  items[{product_id, quantity 1–99, note ≤140, options[{option_id, quantity}], expected_total_cents}] (1–50)}`
  → 201/200 `{id, idempotency_key, attendance_id, order_number, total_cents, created_at, replayed, items[]}`;
  campos desconhecidos (preço unitário, mesa, filial, comanda) = 400 `invalid_fields`;
  `GET /v1/tablet/orders/submissions/{key}` (só do próprio terminal; 404 = não registrado). As opções
  do tablet ganharam `amount_cents` (preço vigente do sabor em grupos `average`). OpenAPI atualizado.
- **Fotos:** `ETag` = SHA-256 do arquivo, `Cache-Control: private, no-cache` (antes `no-store`) e 304 com
  `If-None-Match`; credencial e cardápio vigente são conferidos antes, inclusive para o 304 (revogado = 401).
  O Service Worker continua sem guardar `/v1`.
- **Deduplicação do cardápio:** determinística (menu-view ordenado por cardápio/posição) e sem efeito no
  preço — o preço é por produto/filial/canal, igual em todos os cardápios. Nenhuma regra comercial mudou.
- **Desktop:** coluna **Origem** (Atendente/Tablet) nos itens da tela Pedidos (`.dfm`) e `TimerRefresh`
  (15 s, no `.dfm`): só com a tela visível, sem janela modal e sem ação em andamento; só reconstrói as abas
  se mudaram, recarrega o pedido mostrado só se a versão mudou, não escreve no rodapé e mantém o item
  focado. Captura: `python scripts/test-tablet-orders-desktop.py` (`build/evidence/tablet-orders`).
- **React:** `features/cart/` — `cart.ts` (regras puras espelhando `TOptionRules`: limites de respostas e
  quantidade, adicional por unidade, média de sabores com o mesmo arredondamento; assinatura da
  personalização; reducer; corpo do envio; chave reaproveitada enquanto o conteúdo não muda; `newKey` com
  `getRandomValues`, que funciona em HTTP), `api.ts` (`sendCart`: só declara sucesso com 200/201 ou com o
  envio encontrado pelo GET após falha de rede/5xx), `CartContext.tsx` (carrinho em memória acima das rotas;
  atendimento consultado a cada 15 s; troca/fim do atendimento esvazia o carrinho com aviso; falha de rede
  nunca esvazia; marca atividade `cart`). `apps/tablet/ProductDialog.tsx` (escolhas com alvos de 56 px,
  quantidade, observação, total ao vivo, "Adicionar" só com escolhas válidas e comanda aberta; também
  edita linhas), `CartPage.tsx` (linhas com escolhas/observação, quantidade, editar, remover, indisponível,
  revisão, envio com botão travado e atividade `submit`, mudança de preço com nova confirmação, erros por
  linha, "Tentar novamente" com a mesma chave, tela de sucesso com o número da comanda), barra "Ver pedido"
  no cardápio e sacola com contador no cabeçalho.
- **Observação de regra existente (não alterada):** `TOptionRules` exige `min_quantity` mesmo com
  `min_answers = 0`; o tablet trata essa pergunta como obrigatória ("Escolha 1") para não divergir do
  servidor. A semente do E2E passou a usar `min_quantity = 0` em "Gelo?".

## 9.5 — como ficou

- **Migração 020** `020_service_requests`: `service_requests` (empresa, filial, mesa, terminal, comanda
  opcional, `kind` waiter|bill|help, `status` pending|acknowledged|resolved|cancelled, quem/quando viu,
  resolveu ou cancelou, `seq` de chegada, versão); índice único "um chamado aberto por tipo e mesa"
  (aberto = pendente ou visto); permissões `service_requests.read`/`service_requests.write` (filial,
  concedidas ao perfil de instalação).
- **Atendimento com consumo e conta:** `GET /v1/tablet/attendance` → `{attendance: null | {id, number,
  status, opened_at, subtotal_cents, service_fee_cents, discount_cents, total_cents, paid_cents (líquido
  do troco), balance_cents, items[{id, parent_item_id, kind, description, quantity, unit_price_cents,
  total_cents, note, status, origin, created_at}]}, requests[]}`. Valores oficiais do `TOrderService`
  (o tablet não calcula a conta); itens cancelados e dados de usuários ficam fora. Os chamados listados são
  os abertos da mesa no atendimento atual (ou feitos sem comanda).
- **Chamados (tablet):** `POST /v1/tablet/service-requests {kind, attendance_id|null}` → 201 novo ou 200 o
  aberto do mesmo tipo (o terminal é travado: toques simultâneos não duplicam). `attendance_id` é o
  atendimento que o tablet está vendo; diferente do atual = 409 `attendance_changed`; conta sem comanda =
  409 `attendance_required`. `POST /v1/tablet/service-requests/{id}/cancel`: só o pendente da própria mesa
  (visto = 409 `service_request_not_pending`; outra mesa = 404). Auditoria `tablet.service_requests.*`.
- **Chamados (funcionário):** `GET /v1/establishments/{e}/service-requests[?status=open|all]` (abertos do
  mais antigo para o mais novo; `all` = 200 mais recentes), `POST .../{id}/acknowledge` (pendente → visto)
  e `POST .../{id}/resolve` (pendente/visto → resolvido), com a linha travada (quem chega depois: 409
  `service_request_closed`) e auditoria `service_requests.acknowledge|resolve`. Implementado no
  `TTableTerminalService` (mesmo serviço do tablet) e regras puras em `TTerminalRules`
  (`ValidRequestKind`, `RequestOpen`, `RequestTransition`).
- **Desktop:** o sino do cabeçalho (antes "módulo indisponível") é a central de chamados: `TimerRequests`
  (15 s, no `.dfm`) consulta só com sessão, filial e `service_requests.read`; contador vermelho com os
  pendentes, aviso sonoro e mensagem na barra de status só para chamado novo (sem abrir janela sozinho).
  Clique abre `TServiceRequestsForm` (`.pas`/`.dfm`, grade `TRhemDataGrid`): Vi o chamado (Enter),
  Resolver (F9), Atualizar (F5), atualização a cada 10 s enquanto aberta.
- **React:** `apps/tablet/AttendancePages.tsx` — "Meus pedidos" (consumo com adicionais, observação,
  "Na cozinha"/"Lançado pelo atendente", origem), "Minha conta" (consumo, taxa, desconto, total, pago, falta
  pagar; "Pedir a conta" com a situação do chamado; aviso de conta em fechamento), botão "Chamar atendente"
  no cabeçalho com painel (garçom, conta, ajuda; chamados abertos com cancelar o pendente) e boas-vindas
  quando a mesa não tem comanda. `CartProvider` consulta o estado da mesa a cada 15 s, dobrando até 2 min
  com falhas seguidas e sem consultar em segundo plano; quando o atendimento termina ou muda, o carrinho é
  esvaziado, aparece "Atendimento encerrado. Obrigado pela visita!" e qualquer tela volta ao cardápio.
- **Restrições mantidas:** o tablet não dá desconto, não cancela itens, não recebe e não fecha a comanda
  ("Pedir a conta" só chama o atendente).

## 9.6 — como ficou

Sem migração. Decisão do ADR-0018 implementada sem proxy e **sem alterar o fonte fixado do Horse**.

- **HTTPS nativo:** `Api/RhemAliceFood.Api.HttpSys.pas` — `AddHttpsListener` registra `https://+:<HttpsPort>/`
  no URL group do provider (`THorseProviderHttpSys.UrlGroupId`) logo após o `Listen` (falha = servidor não
  sobe, mensagem com a causa); `RequestIsTls` lê `HTTP_REQUEST.pSslInfo` (RTTI do campo `FRequest` de
  `THttpSysRawRequest`). HTTP e HTTPS em portas distintas (8090/8443 pelo instalador; `HttpsPort=0` = sem
  HTTPS, padrão sem instalador). `TApiRequestContext.Secure` = TLS real ou `X-Forwarded-Proto` só com
  `TrustProxy`; usado no cookie `Secure`, no `https_required` e na mesma origem `https://`. Host aceita as
  duas portas.
- **Frontend autocontido:** `WebRoot` vazio = pasta `web` ao lado do executável (se tiver `index.html`),
  `WebRoot=none` desliga; MIME por tabela própria (`StaticMediaType`: js, css, html, webmanifest, json,
  svg, png, jpg, webp, ico, woff/woff2, crt); `assets/` imutável, demais `no-cache`; path traversal como
  antes; rota inexistente da API continua 404 JSON. Com HTTPS ligado, **páginas** pedidas por HTTP de
  outro dispositivo recebem 308 para a porta HTTPS (API e loopback não). `/rhemalice-food-ca.crt` serve a
  CA interna (`<DataDir>\certificates`) por HTTP, para o tablet instalar. `build-delphi.cmd` copia
  `src\web\dist` para `<saída>\web`.
- **Configuração:** `HttpsPort`, `PublicHost` (vai para `AllowedHosts` e para o endereço/QR), `.ini`
  procurado em `RHEMALICE_FOOD_CONFIG` › ao lado do exe › `%ProgramData%\RhemAliceFood`.
- **Instalador** `scripts/install-server.ps1` (elevado, idempotente, reversível): binários em Program Files
  (sem `.ini`/dcu/testes; `web` espelhada), dados e `.ini` em ProgramData (só chaves gerenciadas), CA
  interna (10 anos, não exportável, confiável na máquina) + certificado do servidor (825 dias; localhost,
  nome, FQDN, IPs, `-HostNames`; reaproveitado por etiqueta dos nomes), ou `-CertificateThumbprint`
  (domínio próprio); `netsh http add sslcert` + URL ACL (`sddl=D:(A;;GX;;;BU)`), firewall Domínio/Privado
  por grupo, aviso de rede Pública, serviço via `install-service.ps1` com `RHEMALICE_FOOD_CONFIG` no
  ambiente do serviço, conferência `https://localhost:<porta>/health`. `-Uninstall` (+ `-RemoveCertificates`,
  `-RemoveFiles`) desfaz tudo e preserva os dados. `scripts/publish-web.ps1` troca só a pasta `web`
  (`web.nova` → `web`, anterior em `web.anterior`).
- **Diagnóstico:** `GET /v1/establishments/{e}/deployment` (`terminals.read`, `TDeploymentController`):
  serviço (SCM), portas, certificado associado (HTTP.sys + `LocalMachine\<store>`: assunto, emissor,
  validade, nomes DNS), publicação do React, firewall (regras TCP que citam a porta ou do próprio
  `Server.exe`; regras de apps empacotados com "qualquer protocolo" são ignoradas), IPv4, endereços dos
  tablets e URL da CA, `issues[]` por regras puras (`Domain/Rules/RhemAliceFood.Domain.Rules.Deployment.pas`).
  Sondas em `Infrastructure/Windows/RhemAliceFood.Infrastructure.Windows.Deployment.pas` (somente leitura).
- **Desktop:** Salão e mesas › Terminais › botão **Rede e tablets** → `TNetworkForm` (`.pas`/`.dfm`): grade
  de situação com tons, pendências em português, endereço escolhível, QR Code (aplicativo ou certificado da
  CA; codificador `ACBrDelphiZXingQRCode`, já no build), Copiar endereço, Testar HTTPS (valida o
  certificado a partir desta máquina), F5.
- **React:** `PairPage` avisa quando aberta sem HTTPS (`window.isSecureContext`), indicando o endereço do
  assistente.
- **Documentação:** `docs/deployment.md` reescrito (instalação, HTTPS, CA no Android, domínio próprio,
  quiosque/fixação de tela, recuperação após reinício); ADR-0018 marcado como implementado.

## 9.7 — como ficou

Implementada conforme o ADR-0019 e o plano abaixo, **sem commit nesta sessão** (aguardando validação).

- **Migração 022** `022_tablet_attendance_start`: `table_terminals.table_id` deixa de ser obrigatório;
  `dining_tables.access_code_hash`/`access_code_created_at` (só SHA-256, índice único); `users.pin_lookup`
  (SHA-256, único na instalação), `pin_hash` (Argon2id) e `pin_created_at`; `table_attendance_sessions`
  (terminal, funcionário, mesa, comanda, aberta/encerrada, motivo; um atendimento ativo por terminal).
  Migrações publicadas não foram editadas; terminais antigos mantêm a mesa e a credencial (modo legado).
- **Regras puras** em `TTerminalRules`: código curto da mesa (6 caracteres do mesmo alfabeto sem
  ambíguos, normalização e `ABC-DEF`) e PIN de exatamente 6 dígitos; DUnitX cobre geração, formato e
  recusas.
- **Aplicação** (`TTableTerminalService`): `StartSession` autentica o terminal pela credencial, trava a
  linha do terminal (duas requisições simultâneas não abrem duas sessões), confere PIN (lookup + Argon2id)
  e código da mesa (SHA-256) no escopo da filial, aplica o mesmo limite por IP do pareamento (chave
  `tablet.attendance`, 10/15 min → 429 `attendance_temporarily_limited`), abre a comanda de salão com
  `opened_by`/`attendant_id` = funcionário ou assume a comanda aberta da mesa (atualiza o atendente),
  encerra a sessão anterior (`switched`/`assumed`) e grava auditoria com `actor_id` do funcionário e
  `resource_id` do terminal. `ReadSession` informa a sessão ativa e `required`; `EndStaleSessions`
  encerra a sessão quando a comanda foi paga/encerrada ou a mesa/ambiente foi inativado. A sessão manda
  na mesa de todos os fluxos do
  tablet; sem sessão e sem mesa fixa, as rotas de mesa respondem 409 `attendance_required`.
- **Código da mesa** (`POST /v1/establishments/{e}/tables/{id}/access-code`, `floor.write`): gera (substitui)
  o código e o devolve só nesta resposta; no banco fica o hash; mesa inativa 409 `table_inactive`, mesa de
  outra filial 404.
- **PIN do funcionário** (`PUT|DELETE /v1/users/{id}/pin`, `users.write`): PIN repetido na instalação 422
  `pin_in_use`; `GET /v1/users` e `/v1/users/{id}` passam a informar `has_pin` (nunca o hash); auditoria
  `users.pin_set`/`users.pin_clear`.
- **API do tablet:** `GET /v1/tablet/session` (200 `{session|null, required}`) e `POST /v1/tablet/session`
  `{pin, table_code}` (201 novo, 200 reenvio do mesmo garçom/mesa; 422 `invalid_credentials`/
  `table_inactive`; 429; CSRF e transporte das demais escritas). `GET /v1/tablet/terminal` devolve
  `table: null` enquanto não houver sessão e `employee_name` quando houver. OpenAPI atualizado.
- **Desktop:** Terminais com mesa fixa opcional (`(nenhum)`); ao limpar a mesa a credencial do aparelho é
  preservada. Mesas ganharam o cartão “Código da mesa para o garçom” (gerar/regerar; só o último código
  gerado na sessão da tela fica visível). Usuários ganharam “PIN do garçom” (definir/revogar; 6 dígitos).
  Tudo em `.pas`/`.dfm` com os componentes existentes.
- **PWA:** após o pareamento, `GET /v1/tablet/session` decide: terminal com mesa fixa segue ao cardápio
  (modo legado); terminal da filial sem sessão abre a nova **tela de início** (PIN + código da mesa). A
  sessão é consultada a cada 15 s; comanda paga/encerrada devolve o tablet ao início. Claro/escuro,
  erros de PIN/código/limite/rede e “Sem mesa” no cabeçalho cobertos por Vitest; alterar mesa exige o
  fluxo do garçom (o consumidor não troca nem libera).
- **Compatibilidade:** terminais pareados antes da 9.7 continuam funcionando com a mesa fixa; para adotar
  o novo fluxo, o administrador limpa a mesa no cadastro (sem revogar a credencial).

## Plano resumido 9.3–9.6

- **9.3** `GET /v1/tablet/menu` (fachada sobre `menu-view?channel=salon` da filial do terminal),
  `GET /v1/tablet/products/{id}/options` (sobre `order-options`) e imagens por
  `/v1/tablet/product-images/{id}` (só imagens do cardápio vigente). Cards com foto, categorias,
  busca, estados vazio/erro/indisponível. Sem DataGrid.
- **9.4** (feita; ver "9.4 — como ficou") Carrinho em memória (Zustand se necessário). `POST /v1/tablet/orders/submissions
  {idempotency_key, attendance_id, items[]}`: uma transação que trava a comanda aberta da mesa
  (aberta pelo funcionário; senão 409 `table_not_open`), revalida preço/disponibilidade/
  complementos com as regras existentes, inclui e envia (impressão por setor). Tabela de
  submissões (terminal, chave, hash do conteúdo, resultado): mesma chave = mesmo resultado;
  conteúdo diferente = 409. Timeout → consultar `GET .../submissions/{key}`.
- **9.5** (feita; ver "9.5 — como ficou") `GET /v1/tablet/attendance` (itens, totais oficiais, pagos, saldo); migração de
  `service_requests` (waiter|bill|help; pending|acknowledged|resolved|cancelled; uma pendente por
  tipo); lista no Desktop com confirmar/resolver e auditoria. Polling com backoff, pausado em
  segundo plano. `attendance_id` (comanda) em toda escrita: comanda encerrada → 409
  `attendance_closed` → o tablet limpa carrinho/consumo e volta às boas-vindas.
- **9.6** (feita; ver "9.6 — como ficou") (ADR-0018) servidor autocontido, sem proxy obrigatório:
  - `src/web/dist` numa pasta `web` junto aos executáveis, `WebRoot` configurado automaticamente;
    fallback do React Router só fora de `/v1` e `/health` (rota inexistente da API continua 404
    JSON); MIME de webmanifest, JS, CSS, fontes e imagens; `assets/` imutável, `index.html`/`sw.js`/
    manifesto `no-cache`; proteção contra path traversal; atualizar o frontend trocando só a pasta.
  - HTTPS nativo: o provider do Horse registra só `http://` (linha ~2068 de
    `Horse.Provider.HttpSys.pas`), mas expõe `UrlGroupId` e a requisição traz `pSslInfo`:
    acrescentar `https://+:<porta>/` ao URL group e detectar TLS por `pSslInfo` (substitui o
    `X-Forwarded-Proto` no cookie `Secure` e no controle de transporte). Certificado próprio via
    `netsh http add sslcert`, nunca o A1. Confiança nos tablets: CA interna instalada no Android
    ou domínio próprio com certificado público e DNS local.
  - Instalador idempotente e reversível: serviço do Windows independente do Desktop, acesso
    simultâneo de vários tablets, firewall, URL ACL, binding SSL; binários separados dos dados
    graváveis em `ProgramData`.
  - Assistente de configuração no administrativo: estado do serviço, portas HTTP/HTTPS,
    certificado, endereços de rede, conectividade, publicação do React, endereço e QR Code da
    PWA, diagnóstico de firewall e certificado.
  - Documentar instalação da PWA, fixação de tela/modo quiosque Android e recuperação após reinício.

## Pagamentos integrados (fase futura, fora da Fase 9)

ACBr fixado em r49437 com checkout **parcial** (`dependencies/acbr.lock.json`: só NFC-e). TEF
(`ACBrTEFAPI`/`ACBrTEFD`) e Pix (`ACBrPIXCD`) exigem acrescentar caminhos ao lock **na mesma
revisão** e validar compilação; não atualizar a revisão sem teste de compatibilidade. Escopo a
planejar: provedores por filial, terminal de pagamento × caixa, pinpad, NSU/autorização,
bandeira/adquirente/modalidade/parcelas, ids externos, Pix `txid`/`endToEndId`, idempotência,
consulta/confirmação/cancelamento, recuperação de pendentes, conciliação, dados do pagamento no
XML fiscal, credenciais protegidas. Nunca guardar PAN completo, CVV, trilha ou PIN. A PWA não
acessa DLL nem SDK Android: a integração roda no servidor/caixa (ou app nativo), e nenhuma
confirmação financeira vem só do frontend ou de comprovante do consumidor.

## Arquivos principais (web)

- `src/web/src/main.tsx` — roteador e carregamento sob demanda.
- `src/web/src/apps/admin/` — cliente web existente (movido de `src/`, sem mudança de comportamento).
- `src/web/src/apps/tablet/` — `index.tsx` (providers), `TabletRoutes.tsx` (guarda/rotas/atualização),
  `TabletShell.tsx`, `PairPage.tsx`, `StatusScreen.tsx`.
- `src/web/src/features/pwa/` — `config.ts` (manifesto/workbox), `usePwaUpdate.ts`, `useInstallPrompt.ts`.
- `src/web/src/features/terminals/api.ts` — identidade, pareamento e transporte comum do tablet.
- `src/web/src/features/menu/api.ts`, `src/web/src/apps/tablet/MenuPage.tsx` — cardápio digital (9.3).
- `src/web/src/features/pwa/updatePolicy.ts` — atualização sem o consumidor; `useActivity` para 9.4/9.5.
- `src/web/src/shared/api/proxyRules.ts` — regras do proxy de desenvolvimento.
- `src/web/src/features/cart/` (`cart.ts`, `api.ts`, `CartContext.tsx`), `src/web/src/apps/tablet/{ProductDialog,CartPage,ProductPhoto}.tsx` — carrinho e envio (9.4).
- `src/web/src/apps/tablet/AttendancePages.tsx` — consumo, conta, chamados e boas-vindas (9.5).
- `src/web/src/shared/` — `api/client.ts`, `theme/` (tokens, tema MUI, preferência), `hooks/`, `components/`.
- Servidor: `src/delphi/Api/RhemAliceFood.Api.Middlewares.pas` (`StaticFiles`, MIME, erros e origem
  do tablet); 9.2: `Domain/Rules/RhemAliceFood.Domain.Rules.Terminals.pas`,
  `Application/Services/RhemAliceFood.Application.Services.TableTerminals.pas`,
  `Infrastructure/Repositories/RhemAliceFood.Infrastructure.Repositories.TableTerminals.pas`,
  `Api/Controllers/RhemAliceFood.Api.Controllers.TableTerminals.pas`,
  `Bootstrap/RhemAliceFood.Bootstrap.Settings.pas` (`TabletAllowHttp`).
- Desktop: `desktop/RhemAliceFood.Desktop.Floor.pas/.dfm` (aba Terminais).
- 9.4: `Application/Services/RhemAliceFood.Application.Services.Orders.pas` (`SubmitFromTablet`,
  `TabletAttendance`, `TabletSubmission`), `TTabletAuthenticator` no serviço de terminais, rotas no
  controlador de terminais, `desktop/RhemAliceFood.Desktop.Orders.pas/.dfm` (Origem e atualização periódica).
- 9.5: chamados em `TTableTerminalService`/`TTableTerminalRepository`/controlador de terminais;
  `desktop/RhemAliceFood.Desktop.ServiceRequests.pas/.dfm` e o sino em `RhemAliceFood.Desktop.Main.pas/.dfm`.
- Testes: `tests/delphi/RhemAliceFood.Terminals.Tests.pas`, `scripts/test-terminals-api.py`,
  `scripts/test-tablet-orders-api.py`, `scripts/test-tablet-orders-desktop.py`, `scripts/test-tablet-attendance-api.py`,
  `src/web/tests/browser/tablet-order-real.spec.ts`,
  `scripts/test-terminals-desktop.py`, `src/web/tests/browser/tablet-real.spec.ts`.

- 9.6: `Api/RhemAliceFood.Api.HttpSys.pas`, `Api/Controllers/RhemAliceFood.Api.Controllers.Deployment.pas`,
  `Domain/Rules/RhemAliceFood.Domain.Rules.Deployment.pas`, `Infrastructure/Windows/RhemAliceFood.Infrastructure.Windows.Deployment.pas`,
  `desktop/RhemAliceFood.Desktop.Network.pas/.dfm`, `scripts/install-server.ps1`, `scripts/publish-web.ps1`,
  `scripts/test-https.py`, `scripts/test-network-desktop.py`.

Migrações introduzidas na Fase 9: 018 (9.2), 019 (9.4), 020 (9.5); a 9.6 não tem migração. Endpoints: os da
9.2 a 9.5 acima e `GET /v1/establishments/{e}/deployment` (9.6).

## Testes executados

**9.7 (2026-12-01/02), build Delphi isolado (`RHEMALICE_FOOD_BUILD_DIR=build\phase97`), bancos temporários:**
- DUnitX núcleo 125/125 (novos: código curto da mesa e PIN individual); Desktop 40/40.
- `test-tablet-session-api.py` 4/4 (novo): terminal sem mesa e `required`; hash do código da mesa e do
  PIN no banco; PIN/código errados sem abrir comanda; início abre comanda com `opened_by`/`attendant_id`;
  reenvio idempotente (uma sessão, uma comanda); seis inícios simultâneos no mesmo terminal (um 201,
  sessão e comanda únicas); identidade/atendimento com a mesa; encerramento da
  comanda libera a sessão (`order_closed`) e o tablet volta a `required`; mesa inativada também libera
  e o novo início responde `table_inactive`; troca de mesa (`switched`),
  assunção por outro garçom (`assumed`, atendente atualizado), funcionário de outra filial recusado,
  outro terminal da filial; CSRF, `https_required`, limite por IP (429 com `Retry-After`), permissões
  (`floor.write`, `users.write`), isolamento de mesa/filial, formato e duplicidade de PIN, `has_pin` e
  revogação.
- Regressão Python completa: contracts, security, organization, catalog, options, orders, cash,
  customers, delivery, split, printing, fiscal, sample-data (última migração 22), terminals,
  tablet-orders, tablet-attendance, server-infra 18/18 e https 7/7: OK.
- Web: `tsc -b` OK; Vitest 77/77 (novos: cliente de sessão/CSRF, tela de início, “Sem mesa”);
  `npm run build` OK (precache 17 arquivos); Playwright 20/20 com a API real: o cenário de comanda
  aberta pelo funcionário passou a desligar o autoatendimento no próprio seed; o teste de pareamento
  ganhou limite de 60 s por causa das consultas adicionais; novo cenário do garçom (parear um tablet
  da filial, PIN errado com a mesma mensagem, PIN + código da mesa, cardápio na mesa M06 em claro e
  escuro, sem ação de trocar/liberar mesa).
- Desktop real: `test-terminals-desktop.py` OK (aba Terminais com o novo cadastro sem mesa obrigatória,
  capturas claro/escuro). A tela Usuários e o cartão do código da mesa foram verificados por DUnitX e
  pela API; não há captura automatizada dedicada.

**Limitações efetivas:** a migração 022 **não** foi aplicada no banco real do servidor instalado
(o servidor em execução continua com o esquema anterior); sem tablet Android real; o início do
atendimento ainda não foi executado ponta a ponta em hardware (a homologação da Fase 9 continua o
próximo passo). Gorjetas: só o registro do responsável na comanda; cálculo/distribuição/pagamento
continuam fora de escopo.

**9.6 (2026-12-01), build Delphi isolado (`RHEMALICE_FOOD_BUILD_DIR=build\phase96`), bancos temporários,
PowerShell elevado:**
- DUnitX núcleo 115/115 (novos: endereços dos tablets e pendências de implantação); Desktop 39/39 (botão Rede e
  tablets, modal com eventos do `.dfm`, linhas e tons do diagnóstico, tradução das pendências, QR Code desenhado).
- `test-https.py` 7/7 (novo, certificado temporário em `LocalMachine\My` + `netsh http add sslcert`, removidos no
  fim): `/health` por TLS com o certificado verificado e HTTP na outra porta; HTTP na porta HTTPS falha; React por
  HTTPS (MIME, cache, 404 JSON da API); cookie `Secure` só por TLS real (`X-Forwarded-Proto` sem `TrustProxy`
  ignorado); pareamento por HTTPS; da rede (IP da LAN) HTTP = `https_required` e HTTPS aceito; página por HTTP
  da rede = 308 para HTTPS, API não redirecionada, CA baixável por HTTP (DER), loopback sem redirecionamento;
  mesma origem `https://` aceita e `http://` na porta HTTPS recusada; diagnóstico (certificado associado,
  nomes, validade, `web` publicada, CA, `tablet_url` https, permissão e filial inexistente).
- `test-server-infra.py` 18/18 (novos: MIME de js/css/woff2/svg/png/ico/webmanifest/html, CA ausente = 404,
  sem HTTPS nada redireciona; pasta `web` ao lado do executável publicada sem `WebRoot`; `WebRoot=none`), inclusive
  rede local e serviço do Windows (elevado).
- Regressão Python: contracts (OpenAPI com `/deployment`), sample-data, security, terminals, tablet-orders,
  tablet-attendance, orders, catalog, options, cash, split, printing, organization, customers: OK.
- Web: `tsc -b` OK; Vitest 74/74 (novo: aviso sem HTTPS no pareamento); `npm run build` OK; Playwright 19/19 com a API real.
- Desktop real: `test-network-desktop.py` (HTTPS nativo com certificado temporário) — capturas
  `build/evidence/network/network-{app,ca}-{light,dark}.png`; layout revisado (altura do QR) e falso positivo do
  firewall corrigido (regras de apps empacotados) após a primeira captura.
- Instalador: análise sintática e funções de `.ini` (preserva o resto do arquivo, sem duplicar chaves) e da
  etiqueta dos nomes testadas isoladamente; `publish-web.ps1` executado duas vezes numa pasta temporária (troca e
  `web.anterior`).

**Limitações efetivas:** `install-server.ps1` **não foi executado de ponta a ponta nesta máquina** (instala
serviço, CA raiz e regras de firewall; a execução foi bloqueada pela política de permissões da sessão) — os
mesmos passos (certificado, `netsh sslcert`, HTTPS, serviço do Windows) foram cobertos separadamente por
`test-https.py` e `test-server-infra.py`; rodar o instalador numa máquina de homologação antes do restaurante.
Sem tablet Android real (instalação da CA, instalação da PWA, fixação de tela e atualização do Service Worker
em dispositivo seguem só documentadas). `RequestIsTls` depende do nome do campo privado `FRequest` do provider
(Horse fixado em `1a4157e0`); ao atualizar o Horse, rodar `test-https.py`.


**9.5 (2026-12-01), build Delphi isolado (`RHEMALICE_FOOD_BUILD_DIR`), banco temporário:**
- DUnitX núcleo 113/113 (novo: transições dos chamados); Desktop 39/39 (sino com `TimerRequests` e contador
  no `.dfm`, modal de chamados com colunas e eventos ligados).
- `test-tablet-attendance-api.py` 2/2 (novo): estado sem comanda; consumo do atendente e do tablet sem o item
  cancelado e sem usuários; totais iguais aos da comanda do Desktop, inclusive em fechamento com desconto;
  chamado sem comanda, conta exige comanda, toque repetido e 6 toques simultâneos (um 201), tipo inválido e
  campo extra; atendimento divergente (409); funcionário lista na ordem de chegada, confirma e resolve,
  segundo clique 409; outra filial não vê nem altera; consumidor cancela só o pendente da própria mesa;
  resolvido permite novo chamado; auditoria; chamado do atendimento encerrado some do tablet e continua no
  Desktop; permissões (leitura não escreve, sem permissão 403); revogação 401.
- Regressão Python: contracts, sample-data (última migração 20), security, catalog, options, orders, cash,
  split, printing, terminals, tablet-orders, server-infra: OK.
- Web: `tsc -b` OK; Vitest 73/73 (7 novos em `features/cart/attendance.test.tsx`); `npm run build` OK;
  Playwright 19/19 com a API real: depois do envio, "Meus pedidos", "Minha conta" com o total oficial,
  pedir a conta, chamar o atendente, chamado confirmado pela API administrativa aparece como "já viu",
  comanda fechada e paga no caixa → o tablet volta sozinho às boas-vindas com o aviso de encerramento.
- Capturas em `build/evidence/`: `tablet-attendance-orders-{light,dark}.png`,
  `tablet-attendance-bill-{light,dark}.png`, `tablet-attendance-service-light.png`,
  `tablet-attendance-welcome-dark.png`.

**Limitações efetivas:** sem captura automatizada da modal de chamados do Desktop (coberta por DUnitX e
pela API); chamado aberto de um atendimento encerrado precisa ser resolvido no Desktop (não é encerrado
sozinho); sem notificação push (consulta a cada 15 s); sem tablet Android real e sem HTTPS nativo (9.6).

**9.4 (2026-12-01), build Delphi isolado (`RHEMALICE_FOOD_BUILD_DIR`), banco temporário:**
- DUnitX núcleo 112/112 (3 novos: chave de idempotência, hash do conteúdo sensível a qualquer mudança,
  `If-None-Match`); Desktop 39/39 (coluna Origem e `TimerRefresh` no `.dfm`). Uma execução do runner do
  Desktop dentro do `test-delphi.cmd` terminou com código 255 sem falha listada; reexecutado duas vezes
  isoladamente: 39/39, código 0.
- `test-tablet-orders-api.py` 5/5 (novo): sem comanda (attendance null, 409); lote com produtos,
  complementos, mesmo produto com personalizações diferentes e pizza meio a meio (média); itens na comanda
  do Desktop com `origin`, item do garçom continua pendente, subtotal e versão; produção por setor com
  "(tablet)", `terminal_id` e `created_by` nulo; auditoria; reenvio = 200 sem duplicar itens nem impressões;
  GET pela chave; mesma chave com outro conteúdo = 409; chave isolada por terminal; validação atômica
  (pergunta obrigatória, limite de adicionais, campos de preço/mesa forjados, quantidade, observação, 51
  linhas, chave curta, vazio); preço manipulado e preço alterado no Desktop = 409 `price_changed` sem gravar
  e aceito após confirmar; produto desativado = 422 com índice; isolamento entre mesas e filiais; sem
  cookie/CSRF/HTTPS; token administrativo recusado; comanda em fechamento = 409; requisição atrasada do
  atendimento anterior recusada; revogação = 401 com cookie apagado; 8 envios simultâneos com a mesma chave
  (um 201, nada duplicado); Desktop e tablet lançando em paralelo (linhas únicas, total coerente); fotos
  com ETag/304 só com credencial válida.
- Regressão Python: contracts, sample-data (última migração 19), server-infra, security, organization,
  catalog, options, orders, cash, customers, delivery, split, printing, fiscal, terminals: OK.
- Web: `tsc -b` OK; Vitest 66/66 (19 novos em `features/cart/cart.test.tsx`); `npm run build` OK
  (precache 17 arquivos, nenhuma rota de API); Playwright 19/19 com a API real (`scripts/test-web-e2e.py`),
  inclusive `tablet-order-real.spec.ts`: sem comanda não pede; pergunta obrigatória, adicional, quantidade,
  observação e total; mesmo produto em duas linhas; carrinho mantido ao navegar; edição de quantidade;
  revisão; duplo clique no envio; sucesso; comanda conferida pela API administrativa (itens `tablet`
  enviados, subtotal, produção Cozinha + Produção).
- Capturas reais em `build/evidence/`: `tablet-order-menu-{light,dark}.png`,
  `tablet-order-detail-{light,dark}.png`, `tablet-order-cart-{light,dark}.png`,
  `tablet-order-cart-portrait.png`, `tablet-order-review-{light,dark}.png`,
  `tablet-order-sent-{light,dark}.png`; Desktop: `tablet-orders/orders-options-{light,dark}.png`.

**Limitações efetivas:** sem tablet Android real e sem HTTPS nativo (9.6); a recuperação após timeout e a
mudança de preço na interface foram testadas por unidade (Vitest, transporte simulado) e pela API real
(Python), não com a rede caindo durante o Playwright; o Desktop vê itens do tablet em até 15 s (sem
notificação sonora); "Meus pedidos" e "Minha conta" continuam para a 9.5; a 019 **não** foi aplicada no
banco real nesta sessão (aplicada depois, a pedido, junto com a 020).

**9.3 (2026-12-01), build Delphi isolado (`RHEMALICE_FOOD_BUILD_DIR`), banco temporário:**
- DUnitX núcleo 109/109 (novo: `KeepsFirstOccurrences`). Desktop sem mudança.
- `test-terminals-api.py` 9/9 (novo `test_tablet_menu_options_and_images`): sem cookie 401, token
  administrativo 401, HTTP da rede 403 `https_required`; dois cardápios do salão com o mesmo produto
  (uma vez), item de delivery, indisponível e de outra filial fora; categorias na ordem; item sem preço
  `available=false`; imagem PNG pela credencial (bytes, tipo, `nosniff`), imagem de produto fora do
  salão e id inválido 404; opções do produto com preço (e lista vazia), 404 para sem preço,
  indisponível, delivery e outra filial; terminal da outra filial vê só o próprio cardápio; tornar
  indisponível reflete na próxima consulta; revogação → 401 no menu e na imagem.
- Regressão Python: contracts, server-infra, security, catalog, options, orders, split, printing: OK.
- Web: `tsc -b` OK; Vitest 47/47 (8 novos em `features/menu/menu.test.tsx`); `npm run build` OK;
  Playwright 18/18 com a API real (`scripts/test-web-e2e.py`, semente com foto, item sem preço e
  pergunta): cardápio real pelo proxy do Vite, foto carregada (naturalWidth), busca sem acento,
  categoria, detalhe com pergunta, tema escuro; capturas `build/evidence/tablet-menu-light.png` e
  `tablet-menu-dark-detail.png`.

**Limitações efetivas:** sem tablet Android real; fotos sem cache HTTP (rede local; `no-store` como as
demais rotas da API, o Service Worker não guarda `/v1`).

**9.2 (2026-12-01), build Delphi isolado (`RHEMALICE_FOOD_BUILD_DIR`), banco temporário:**
- DUnitX núcleo 108/108 (7 novos: código, normalização, cookie, segredo, situação, instantes);
  Desktop 39/39 (aba Terminais no `.dfm`; contagem de ícones 63).
- `test-terminals-api.py` 8/8: pareamento válido; código inválido, expirado, reutilizado e
  substituído; 10 pareamentos simultâneos com o mesmo código (exatamente 1 sucesso); limite por IP
  (429) sem afetar outro IP; CSRF (sem cabeçalho, `Sec-Fetch-Site` cross-site), origem estranha e
  `https_required`; cookie sem `Secure` no loopback HTTP; revogação imediata e cookie apagado;
  reparear derruba o aparelho anterior; terminal inativo, troca de mesa e mesa inativa; outra
  filial/mesa (404/422, ids na URL do tablet ignorados); cookie não autentica o administrativo e o
  token administrativo não autentica o tablet; permissões (`terminals.read` não escreve, escopo de
  uma filial, perfil de pedidos sem acesso); identidade após reiniciar o servidor.
- Regressão Python: contracts, sample-data (última migração 18), security, organization, catalog,
  orders, cash, customers, options, printing, split e server-infra: OK.
- Web: `tsc -b` OK; Vitest 39/39; `npm run build` OK; Playwright 18/18 com a API real
  (`scripts/test-web-e2e.py`), inclusive `tablet-real.spec.ts`: pareamento pela UI através do proxy
  do Vite, cookie HttpOnly/SameSite=Strict/persistente fora do JS, "fechar e reabrir o navegador"
  (novo contexto com os cookies salvos) continua pareado, escrita forjada sem CSRF recusada pela API,
  revogação no administrativo devolve o tablet ao pareamento; regressão do administrativo web e
  do laboratório.
- Desktop real: `test-terminals-desktop.py` (capturas claro/escuro em `build/evidence/terminals`).

**Limitações efetivas:** sem tablet Android real, sem HTTPS nativo (o `Secure` foi testado pelo
proxy simulado com `X-Forwarded-Proto`), instalação/atualização da PWA em dispositivo não executadas
(dependem da 9.6); a política de atualização foi testada por unidade (Vitest), não com um Service
Worker novo publicado; capturas do Desktop em 1600×900 a 125% (cabeçalho "Mesa" abreviado).


**9.1 (2026-12-01):** `npx tsc -b` sem erros; Vitest 27/27 (novos: tokens, config da PWA,
cliente de identidade, telas do tablet); `npm run build` OK (precache de 17 arquivos, nenhuma
rota de API); Playwright 11 aprovados + 4 pulados (E2E operacional exige API semeada:
`scripts/test-web-e2e.py`, não executado). Cenários cobertos: tablet não pareado → pareamento,
`table_id` na URL ignorado, shell em landscape/portrait × claro/escuro (capturas em
`build/evidence/tablet-shell-*.png`), perda e retorno de conexão, terminal revogado volta ao
pareamento, manifesto instalável, cache do SW só com estáticos, raiz abre o administrativo.
Servidor: build isolado OK; `test-server-infra.py` 15/15 (novo: manifesto e `sw.js`).
Não executado: instalação real em Android e atualização da PWA em dispositivo (exigem HTTPS,
9.6); DUnitX (sem mudança de regra Delphi).

## Pendências reais

- ~~9.3~~ feita. Texto original: fachada `GET /v1/tablet/menu` sobre `menu-view?channel=salon` da filial do terminal (sem
  `catalog.read` para o consumidor), opções por produto sobre `order-options`, imagens só do
  cardápio vigente pela credencial do terminal; tela de cardápio com fotos, categorias, busca e
  estados vazio/erro/indisponível; produtos sem preço ou indisponíveis não podem ir ao carrinho.
  Reaproveitar `TTableTerminalService.Current` (ou extrair um `AuthenticateTerminal`) para
  autenticar cada rota nova pelo cookie e o `useActivity` para marcar atividade.
- ~~9.6~~ feita. Homologação no restaurante: rodar `install-server.ps1` numa máquina real, instalar a CA e a
  PWA num tablet Android, fixar a tela e conferir reinício do servidor e do tablet.
- 9.7 implementada e testada em banco temporário; **validação do responsável e commit pendentes**. A
  migração 022 ainda não foi aplicada no banco real; ao aplicar, o build oficial deve ser refeito com os
  apps fechados (o servidor em execução com o esquema anterior não abre o banco migrado).
- Tela VCL de clientes. Homologação NFC-e.
- `npm audit`: vulnerabilidades só em dependências de desenvolvimento (vitest/glob); produção limpa.

## Próxima ação

Validar a 9.7 nesta sessão (ou em revisão) e, aprovada, commit da fatia. Depois, a homologação da Fase 9
no restaurante: numa máquina de homologação/servidor, `npm run build` + `scripts\build-delphi.cmd` +
`scripts\install-server.ps1` (PowerShell elevado); aplicar a 022 no banco real com os apps fechados e
reiniciar o servidor; no Desktop, Salão e mesas › Terminais › Rede e tablets sem pendências; gerar o
código das mesas e o PIN dos garçons; num tablet Android, instalar a CA (QR "Certificado da CA"), abrir o
QR "Aplicativo", instalar a PWA, parear, iniciar o atendimento com PIN + código da mesa, fixar a tela e
conferir um pedido, a conta e um chamado; reiniciar servidor e tablet e conferir a volta sozinha.
Pendências fora da Fase 9: tela VCL de clientes, homologação NFC-e, pagamentos integrados (seção acima).

## Fase 9.7 — abertura do atendimento pelo garçom (autorizada em 2026-12-01)

### Decisão operacional

- O tablet é um dispositivo da filial, não fica permanentemente vinculado a uma mesa.
- Um funcionário identifica-se no tablet com seu PIN individual; em seguida informa o código
  curto impresso da mesa. Não haverá seleção livre de mesa nem dependência de câmera/QR.
- A API valida funcionário, filial, mesa ativa e terminal; abre a comanda de salão (ou associa o
  funcionário à comanda aberta, conforme a decisão abaixo) e passa a usar essa mesa como contexto
  temporário do tablet. O cliente então navega no cardápio, monta o pedido, consulta o consumo e chama
  o atendimento. IDs de funcionário, filial, mesa e comanda não são aceitos como autoridade do cliente.
- O funcionário autenticado fica registrado como responsável/atendente da comanda para permitir
  rastreabilidade da gorjeta por mesa. Este fluxo não define cálculo, distribuição nem pagamento de
  gorjetas; a taxa de serviço existente continua sendo uma regra separada.
- Quando a conta for encerrada/paga, a sessão temporária do tablet é liberada e a tela volta à
  identificação do garçom/mesa. Antes disso, somente uma operação autorizada de funcionário pode
  trocar/liberar a mesa; o tablet do consumidor não fecha conta.
- Se já existir comanda aberta, o garçom autenticado pode continuar/assumir o atendimento, e sua
  identidade é registrada na comanda. Conflitos e troca de responsável precisam ser transacionais e
  auditados.

### Plano de execução

1. **Contratos e migração (Delphi / Firebird):** criar a migração 022 sem alterar migrações
   publicadas; permitir terminais da filial sem `table_id`; persistir PIN de funcionário e
   credencial de mesa somente em formato derivado seguro; manter índice/limite de um atendimento
   ativo por mesa e relacionar a sessão temporária ao terminal, funcionário e comanda. Segredos não
   devem ser retornados em leituras comuns; o identificador exibido no código de mesa deve ser
   resolvido no servidor dentro da filial do terminal.
2. **Camada de domínio/aplicação:** adicionar regras puras de validação e estados; casos de uso
   para configurar/revogar PIN e código da mesa, autenticar funcionário, iniciar/continuar
   atendimento, consultar sessão corrente e liberar após encerramento. Reutilizar transações,
   autorização por filial, trilha de auditoria e prevenção de tentativas já existentes. Nenhuma
   regra comercial ou SQL deve ir para controllers/telas.
3. **API:** expor rotas administrativas com `terminals.write`/permissão de usuários apropriada e
   rotas do tablet sob `/v1/tablet/`. Aplicar limitação de tentativas para PIN/código, respostas que
   não revelem se funcionário ou mesa existem, cookie HttpOnly, CSRF, mesma origem e HTTPS. O
   início deve ser idempotente sob requisições concorrentes; atendimento de outra filial/mesa deve
   ser impossível mesmo com IDs forjados.
4. **Desktop VCL:** manter o cadastro de terminais por filial, sem mesa obrigatória; permitir
   gerar/renovar e imprimir/consultar o código da mesa no cadastro de mesas e configurar/revogar o
   PIN individual na gestão de usuários. Exibir cada segredo apenas no momento da geração. Usar
   `.pas` + `.dfm`, controles VCL existentes (`TRhemCard`, `TRhemFormField`, `TRhemButton`,
   `TRhemDataGrid`) e serviços da API; sem lógica de negócio ou acesso ao banco na tela.
5. **Tablet React/PWA:** substituir o fluxo operacional pelo passo a passo
   **identificação do funcionário → código da mesa → atendimento iniciado → cardápio**; oferecer
   teclado/touch, erros claros, estado offline, estados de mesa/comanda e retorno à identificação
   após encerramento. Reutilizar MUI, TanStack Query, tokens/temas claro e escuro, identidade visual
   e componentes existentes; não guardar PIN, código ou sessão em `localStorage`.
6. **Compatibilidade e remoção do fluxo antigo:** preservar terminais e credenciais existentes com
   migração compatível; documentar como as instalações atuais migram; eliminar a associação
   permanente terminal–mesa como requisito, sem invalidar aparelhos ativos silenciosamente.
7. **Verificação:** DUnitX para regras/serviços/repositórios, testes de API para PIN inválido,
   tentativas bloqueadas, mesa inativa/ocupada, atendimento existente, concorrência, encerramento,
   troca autorizada, isolamento entre filiais e auditoria; Vitest para estados/tema/navegação;
   build Delphi, `npm test` e `npm run build` em `src/web`; atualizar OpenAPI, roteiro de homologação
   e este handoff.

### Critérios de aceite

- Um tablet registrado para a filial pode ser usado em mesas diferentes sem reconfigurar o terminal.
- Sem PIN válido e código da mesa válido, nenhuma comanda/sessão é aberta.
- O funcionário fica associado à comanda e aparece na consulta administrativa; reenvio não abre
  outra comanda nem duplica auditoria/efeitos.
- O tablet não consegue trocar mesa ou liberar atendimento por conta própria.
- Encerrar/pagar libera a sessão e retorna à tela inicial; falha de rede não simula sucesso nem
  perde a sessão corrente.
- Os testes cobrem tema claro/escuro e os fluxos de erro, e as mudanças preservam a segurança das
  rotas existentes.
