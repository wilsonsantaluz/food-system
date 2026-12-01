# Retomada por fases: PWA de autoatendimento por mesa (Fase 9)

Documento de passagem entre sessões da Fase 9. Uma sessão nova por subfase. Ao terminar,
atualize "Estado", "Testes executados" e "Próxima ação" e faça commit.

**Prompt curto de retomada:**

> Leia `docs/architecture/pwa-phase-handoff.md` e execute a **Fase 9.N** inteira (migração,
> API, Desktop, React, testes, documentação, commit). Não refaça o estudo inicial.

Restrições permanentes (resumo do pedido do responsável, 2026-12-01): tablet Android fixo por
mesa, sem login do consumidor; só o servidor acessa o banco; sem backend Node/BFF; regras só no
Delphi (serviços existentes); dinheiro em centavos; migrações novas, nunca editar publicadas;
sem fila offline de pedidos; Service Worker só com estáticos; NFC-e, TEF e Pix reais fora do
escopo; o tablet não dá desconto, não cancela, não recebe e não fecha comanda.

## Estado

| Fase | Situação | Commit |
|---|---|---|
| 9.0 Reconciliação (matriz abaixo) | feito | "PWA Fase 9.0/9.1" |
| 9.1 Arquitetura React e PWA | feito | "PWA Fase 9.0/9.1" |
| 9.2 Cadastro e pareamento de terminais | **próxima** | |
| 9.3 Cardápio digital real | pendente | |
| 9.4 Carrinho e envio de pedidos | pendente | |
| 9.5 Consumo, conta e solicitações de atendimento | pendente | |
| 9.6 Implantação, HTTPS e rede | pendente | |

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
| PWA do tablet | 9.1 feita | — (9.2) | `/tablet/*` | Vitest + Playwright | não | fases 9.2–9.6 | 9.2 |

Banco real: migrações 013–017 ainda não registradas como aplicadas no build oficial
(`phase-handoff.md`, pendências). O servidor aplica ao iniciar.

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
  sozinha quando o tablet está sem atendimento (hoje: não pareado; na 9.4, também carrinho vazio
  e sem envio pendente), senão aviso "Nova versão" com Atualizar/Depois. Verificação a cada 30 min.
- **9.1** Manifesto: `id`/`start_url`/`scope` `/tablet`, standalone, landscape, ícones 192/512 e
  maskable 512 (fonte `public/icons/icon.svg`, PNG por `node scripts/generate-pwa-icons.mjs`).
- **9.1** Servidor: `StaticFiles` envia `.webmanifest` como `application/manifest+json` e `.json`
  como `application/json` (a tabela MIME do Horse não conhece o primeiro e troca o segundo pelo
  formato do FireDAC). `sw.js` sai com `no-cache` (regra existente para arquivos fora de `assets/`).
- **Para a 9.2 (já refletido no cliente):** todas as rotas do autoatendimento sob `/v1/tablet/`.
  Identidade: `GET /v1/tablet/terminal` → `{terminal_id, name, company{id,name,logo_url},
  establishment{id,name}, table{id,identification,room_name}}`; 401 = não pareado/revogado (o
  React vai para `/tablet/pair`; 404 também, enquanto a rota não existir). Cliente usa
  `credentials: "same-origin"` e nenhum token (`features/terminals/api.ts`). A identidade é
  revalidada a cada 60 s: terminal revogado volta ao pareamento.
- **PWA exige contexto seguro:** fora de `localhost`, Service Worker e instalação só funcionam em
  HTTPS. Em `http://<ip>:8090` o tablet abre o app, mas sem SW/instalação. HTTPS é a 9.6.

## Plano da 9.2 — Terminais e pareamento

1. **Migração 018** (nova; não editar a 017):
   - `table_terminals` (id, establishment_id, table_id FK `dining_tables`, name, active,
     last_seen_at, created_at, updated_at, version); índice único parcial "um ativo por mesa"
     (`COMPUTED BY (IIF(active = 1, table_id, NULL))`).
   - `table_terminal_credentials` (id, terminal_id, secret_hash SHA-256 de 32 bytes aleatórios,
     created_at, revoked_at, revoked_by). Uma ativa por terminal.
   - `table_terminal_pairing_codes` (id, terminal_id, code_hash, expires_at = +10 min, attempts,
     consumed_at, created_by). Código de 8 caracteres de alfabeto sem ambíguos; só o hash.
   - Permissões `terminals.read`/`terminals.write` (escopo filial) + `GrantToInstallationRole`.
   - Atualizar `test-sample-data.py` (última migração 18).
2. **Serviço** `Application.Services.TableTerminals` (padrão Orders): cadastrar, alterar mesa
   (só com `terminals.write`; revoga a credencial), inativar, gerar código (invalida os
   anteriores), revogar; pareamento consome o código em transação (`WITH LOCK`), limite de
   tentativas por código (5) e por IP (reutilizar o limitador do login), auditoria.
3. **API administrativa** `/v1/establishments/{e}/table-terminals` (+ `/{id}/pairing-codes`,
   `/{id}/revoke`). **API do tablet**: `POST /v1/tablet/pair {code}` → `Set-Cookie
   rf_terminal=<segredo>; HttpOnly; Secure; SameSite=Strict; Path=/v1/tablet` (Chrome aceita
   `Secure` em `localhost`); `GET /v1/tablet/terminal` (atualiza `last_seen_at`).
   Middleware de terminal: resolve filial/mesa pelo cookie; nenhuma rota `/v1/tablet` aceita
   `establishment_id`/`table_id` do cliente. Escritas exigem `Origin` da própria origem e o
   cabeçalho `X-RhemAlice-Terminal: 1` (CSRF). Testes: `scripts/test-terminals-api.py`.
4. **Desktop**: aba/área "Terminais" em Salão e Mesas (`TFrame` + `.dfm`, `TRhem*`), com
   cadastrar, mesa, gerar código (mostra o código e a validade), estado/última comunicação,
   revogar, reparear, inativar.
5. **React**: formulário do código em `PairPage` (mutação TanStack Query), erros
   expirado/usado/tentativas, redireciona ao cardápio.
6. **Proxy do Vite**: liberar todos os métodos só em `/v1/tablet/`; nessas rotas não remover o
   cookie e reescrever `Origin` para a origem da API (dev). Admin continua só GET/login/logout.

## Plano resumido 9.3–9.6

- **9.3** `GET /v1/tablet/menu` (fachada sobre `menu-view?channel=salon` da filial do terminal),
  `GET /v1/tablet/products/{id}/options` (sobre `order-options`) e imagens por
  `/v1/tablet/product-images/{id}` (só imagens do cardápio vigente). Cards com foto, categorias,
  busca, estados vazio/erro/indisponível. Sem DataGrid.
- **9.4** Carrinho em memória (Zustand se necessário). `POST /v1/tablet/orders/submissions
  {idempotency_key, attendance_id, items[]}`: uma transação que trava a comanda aberta da mesa
  (aberta pelo funcionário; senão 409 `table_not_open`), revalida preço/disponibilidade/
  complementos com as regras existentes, inclui e envia (impressão por setor). Tabela de
  submissões (terminal, chave, hash do conteúdo, resultado): mesma chave = mesmo resultado;
  conteúdo diferente = 409. Timeout → consultar `GET .../submissions/{key}`.
- **9.5** `GET /v1/tablet/attendance` (itens, totais oficiais, pagos, saldo); migração de
  `service_requests` (waiter|bill|help; pending|acknowledged|resolved|cancelled; uma pendente por
  tipo); lista no Desktop com confirmar/resolver e auditoria. Polling com backoff, pausado em
  segundo plano. `attendance_id` (comanda) em toda escrita: comanda encerrada → 409
  `attendance_closed` → o tablet limpa carrinho/consumo e volta às boas-vindas.
- **9.6** Caddy (HTTPS) → Horse em `127.0.0.1`; CA interna instalada nos tablets ou domínio
  próprio com certificado público e DNS local; firewall; instalação da PWA; fixação de tela e
  modo quiosque Android; atualização do frontend (copiar `dist` para `WebRoot`).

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
- `src/web/src/features/terminals/api.ts` — identidade do terminal.
- `src/web/src/shared/` — `api/client.ts`, `theme/` (tokens, tema MUI, preferência), `hooks/`, `components/`.
- Servidor: `src/delphi/Api/RhemAliceFood.Api.Middlewares.pas` (`StaticFiles`, MIME).

Migrações introduzidas na Fase 9: nenhuma até a 9.1. Endpoints implementados: nenhum até a 9.1.

## Testes executados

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

- Fases 9.2–9.6. Tela VCL de clientes. Homologação NFC-e. Aplicar 013–017 no banco real
  (refazer o build oficial com o app fechado).
- `npm audit` acusa vulnerabilidades em dependências de desenvolvimento transitivas; avaliar sem
  `--force` (pode trocar versões principais).

## Próxima ação

Fase 9.2, seguindo o plano acima, em sessão nova.
