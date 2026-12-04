# Evolução operacional Web — diagnóstico e roadmap

**Fase A — diagnóstico técnico e planejamento.** Concluída em 2026-12-04. As **Fases B, C, D, E
e F** foram aprovadas e implementadas na mesma data; os registros estão nas seções 16 a 20. As
fases G–H dependem de aprovação da fatia anterior.

Referências obrigatórias: [regras operacionais](../standards/web-operational-design-rules.md),
[mockups](../ui-mockups/operational-web.html), [design system](../design-system.md),
[arquitetura](../architecture.md) e [progresso](progress.md).

## 1. Resumo executivo

1. A API já cobre a maior parte da operação de PDV, comandas, caixa, pagamentos, impressão e
   chamados de mesa. O que falta no Web é, sobretudo, **interface e composição**, não um novo
   backend para essas funções.
2. O React atual não é operacional: `/admin` abre uma consulta **somente leitura** de cardápio e
   mapa de mesas; `/tablet` é a PWA de autoatendimento, que já tem pareamento, sessão de mesa,
   carrinho, envio de pedidos, consumo e chamados.
3. **KDS, painel público e rastreio não existem** no domínio nem na API. O estado de produção é
   apenas "pendente/enviado" por item; não há início de preparo, item pronto, entrega parcial,
   estação de produção por item nem linha do tempo operacional. Esta é a maior lacuna de domínio.
4. O contrato em [docs/openapi.json](../openapi.json) está defasado para as rotas operacionais
   (comandas, caixa, impressão, fiscal e chamados não estão descritos), e o proxy de
   desenvolvimento do Vite bloqueia escritas fora de `/v1/tablet/`. Os dois precisam ser corrigidos
   antes dos fluxos de escrita no Web.
5. A identidade visual operacional nova (vermelho/creme/grafite) ainda não está nos tokens: o Web
   usa a paleta provisória verde-azulada. A troca deve ser feita uma única vez nos tokens
   compartilhados, com o tablet verificado na mesma fatia ou na fase própria.
6. O caminho recomendado é incremental, em sete fases (B–H), reutilizando a API existente e
   isolando a nova fatia de produção. Não há necessidade de outro servidor, banco, API paralela,
   biblioteca de UI ou mecanismo de tempo real para começar.

## 2. Método e limites do diagnóstico

Foram inspecionados, por leitura direta:

- rotas e aplicações React em [src/web/src/main.tsx](../../src/web/src/main.tsx),
  [apps/admin](../../src/web/src/apps/admin) e [apps/tablet](../../src/web/src/apps/tablet);
- tokens, tema MUI, cliente HTTP, regras do proxy e configuração PWA em
  [src/web/src/shared](../../src/web/src/shared) e [vite.config.ts](../../src/web/vite.config.ts);
- controladores e serviços de comandas, caixa, impressão, fiscal, clientes, terminais e chamados
  em [src/delphi/Api/Controllers](../../src/delphi/Api/Controllers) e
  [src/delphi/Application/Services](../../src/delphi/Application/Services);
- regras de domínio em [src/delphi/Domain/Rules](../../src/delphi/Domain/Rules), o catálogo
  declarativo de recursos e as migrações publicadas;
- telas Desktop equivalentes (Pedidos, Caixa, Salão, Impressão, Chamados), usadas apenas como
  referência de comportamento já validado;
- suítes Python, DUnitX e Playwright existentes.

Este diagnóstico é de **código e contratos**, sem prova de runtime nova. Onde o comportamento
depende de decisão de produto, ele está marcado como decisão pendente na seção 13.

## 3. Estado no início da Fase A

### 3.1 Rotas e telas Web

| Rota | Hoje | Consequência |
|---|---|---|
| `/` | Redireciona para `/admin` | Não existe entrada operacional própria. |
| `/admin` | Login + seleção de estabelecimento + cardápio e mapa de mesas **somente leitura**; `#laboratorio` abre o laboratório visual | Não atende PDV, pedidos, caixa, KDS, painel nem rastreio. |
| `/tablet/*` | PWA de autoatendimento: pareamento, sessão de mesa, CPF opcional, cardápio, carrinho, envio, consumo, conta e chamados | é a base funcional mais próxima do mockup de tablet. |
| `/pdv` | Não existe | Fase C. |
| `/pedidos` | Não existe | Fase E. |
| `/cozinha` | Não existe | Fase D. |
| `/painel` | Não existe | Fase F. |
| `/acompanhar/:token` | Não existe | Fase F. |

O `main.tsx` carrega apenas os pacotes `AdminApp` e `TabletApp`, ambos com `lazy`. O novo app
operacional deve entrar como um terceiro pacote, sem baixar o tablet nem o laboratório.

### 3.2 O que o `/admin` faz hoje

- Autentica por login/senha, guarda o token apenas em memória e permite trocar o estabelecimento
  quando o usuário tem mais de um.
- Lê o cardápio por canal (`menu-view`) e o mapa físico de ambientes/mesas.
- Exibe fotos do catálogo por URL autenticada.
- Não cria comanda, não envia pedido, não abre caixa, não recebe, não cancela e não altera nada.
- O comentário do próprio arquivo declara que cadastros e gestão continuam no administrativo VCL.

O laboratório (`#laboratorio`) é uma vitrine de componentes, não uma tela de produção. Os
componentes de `components.tsx` (AppShell, Sidebar, TableTile, ProductTile, OrderSummary etc.) são
protótipos visuais e não devem ser promovidos automaticamente a componentes operacionais.

### 3.3 PWA do tablet

Já implementado e coberto por testes:

- pareamento por código de uso único e cookie HttpOnly; o React não vê o segredo do terminal;
- início de atendimento por PIN + código da mesa (a identificação estável do cadastro) e sessão
  temporária para terminal sem mesa fixa;
- CPF opcional, sem persistir o documento no tablet;
- cardápio com categorias, busca, fotos, complementos e regras de opção;
- carrinho em memória, envio idempotente por lote, tratamento de mudança de preço e item recusado;
- consumo, conta e chamados de mesa;
- estados explícitos de carregando, vazio, erro e sem conexão;
- atualização do service worker apenas quando não há atividade crítica.

O carrinho é mantido em memória: sobrevive à navegação interna, não a recarregar a página. A regra
operacional fala em "carrinho persistente"; isso precisa de decisão (seção 13), porque guardar
dados da mesa no armazenamento do tablet tem implicação de privacidade.

### 3.4 API operacional existente

Rotas já registradas no Horse (todas por estabelecimento, com isolamento empresa/filial):

| Módulo | Rotas principais | Permissões | Observações |
|---|---|---|---|
| Comandas | `GET/POST /v1/establishments/{e}/orders`; leitura, itens, cancelamento de item, envio, transferência, fechamento, reabertura, pagamento, cancelamento, detalhes, divisão, estágio de entrega | `orders.read`, `orders.write`, `orders.cancel_item`, `orders.close`, `orders.reopen`, `payments.write` | Lista sem itens (busca detalhada por id). Status `open`, `closing`, `paid`, `cancelled`. |
| Opções do produto | `GET .../order-options/{product_id}` | `orders.read` | Retorna grupos, quantidades e adicionais/inclusos. |
| Caixa | `GET/POST .../cash-sessions`; `current`; leitura; movimentos; fechamento | `cash.operate`, `cash.manage` | Um caixa aberto por operador/filial. Esperado por forma em tempo real; contado/diferença após fechar. |
| Pagamentos | `POST .../orders/{id}/payments` | `payments.write` | Exige caixa aberto, forma ativa e `idempotency_key`; fiado exige cliente; quitação dispara NFC-e quando ativada. |
| Chamados | `GET /v1/establishments/{e}/service-requests[?status=open|all]`; `acknowledge`; `resolve` | `service_requests.read`, `service_requests.write` | Criados pelo tablet; ciclo aberto → confirmado → resolvido. |
| Impressão | `GET .../print-jobs`; resultado; reimpressão; `POST .../orders/{id}/print` | `print_jobs.read`, `print_jobs.write` | A comanda de produção é gerada no envio, agrupada por setor (produção-sectors/sector-categories). |
| Fiscal | Rotas de NFC-e, retransmissão, cancelamento e inutilização | `fiscal.read`, `fiscal.emit`, `fiscal.cancel` | Emissão após quitação; falha fiscal não desfaz pagamento. |
| Catálogo/cardápio | `menu-view`, produtos, imagens, recursos declarativos | `menus.read`, `catalog.read` etc. | `menu-view` exige `menus.read`; imagens usam URL autenticada. |
| Clientes | Busca e cadastro declarativo; extrato de conta-corrente; recibos | `customers.read`, `customers.write`, `payments.write` | Necessário apenas para fiado/recebimento de conta. |
| Terminais | Pareamento, sessão, cardápio, submissões, chamados do tablet | credencial do terminal + permissões de operação | Não é o canal do funcionário Web. |

**Não existe** rota de produção/KDS, de painel público ou de rastreio por token.

### 3.5 Estados de domínio hoje

- **Comanda:** `open` → `closing` → `paid`; `cancelled` como desvio. Há histórico de estágio
  apenas para retirada/entrega (`orders.stages`).
- **Item:** `pending`, `sent`, `cancelled`. Não há `preparing`, `ready` nem `delivered`.
- **Caixa:** `open`/`closed`, com movimentos de suprimento, sangria, pagamento e troco.
- **Chamado:** `open`, `acknowledged`, `resolved`, `cancelled`.
- **Impressão:** `pending`, `printed`, `failed`; reimpressão marcada.
- **Fiscal:** documento com situação própria; não substitui o estado operacional.

A linha do tempo que o mockup de rastreio mostra (registrado, enviado à cozinha, preparo iniciado,
pronto, entregue) **não pode ser derivada com segurança** dos dados atuais. O envio existe
(`sent_at`), o pagamento e o fechamento têm horários, mas início de preparo, prontidão e entrega
por item não existem.

### 3.6 Contratos e testes

- `docs/openapi.json` não descrevia as rotas de comandas, caixa, impressão, fiscal e chamados no
  início da Fase A. O contrato foi atualizado na Fase B (seção 16) e o teste
  `scripts/test-contracts.py` agora exige as operações essenciais.
- O proxy do Vite (`src/shared/api/proxyRules.ts`) só permite `GET`, login/logout e qualquer
  método em `/v1/tablet/`. Em desenvolvimento e Playwright, PDV/caixa/KDS seriam bloqueados por
  `405 method_not_allowed_in_web_client`. Em produção o React é servido pelo próprio Horse, sem
  esse proxy, mas o gate de desenvolvimento precisa ser atualizado com escopo explícito.
- Suítes existentes relevantes: `test-orders-api.py`, `test-cash-api.py`, `test-printing-api.py`,
  `test-tablet-session-api.py`, `test-tablet-orders-api.py`, `test-tablet-attendance-api.py`,
  `test-delivery-api.py`, `test-split-api.py`, `test-customers-api.py`, `test-security-api.py`,
  `test-web-e2e.py`, além de Vitest e Playwright do tablet.
- O perfil **Full** do `validate.py` continua experimental; a referência de validação completa
  segue sendo os scripts anteriores. A validação deve ser proporcional ao risco (seção 11).

### 3.7 Desktop como referência

O Desktop já implementa salão, pedidos, caixa, pagamento, impressão e chamados. Ele permanece o
**back office administrativo** e não deve ser alterado apenas para acompanhar a identidade Web.
As telas VCL servem como referência de regras já exercitadas, especialmente:

- Pedidos: abrir, adicionar item com opções, enviar, imprimir pré-conta/comprovante, dividir,
  receber, fechar, reabrir, cancelar e transferir.
- Caixa: abrir, consultar o próprio caixa, sangria/suprimento e fechar com contagem por forma.
- Salão: mapa de mesas, comandas por mesa, chamados e início de atendimento pelo tablet.
- Impressão: fila, resultado, reimpressão e comanda de produção por setor.

## 4. Confronto entre mockups e implementação atual

| Mockup | Necessidade | Hoje | Reutilizável | Lacuna principal | Fase |
|---|---|---|---|---|---|
| **PDV** | Catálogo pesquisável e categorias, comanda fixa, total, receber, dividir, enviar | Cardápio somente leitura | `menu-view`, `order-options`, comandas, pagamentos, caixa, formas de pagamento | UI de venda, abertura de caixa, carrinho, pagamento, tratamento de fiscal/erro | C |
| **Salão** | Cards de mesa com ocupação, tempo e pendências; detalhe com itens e entrega parcial | Mapa físico sem ocupação | Mesas, comandas abertas, chamados, itens, fechamento | Ocupação derivada, painel de comanda, entrega parcial (depende de produção) | E |
| **Tablet** | Fotos grandes, categorias, complementos, carrinho persistente, consumo, confirmação | Implementado em grande parte | Toda a PWA atual | Identidade visual nova, persistência do carrinho, revisão de fotos/estados | G |
| **KDS** | Cards por pedido/estação, colunas aguardando/em preparo/pronto, tempo, ações por item, sem valores | Inexistente | Setores de produção, categorias, comanda de produção, itens enviados | Estado de produção por item, eventos, API, tela e polling | D |
| **Painel público** | Tela cheia, preparação/prontos, números grandes, sem nomes/mesas/valores | Inexistente | Números de pedido/senha e estado de produção (após D) | Projeção pública segura e credencial de exibição | F |
| **Rastreio** | Linha do tempo com horário do servidor, ator, item, transição e motivo | Inexistente como API pública; auditoria interna não é linha do tempo de pedido | Auditoria, eventos de produção, pagamentos, estágios | Modelo de eventos/projeção e token de acompanhamento | F |

### 4.1 PDV

O mockup exige uma venda rápida de balcão. A API suporta abrir comanda `counter`, adicionar itens
com opções, enviar à produção, dividir e receber. O bloqueio real é de produto: o pagamento exige
um caixa aberto do operador. Portanto o PDV precisa de uma porta de entrada de caixa (abrir,
suprimento/sangria, fechar) antes de "Receber", e não apenas de uma tela de catálogo.

O catálogo do PDV deve usar `menu-view?channel=salon` (o canal `counter` existe na comanda, não no
cardápio) ou uma projeção própria se o salão tiver itens que não devem aparecer no balcão. Essa
escolha é de produto e está na seção 13.

### 4.2 Salão

O salão precisa correlacionar mesas com comandas abertas. A lista de comandas não aceita filtro por
mesa nem múltiplos status; hoje seria necessário buscar `open` e `closing` e cruzar com as mesas no
cliente. Para um salão pequeno isso funciona, mas a lista cresce ao longo do dia. A fase E deve
decidir entre dois GETs e uma extensão compatível do filtro (`status=active` ou lista separada por
vírgula, `table_id`, `updated_since`).

Chamados de mesa já existem e são a base das "pendências" do card. Entrega parcial e "confirmar
entrega" dependem do modelo de produção da fase D; por isso a fase E vem depois.

### 4.3 KDS

Não é apenas uma tela: é um novo recorte de domínio. O modelo atual diz que o item foi enviado,
mas não que a cozinha começou, terminou ou entregou. A impressão de produção também não serve como
fonte de estado: um trabalho `printed` não significa que o prato está pronto, e a reimpressão
distorce a leitura.

O desenho recomendado mantém o **status de cobrança do item intacto** (`pending`, `sent`,
`cancelled`) e cria um estado de produção separado, com eventos. Assim, cancelamento, pagamento,
split e fiscal não são reabertos, e o KDS não interfere na conta.

### 4.4 Painel público e rastreio

Ambos são projeções de leitura. O painel não pode mostrar mesa, nome, telefone, CPF, endereço,
valores ou itens pagos. O rastreio público também não pode expor o cliente. A auditoria interna
(`audit_events`) tem ator, ação, horário e recurso, mas não tem o "motivo" nem uma semântica de
transição adequada para montar a linha do tempo; além disso, expor auditoria bruta seria um risco
de privacidade. O caminho correto é uma projeção específica de eventos operacionais.

## 5. O que pode ser reutilizado

- **API e regras:** comandas, itens, opções, pagamentos, caixa, chamados, impressão, fiscal,
  clientes, catálogo e isolamento por empresa/filial. Nenhuma dessas regras deve ser duplicada no
  React.
- **Autenticação:** login, contextos, permissões e token em memória já existem em
  `shared/api/client.ts`. O Web operacional deve usar o mesmo mecanismo, com um `AuthProvider`
  compartilhado e guarda por permissão.
- **Tema:** preferência claro/escuro, `data-theme`, `createAppTheme`, `useThemePreference` e a
  escala de toque de 48/56px.
- **Utilitários:** `formatCents`, `ApiError`, `friendlyError`, `groupTablesByRoom`, os estados de
  carregamento/erro e os padrões de polling do tablet.
- **Tablet:** componentes de foto, opções, carrinho e estados podem ser extraídos para
  `features/` compartilhadas, desde que não acoplem o cookie do terminal ao funcionário.
- **Desktop:** comportamento e validações já homologadas, sem copiar VCL para o Web.

## 6. Lacunas técnicas

### 6.1 Domínio e API

1. Estado de produção por item e por estação, com eventos e entrega parcial.
2. Projeção segura para painel público e rastreio.
3. Token de acompanhamento por pedido (ou outro mecanismo equivalente) para não permitir
   enumeração de pedidos.
4. Filtros de comandas para o salão (`active`, `table_id`, `updated_since`) e, se necessário,
   paginação.
5. Endpoint de linha do tempo interna do pedido.
6. Permissões novas para produção, painel e acompanhamento.
7. Migração incremental e imutável para os novos dados, com retrocompatibilidade.

### 6.2 Contratos

1. `docs/openapi.json` precisa descrever as rotas operacionais existentes e as novas, com
   `x-permission`, segurança, ETag/If-Match, códigos de erro e projeções.
2. `test-contracts.py` precisa passar a exigir a presença das operações operacionais essenciais,
   não apenas o núcleo.
3. O contrato deve separar o que é público (painel/rastreio) do que exige sessão de funcionário.

### 6.3 Segurança e permissões

1. O proxy de desenvolvimento bloqueia escritas fora do tablet; a liberação deve ser por prefixo
   operacional e método, com teste que continue negando cadastros administrativos.
2. Toda decisão de permissão continua no servidor; o React apenas esconde o que o usuário não pode
   fazer. Nenhum endpoint novo pode confiar em `establishment_id` enviado pelo cliente sem o
   escopo do token.
3. Painel/rastreio não podem reutilizar o token de um funcionário em uma TV ou link público sem
   decisão explícita de credencial e expiração.
4. A PWA do tablet não deve ganhar escrita offline; o Web operacional também não deve enfileirar
   escritas offline. A regra é mostrar "desconectado" e preservar a última leitura sinalizada.
5. Dados pessoais (CPF, telefone, endereço) não entram em projeções públicas nem em logs de tela.

### 6.4 Interface

1. Paleta provisória divergente da nova identidade operacional.
2. Componentes de produção inexistentes: shell operacional, cartão de produto, painel de comanda,
   pagamento, cartão de mesa, coluna de KDS, linha do tempo.
3. O laboratório não deve ser confundido com tela operacional.
4. Estados de carregando/vazio/erro/desconectado e "última leitura desatualizada" precisam ser
   padronizados em um componente único.
5. O layout de 390px não pode ter overflow horizontal; PDV e salão precisam alternar entre
   catálogo e comanda sem perder o resumo.

### 6.5 Operação e desempenho

1. Polling precisa ser explícito e limitado: KDS e painel atualizam com frequência; telas ocultas
   não atualizam; falhas marcam a leitura como desatualizada.
2. Não há mecanismo de tempo real. Para o volume de um restaurante, polling com intervalo curto é
   suficiente para a primeira entrega; SSE/WebSocket só devem ser considerados com medição.
3. Índices para consultas por status, estabelecimento, setor e atualização.
4. A TV do painel e o KDS podem ficar horas abertos: sessão, renovação, reconexão e memória
   precisam ser testadas nesse cenário.

## 7. Arquitetura Web proposta

### 7.1 Rotas e guardas

| Rota | Módulo | Permissão mínima | Observação |
|---|---|---|---|
| `/pdv` | Venda rápida | `orders.read` + `orders.write` + `payments.write` + `cash.operate` + `menus.read` | Sem caixa aberto, oferece abrir caixa; sem permissão, mostra bloqueio explicativo. |
| `/pedidos` | Comandas e salão | `orders.read` | Abas **Salão** e **Comandas**; ações condicionadas por permissão. |
| `/cozinha` | KDS | `production.read` (+ `production.write` para agir) | Sem valores financeiros; filtro por estação. |
| `/painel` | Exibição pública | credencial de exibição a definir | Sem nomes, mesas, valores ou dados pessoais. |
| `/acompanhar/:token` | Rastreio | token do pedido | Projeção pública; não usa sessão de funcionário. |
| `/tablet/*` | Autoatendimento | credencial do terminal | Preservar o fluxo atual. |
| `/admin` | Laboratório/legado | sessão | Não é o novo operacional; pode virar redirecionamento quando o operacional estiver homologado. |

A raiz `/` pode continuar indo para `/admin` até a homologação. O acesso operacional será por URL
direta, como já ocorre com o tablet.

### 7.2 Estrutura de código

Criar `src/web/src/apps/operations/` como pacote separado e `features/` tipadas por domínio:

```text
apps/operations/
  index.tsx            # providers, tema, roteador
  routes.tsx           # /pdv, /pedidos, /cozinha, /painel, /acompanhar
  shell/               # cabeçalho 64px, operador, estabelecimento, conexão, tema
  pdv/
  orders/
  production/
  display/
  tracking/
features/
  auth/                # sessão, contextos, guarda por permissão
  orders/              # contratos, mutações, ETag, idempotência
  cash/
  production/          # board, transições, polling
  serviceRequests/
  display/
  catalog/             # menu-view e imagens com token
```

Regras:

- Nenhum acesso direto ao banco; tudo pela API.
- Nenhuma regra de negócio no componente. Totais, transições e permissões vêm do servidor; o
  cliente apenas compõe e valida o que já foi decidido.
- Um único `ThemeProvider` por app; não duplicar provider nem criar um segundo sistema de tema.
- `QueryClient` em memória para dados operacionais; nada de dados de mesa/cliente em
  `localStorage`.
- Token em memória. Recarregar a página exige novo login; isso é aceitável para esta fase e evita
  persistir credencial em dispositivo compartilhado.

### 7.3 Componentes compartilhados propostos

Reaproveitar o que existe e criar somente o necessário:

- `OperationalShell`: cabeçalho compacto, módulo, estabelecimento, operador, conexão e tema.
- `AuthGate` / `RequirePermission`: bloqueio e mensagem por permissão.
- `ConnectionBanner`: conectado, reconectando, desconectado, última leitura.
- `StateView`: carregando, vazio, erro e desatualizado em um só lugar.
- `MoneyText`: centavos inteiros na API, formatação pt-BR só na exibição.
- `StatusBadge`: texto + ícone + cor semântica, nunca só cor.
- `ProductCard` / `ProductGrid`: foto 4:3, fallback local, preço e ação.
- `OrderPanel`: comanda, linhas, totais, envio, divisão e recebimento.
- `PaymentDialog`: forma, valor, troco, referência, fiado, confirmação e erro.
- `TableCard`: identificação, ambiente, ocupação, tempo e pendências.
- `ProductionColumn` / `ProductionTicket`: KDS sem valores.
- `Timeline`: eventos com horário do servidor, ator/role, item, transição e motivo.
- `ConfirmAction`: confirmação para cancelar, entregar, fechar e pagar.

Os componentes de laboratório em `apps/admin/components.tsx` não devem ser reutilizados sem
revisão: são estáticos e não têm estados reais.

### 7.4 Tema e tokens

A referência [web-operational-design-rules.md](../standards/web-operational-design-rules.md)
prevalece sobre a paleta provisória do [design-system.md](../design-system.md):

- claro: marca `#B91C1C`, fundo `#FAF7F2`, superfície `#FFFFFF`, texto `#292524`, borda `#E7E5E4`;
- escuro: fundo `#171412`, superfície `#292524`, texto `#FAFAF9`, marca `#F87171`;
- estados: aguardando `#64748B`, preparação `#B45309`, pronto `#15803D`, entregue `#1D4ED8`,
  cancelado `#BE123C`, fechamento `#7C3AED`;
- 48px mínimos, foco visível, contraste WCAG 2.2 AA, fonte `system-ui`, sem CDN.

A troca deve ocorrer em `shared/theme/tokens.ts`, `muiTheme.ts` e nas variáveis CSS do app, com
teste de paridade. O tablet usa o mesmo tema MUI; a fase G confere o impacto visual e funcional.
Não criar uma segunda paleta só para o operacional, salvo se a fase B demonstrar regressão no
tablet e o responsável aprovar uma transição temporária.

### 7.5 Dados, polling e falhas

- React Query com `staleTime` curto e `refetchOnWindowFocus`.
- PDV: carregamento sob demanda; sem polling do catálogo.
- Salão/comandas: polling de 10–15 s; atualização ao focar.
- KDS: polling de 5 s por estação; pausa quando a aba está oculta; indicador de atraso.
- Painel: polling de 5–10 s; tela cheia e reconexão automática.
- Rastreio: polling de 10–15 s; não recarrega a página.
- Falha de rede não limpa a última leitura: mostra "desatualizado desde HH:MM".
- Escrita só é confirmada após resposta persistida; erro mostra o código amigável e permite tentar
  de novo com a mesma chave de idempotência quando aplicável.
- Conflito de versão (`412`/`409`) recarrega o registro e explica que outra pessoa alterou.

### 7.6 Permissões na UI

O `GET /v1/me/contexts` já devolve `permissions`. A UI deve:

- esconder módulos e ações sem permissão;
- ainda assim, tratar `403 permission_denied` do servidor;
- nunca calcular permissão apenas pelo nome do perfil;
- considerar o escopo da filial selecionada.

Permissões existentes relevantes: `orders.read`, `orders.write`, `orders.cancel_item`,
`orders.close`, `orders.reopen`, `payments.write`, `cash.operate`, `cash.manage`,
`service_requests.read`, `service_requests.write`, `menus.read`, `catalog.read`, `customers.read`,
`print_jobs.read`, `print_jobs.write`.

Novas (proposta): `production.read`, `production.write`, `production.manage` (para cancelar ou
alterar configuração) e uma permissão/credencial específica de exibição pública. A decisão de
reutilizar `production.read` para o painel ou criar `display.read` está na seção 13.

## 8. Alterações de domínio e API propostas

### 8.1 Produção/KDS — novo recorte

**Não alterar o status de cobrança do item.** Criar uma entidade de produção separada:

`production_items` (nome sujeito à revisão do módulo):

- `id`, `company_id`, `establishment_id`, `order_id`, `order_item_id` (único por item principal);
- `production_sector_id` (snapshot do setor no momento do envio; pode ser nulo);
- `status` (`waiting`, `preparing`, `ready`, `delivered`, `cancelled`);
- `sent_at`, `started_at`, `ready_at`, `delivered_at`, `cancelled_at`;
- `cancel_reason`;
- `version` para concorrência otimista;
- `created_by`/`updated_by` quando houver ator humano.

`production_events`:

- `id`, `production_item_id`, `order_id`, `status`, `actor_id` (nulo para tablet/automação),
  `actor_role`, `occurred_at` (hora do servidor), `reason`, `metadata` mínima.

Regras:

- Só itens principais (`kind = product`) entram em produção; adicionais e inclusos acompanham o
  item principal.
- A criação ocorre na mesma transação do envio da comanda/submissão do tablet, ao lado da fila de
  impressão. Reenvio não duplica produção.
- O setor é resolvido pelo mapeamento categoria → setor no momento do envio e gravado no item.
  Mudanças posteriores de categoria não reescrevem o histórico.
- Sem setor configurado, o item entra em "Sem setor" e permanece visível; não desaparece.
- Transições permitidas: `waiting → preparing → ready → delivered`; `waiting/preparing → cancelled`
  somente com permissão e motivo. A cozinha pode solicitar o cancelamento; a efetivação comercial
  exige gerente/operador autorizado. O histórico de preparo é preservado, o item não é excluído e
  o registro guarda responsável, horário, terminal, motivo e estado anterior. Impactos
  financeiros, fiscais, de estoque e desperdício entram na análise da Fase D (decisão 13.1).
- `version`/`If-Match` em toda ação; concorrência retorna `409`/`412` e recarrega.
- KDS não recebe valores, pagamentos, CPF ou endereço.

Rotas propostas:

```text
GET  /v1/establishments/{e}/production/board?station=&status=
GET  /v1/establishments/{e}/production/items/{id}
POST /v1/establishments/{e}/production/items/{id}/start      (If-Match)
POST /v1/establishments/{e}/production/items/{id}/ready      (If-Match)
POST /v1/establishments/{e}/production/items/{id}/deliver    (If-Match)
POST /v1/establishments/{e}/production/items/{id}/cancel     (If-Match) {reason}
GET  /v1/establishments/{e}/orders/{id}/timeline             (funcionário)
```

O painel de produção pode ser uma projeção enxuta da mesma consulta, com apenas número/senha,
estado, estação e tempo. Não criar uma segunda tabela de estado para o painel.

### 8.2 Comandas

Extensões compatíveis, sem alterar as rotas existentes:

- filtro de status ativo (`open` + `closing`), lista separada por vírgula ou `status=active`;
- filtro por `table_id`;
- `updated_since` ou `version` para polling incremental;
- projeção de resumo por mesa (comanda aberta, total, tempo, pendências) se o custo no cliente
  ficar alto.

Nenhum campo existente muda de significado. A lista continua sem itens; o detalhe continua sob
demanda.

### 8.3 Painel público

Projeção somente leitura:

```text
GET /v1/display/{display_token}/board
```

Retorno mínimo: `updated_at`, listas `preparing` e `ready` com `call_number`/`order_number` e
`status`, sem mesa, nome, telefone, valores, itens ou identificadores internos.

A credencial de exibição deve ser gerada no administrativo/estabelecimento, armazenada como hash,
revogável e com escopo de filial. Se o responsável preferir não criar esse conceito agora, a
alternativa é um usuário de serviço com `production.read` e sessão de longa duração — mas isso é
menos seguro para uma TV compartilhada. Decisão 13.2.

### 8.4 Rastreio

Token opaco por pedido, gerado na abertura (ou no primeiro envio) para os canais que terão link
público, armazenado como hash e nunca listado. Rota pública:

```text
GET /v1/tracking/{token}
```

Retorno: número/senha, canal genérico, estado atual, linha do tempo pública (horário do servidor,
transição, item resumido, motivo quando aplicável) e, se o negócio quiser, valor pendente — nunca
CPF, telefone, endereço, mesa privada ou nome do cliente.

A linha do tempo pública deve ser montada a partir de eventos operacionais (produção, envio,
pagamento, fechamento), não da auditoria bruta. O ator público aparece como papel ("cozinha",
"atendimento"), não como nome do funcionário.

### 8.5 Contratos e OpenAPI

- Descrever todas as rotas operacionais existentes e novas, com `security`, `x-permission`,
  `If-Match` onde há versão, códigos `401/403/404/409/412/422` e projeções separadas.
- Marcar claramente o que é público e o que exige sessão.
- Atualizar `test-contracts.py` para falhar se as operações operacionais essenciais sumirem.
- O contrato não deve copiar detalhes internos de tabela; descreve o recurso e o comportamento.

### 8.6 Migrações e dados

- Migrações novas (a partir da próxima disponível), incrementais e imutáveis; nenhuma migração
  publicada será editada.
- Backfill de itens já enviados: criar `production_items` para itens `sent` de comandas abertas,
  com estado `waiting` e setor resolvido quando possível; nunca apagar histórico.
- Nada de limpar ou recriar o banco de demonstração; testes usam diretórios temporários.
- Não migrar dados pessoais para projeções públicas.

### 8.7 O que não muda

- Status de cobrança do item, regras de taxa, desconto, divisão, pagamento, fiado, fiscal e
  impressão.
- Isolamento empresa/filial, RBAC, auditoria, locks e concorrência otimista.
- Desktop VCL e seus fluxos administrativos.
- Autenticação e armazenamento de token em memória.

## 9. Roadmap por fases

### Fase B — Fundação operacional e contratos

**Objetivo:** preparar o terreno sem entregar fluxo comercial incompleto.

Entregáveis:

- `apps/operations` com roteador, shell, autenticação, seleção de estabelecimento, tema e guarda
  por permissão;
- rotas `/pdv`, `/pedidos`, `/cozinha`, `/painel`, `/acompanhar/:token` como esqueletos com estado
  "em preparação" ou tela de acesso;
- tokens da identidade operacional em `tokens.ts`/`muiTheme.ts`/CSS, com teste de contraste e
  paridade;
- `features/auth`, `StateView`, `ConnectionBanner`, `MoneyText`, `StatusBadge` e componentes de
  layout;
- atualização do proxy de desenvolvimento para as rotas operacionais, com teste que continua
  negando cadastros administrativos;
- atualização do OpenAPI para as rotas operacionais **existentes** (comandas, caixa, pagamentos,
  chamados, impressão, fiscal, catálogo/menu);
- `test-contracts.py` exigindo essas operações.

Saída: navegação e login funcionam; nenhuma venda é possível ainda; `npm test`, `npm run build`,
`test-contracts.py` e `test-web-e2e.py` passam.

### Fase C — PDV e caixa

**Objetivo:** venda de balcão completa com caixa.

Entregáveis:

- abrir caixa, consultar o caixa atual, suprimento/sangria e fechamento com contagem por forma;
- catálogo pesquisável por categoria, fotos e preço;
- abertura de comanda `counter`, inclusão de itens com opções, observação e quantidade;
- comanda fixa, remoção/cancelamento de item pendente, envio à produção, divisão e recebimento;
- formas de pagamento ativas, troco, referência, fiado (com busca de cliente quando o perfil
  permitir), confirmação e proteção contra duplo envio;
- status fiscal visível após a quitação, sem tratar falha fiscal como falha de pagamento;
- atalhos de teclado documentados e foco de busca.

Contratos: reutilizar as rotas atuais; nenhuma migração de domínio nova é necessária, exceto
ajustes de consulta aprovados. A fase deve evitar duplicar regras de pagamento no cliente.

Saída: um operador abre o caixa, vende, envia, recebe e fecha; testes de API de comandas/caixa,
Vitest e Playwright do PDV passam.

### Fase D — Produção e KDS — implementada e validada em 2026-12-04

**Objetivo:** transformar o envio em acompanhamento de preparo.

Entregáveis:

- migração de produção, eventos e permissões;
- criação automática de itens de produção no envio da comanda e na submissão do tablet;
- endpoints de quadro e transições;
- KDS com colunas Aguardando / Em preparo / Pronto, filtro por estação, tempo decorrido,
  quantidades, observações e ações por item;
- "Sem setor" visível; limites de atraso configuráveis (decisão 13.4);
- polling, reconexão, pausa em aba oculta e estado desatualizado;
- sem valores financeiros;
- testes DUnitX das transições e API; regressão de impressão para garantir que a comanda de
  produção continua sendo gerada.

Saída: pedidos enviados aparecem no KDS, progridem por ação humana e permanecem consistentes após
recarregar; impressão não regride.

### Fase E — Pedidos e salão — implementada e validada em 2026-12-04

**Objetivo:** operação de mesas e comandas no Web.

Entregáveis:

- `/pedidos` com dashboard de mesas, fila de entregas e central de chamados;
- cards de mesa com ocupação, tempo, comanda, itens prontos, chamados, conta e pendência
  comercial, com filtros por ambiente/ocupação/pendências;
- detalhe do atendimento com abas Itens, Histórico, Chamados e Consumo;
- abrir atendimento, adicionar produtos/complementos, alterar quantidade transacional e enviar à
  produção; acompanhar produção, entregar total/parcial e solicitar fechamento conforme permissão;
- regularização comercial de produção cancelada (cancelar item ou manter cobrança com
  justificativa autorizada);
- timeline interna somente leitura, com filtros por item/tipo e valores apenas para perfis
  financeiros;
- chamados: assumir e concluir usando a infraestrutura existente;
- layout de celular/tablet, sem tabelas administrativas.

Saída: garçom conduz a mesa pelo Web, o KDS recebe os mesmos pedidos e a entrega/pendência
comercial ficam consistentes; testes de API, Vitest e Playwright do salão passam.

### Fase F — Painel público e rastreio — implementada e validada em 2026-12-04

**Objetivo:** acompanhamento pelo cliente e exibição na TV.

Entregáveis:

- terminal display com código de pareamento, cookie HttpOnly, revogação e renovação;
- projeção pública do painel (`/painel`) em modos retirada/acompanhamento, sem dados pessoais;
- token opaco por pedido e rota `/rastreio` com troca por cookie e remoção do fragmento;
- timeline pública simplificada, sem ator, terminal, motivos ou valores;
- configuração por filial (canais, tema, tempos, áudio, mensagem) e painel sem CRUD;
- estados de reconexão, credencial revogada, token inválido, expirado e cancelado;
- testes de privacidade, enumeração e isolamento entre estabelecimentos.

Saída: painel e rastreio funcionam sem sessão de funcionário e sem expor mesa, nome, telefone,
CPF, endereço ou valores indevidos.

### Fase G — Alinhamento do tablet

**Objetivo:** manter a PWA coerente com a nova identidade e com o consumo do salão.

Entregáveis:

- aplicar a identidade operacional ao tablet, revisar fotos/categorias/estados;
- decidir e, se aprovado, persistir o carrinho com segurança (sem dados pessoais);
- revisar chamados, conta e consumo com o novo modelo de produção;
- garantir que o pareamento, a sessão e o cookie continuam intactos;
- Playwright do tablet em 390/768 e nos dois temas.

Saída: tablet sem regressão funcional e visualmente coerente.

### Fase H — Homologação e fechamento

**Objetivo:** fechar a evolução com evidência, não com impressão.

Entregáveis:

- gate visual Playwright em 390/768/1024/1440/1920, claro/escuro, painel em 1920;
- teclado, foco, toque, contraste, estados vazios/erro/desconexão e ausência de overflow;
- revisão de desempenho do polling com abas ocultas e múltiplas telas;
- documentação atualizada (contratos, permissões, operação, troubleshooting);
- validação Full somente ao encerrar a fase e com aprovação; registrar que o runner Full ainda é
  experimental e usar os scripts de referência quando necessário;
- nenhuma publicação de release sem pedido explícito.

Saída: fase homologada tecnicamente e visualmente, com pendências declaradas.

## 10. Critérios de aceite

### Globais

1. Nenhuma funcionalidade comercial sem resposta persistida do servidor; sem sucesso otimista.
2. Permissões decididas no servidor; a UI esconde ações, mas não é a autoridade.
3. Isolamento empresa/filial preservado em todas as consultas e ações.
4. Dinheiro em centavos inteiros; formatação apenas na exibição.
5. Concorrência: `If-Match`/versão onde existe; `409`/`412` explicado e recuperável.
6. Estados carregando/vazio/erro/desconectado/desatualizado visíveis em texto.
7. Nenhum overflow horizontal em 390px; alvos de 48px; foco visível; contraste AA.
8. Nenhum dado pessoal em painel/rastreio; nenhum valor financeiro no KDS.
9. Nenhuma nova dependência comercial; MUI, React Query e ícones já existentes bastam.
10. Build, Vitest, Playwright e suítes API aplicáveis passam; contrato atualizado.
11. Desktop não é alterado por motivo visual do Web.
12. Não há escrita offline nem fila local de operações.

### PDV

- Abrir caixa só com valor válido; caixa atual recuperado após recarregar a tela (novo login).
- Venda de balcão cria comanda, adiciona itens com opções e envia somente após confirmação.
- Total, troco e saldo batem com a API; pagamento duplicado não é aceito.
- Fechamento de caixa mostra esperado por forma e contado; diferença só após fechar.
- Falha fiscal aparece como pendência fiscal, não como venda não realizada.

### Salão/pedidos

- Card de mesa reflete comanda aberta, tempo e pendências em até um ciclo de polling.
- Abrir, transferir, fechar, reabrir, cancelar e dividir respeitam permissões e versão.
- Entrega parcial é registrada por item e refletida no card e na timeline.
- Chamado confirmado/resolvido desaparece da lista aberta e permanece no histórico.

### KDS

- Item enviado aparece na coluna Aguardando da estação correta.
- Iniciar, marcar pronto, entregar e cancelar são ações explícitas com concorrência.
- Tempo decorrido usa horário do servidor, não o relógio do navegador.
- "Sem setor" não desaparece; atraso tem texto + ícone, não só cor.
- Nenhum valor financeiro ou dado pessoal é exibido.
- Após queda de rede, a tela mostra leitura desatualizada e reconecta sem duplicar ações.

### Painel/rastreio

- Painel não mostra mesa, nome, telefone, CPF, endereço, valores ou itens pagos.
- Token inválido/expirado não revela a existência de pedido.
- Timeline usa horário do servidor e distingue produção, atendimento e pagamento.
- Não há estados inventados; só transições existentes no domínio.

## 11. Validação por risco

| Fase | Validação mínima | Quando ampliar |
|---|---|---|
| B | `npm test`, `npm run build`, `test-contracts.py`, `test-web-e2e.py` | Regression se o tema compartilhado alterar o tablet. |
| C | `test-orders-api.py`, `test-cash-api.py`, Vitest, Playwright PDV | Regression em impressão/fiscal se o envio for tocado. |
| D | DUnitX de produção, `test-production-api.py` (novo), `test-printing-api.py`, Vitest, Playwright KDS | Regression em comandas/tablet porque o envio muda. |
| E | `test-orders-api.py`, `test-tablet-attendance-api.py`, chamados, Vitest, Playwright salão | Regression em comandas e produção. |
| F | Testes de privacidade/token, `test-security-api.py`, Vitest, Playwright painel/rastreio | Regression se reutilizar consultas de produção. |
| G | Suítes tablet, Vitest, Playwright tablet, capturas claro/escuro | Regression de comandas se o carrinho mudar. |
| H | Gate visual completo, Playwright, build, suítes aplicáveis | Full apenas no encerramento e com aprovação. |

Não executar o perfil Full a cada correção. O runner Full ainda não foi homologado ponta a ponta;
uma execução Full não é atestado da fase enquanto as falhas conhecidas não forem investigadas.

## 12. Riscos e mitigações

| Risco | Impacto | Mitigação |
|---|---|---|
| KDS tratado como tela sobre `print_jobs` | Estado incorreto, reimpressão distorce | Entidade de produção própria, eventos e transições explícitas. |
| Cancelamento após envio | Regra atual recusa cancelar item enviado | Decisão 13.1; não afrouxar a regra sem aprovação. |
| Painel/rastreio expõem dados | Privacidade e segurança | Projeções mínimas, token opaco, testes de enumeração. |
| Polling excessivo | Carga e bateria | Intervalos por tela, pausa em aba oculta, índice e carga incremental. |
| Conflito entre garçons | Ações perdidas ou duplicadas | Versão/If-Match, 409 explicado, recarga. |
| Duas identidades visuais | Retrabalho e inconsistência | Troca única de tokens na fase B; tablet verificado na G. |
| Proxy de dev continua bloqueando | Playwright e desenvolvimento param | Allowlist por prefixo operacional com teste. |
| OpenAPI defasado | Contrato não confiável | Fase B descreve o existente; cada fase acrescenta o novo. |
| Fiado/fiscal mal comunicados | Operador acha que vendeu e não vendeu | Estados explícitos, mensagens do servidor, sem sucesso otimista. |
| Tablet e PDV divergem no cardápio | Preço ou item diferente | Mesma `menu-view`/preços do servidor; nunca preço local. |
| Identificação duplicada de mesa | Atendimento ambíguo | Corrigir/validar no cadastro antes da fase E; erro claro no tablet/PDV. |
| Sessão em dispositivo compartilhado | Acesso indevido | Token em memória, logout, bloqueio por permissão; não persistir credencial. |
| Dependência de impressora | KDS não substitui impressão | Coexistência: produção e impressão na mesma transação. |

## 13. Decisões aprovadas e pendências

### 13.1 Aprovadas pelo responsável em 2026-12-04

1. **Cancelamento após envio.** Permitido com permissão específica e justificativa obrigatória. O
   operador da cozinha pode solicitar; a efetivação comercial exige gerente ou operador autorizado.
   O histórico de preparo é preservado, itens cancelados não são excluídos fisicamente e o registro
   guarda responsável, horário, terminal, motivo e estado anterior. Impactos financeiros, fiscais,
   estoque e desperdício devem ser considerados na implementação.
2. **Credencial do painel público.** Token de exibição revogável, associado ao dispositivo e ao
   estabelecimento, reutilizando a infraestrutura de terminais/pareamento quando possível. Acesso
   somente leitura à projeção pública, sem login administrativo, com revogação/novo pareamento pelo
   Desktop, recuperação automática após reinício e nenhum dado pessoal, financeiro ou
   administrativo.
3. **Token de rastreamento.** Prioritário para balcão, retirada e delivery; mesa usa a sessão de
   atendimento do tablet. Pode ser emitido sob demanda. Tokens opacos, não sequenciais, gerados por
   CSPRNG, com validade e escopo restrito ao pedido; o número público do pedido nunca é credencial.
4. **Identidade visual.** Substituir os tokens compartilhados já na Fase B, sem paleta temporária
   paralela, preservando tema escuro e a preferência existente. O tablet recebe validação visual
   básica imediatamente após a troca; a revisão completa continua na Fase G.
5. **Filtros de comandas.** Estender os endpoints no backend com `status=active`, `table_id`,
   `updated_since`, paginação, ordenação e canal, preservando compatibilidade. O estabelecimento
   continua vindo do contexto autenticado. O React não carrega todas as comandas para filtrar.
   Avaliar índices no Firebird e sincronização incremental, incluindo comandas canceladas ou
   encerradas que precisam sair das projeções ativas.
6. **OpenAPI.** Descrever somente o que está implementado, com autenticação, permissões,
   parâmetros, schemas, respostas, erros, escrita, concorrência e idempotência.
7. **Proxy Vite.** Allowlist explícita por rota e método para as operações Web, sem remover as
   restrições administrativas; a API continua sendo a autoridade. Validar também o build servido
   pelo Windows Service.
8. **Fundação.** Criar `/pdv`, `/pedidos`, `/cozinha`, `/painel` e preservar `/tablet`; cada módulo
   com shell apropriado, componentes/serviços compartilhados e nenhuma funcionalidade futura
   apresentada como operacional. Módulos visíveis apenas para perfis autorizados.
9. **Compatibilidade.** Não acoplar o PDV a `pending/sent/cancelled`; manter separados atendimento,
   produção, entrega, pagamento e fiscal. Não antecipar D/E/F na fundação.
10. **Validação da Fase B.** TypeScript, Vitest, build, contratos, autenticação/autorização,
    proxy, Playwright em 390/768/1440 nos dois temas, teclado, overflow e regressão básica do
    tablet. Evidências em `build/evidence/operational-web/phase-b/`.
11. **Execução.** Atualizar este plano e iniciar a Fase B; não publicar release. Decisões
    reversíveis de baixo impacto seguem os padrões existentes e não bloqueiam a execução.

### 13.2 Ainda pendentes (não bloqueiam a Fase B)

1. **Limites de atraso do KDS.** Resolvido na Fase D: `attention_minutes` e
   `critical_minutes` por setor, com padrão de 15/25 e validação `atenção < crítico`; o KDS usa os
   valores do servidor por item.
2. **Itens sem setor.** Resolvido na Fase D: permanecem visíveis em "Sem setor", com alerta e sem
   pronto automático; o envio não é bloqueado.
3. **Entrega parcial.** Implementada na Fase D por item principal e quantidade (`delivered_quantity`
   e `delivery_status`). Preparo parcial continua fora do escopo.
4. **Persistência do carrinho do tablet.** Recomendação: manter em memória e reavaliar na Fase G,
   porque a navegação interna já preserva o carrinho e o armazenamento tem implicação de
   privacidade.
5. **Feedback fiscal no PDV.** Resolvido na Fase C: o estado real da NFC-e é exibido; pendência
   ou rejeição não bloqueia o registro comercial já confirmado e não é apresentada como autorizada.
6. **Escopo de delivery.** Recomendação: criar/editar entrega permanece no Desktop nesta evolução;
   o Web pode listar e receber comandas existentes. Confirmar antes da Fase E.
7. **Cancelamento comercial pós-envio.** Resolvido na Fase D para o recorte de **produção**:
   solicitação e autorização são permissões distintas, motivo obrigatório, concorrência por versão
   e histórico imutável. Item entregue não pode ser cancelado pelo KDS; item pago não é cancelado
   pela produção. O estorno/ajuste comercial, financeiro e fiscal continua no fluxo do
   PDV/Desktop, fora do KDS.
8. **Canal do cardápio no PDV.** Resolvido na Fase C: a política `features/catalog/channel.ts`
   usa `salon` para balcão/retirada e `delivery` para entrega, sem canal novo e sem hardcode nos
   componentes.

## 14. Fora de escopo

- Reescrever o Desktop ou aplicar a identidade Web ao VCL.
- Cadastros administrativos no Web (produtos, mesas, usuários, empresa, fiscal).
- Escrita offline, fila local ou sincronização posterior.
- Estoque, compras, retirada de caixa por gerente no dia (CX-05), estorno de pagamento.
- Novo servidor HTTP, banco, API paralela, biblioteca de UI ou CDN.
- Publicação de release nesta fase.
- Migração destrutiva ou recriação do banco de demonstração.
- Tempo real (SSE/WebSocket) antes de medir a necessidade; polling é o padrão inicial.

## 15. Próximo passo

As **Fases B, C, D, E e F** estão implementadas e validadas. A próxima fatia é a **Fase G**
(alinhamento do tablet), condicionada à revisão desta entrega. As fases G–H seguem a mesma regra:
uma fatia por vez, com validação proporcional e sem release automático.

## 16. Registro da Fase B (2026-12-04)

- **Rotas:** `/pdv`, `/pedidos`, `/cozinha` e `/painel` no app `operations`; `/tablet` preservado.
  A rota raiz e `/admin` continuam como estavam.
- **Sessão:** login real pela API, token só em memória, estabelecimento selecionável e módulos
  filtrados por permissão. Sem funcionalidade operacional simulada.
- **Tema:** paleta operacional aprovada aplicada em `tokens.ts`, `muiTheme.ts`, CSS do
  administrativo e manifesto/PWA; estados semânticos e contraste AA testados.
- **Proxy:** allowlist explícita de escritas operacionais, com defesa contra traversal e sem
  liberar cadastros administrativos.
- **Contratos:** OpenAPI atualizado somente com operações implementadas; teste de contratos exige
  comandas, caixa, pagamento, fechamento, impressão e fiscal.
- **Evidências:** `build/evidence/operational-web/phase-b/`, com login, PDV, pedidos, cozinha e
  painel em 390/768/1440, claro/escuro, teclado e verificação de overflow.
- **Validação:** TypeScript, Vitest 84/84, build React, contratos 7/7, segurança 8/8 e Playwright
  da Fase B 4/4. Na Fase C os quatro testes antigos do tablet foram reconciliados com as fases 9.7/9.9
  e a suíte completa passou.
- **Fora desta fase:** nenhuma venda, KDS, migração, alteração de banco ou release.

## 17. Registro da Fase C (2026-12-04)

- **PDV:** `/pdv` com catálogo, fotos, busca nome/código, categorias, cartões/lista compacta,
  complementos e observações; comanda lateral fixa e resumo móvel Catálogo/Comanda.
- **Caixa:** mesma sessão da API/Desktop; abertura, suprimento, sangria, movimentações, fechamento
  e conferência por forma. Sem caixa paralelo.
- **Recebimento:** fechamento com taxa/desconto, formas ativas, parciais/combinados, referência,
  fiado com cliente, confirmação explícita, idempotência e recuperação de timeout. Troco é
  estimado na tela e confirmado pelo servidor.
- **Fiscal:** estados reais da NFC-e; pendência/rejeição não é exibida como autorizada. A emissão
  continua sob as regras existentes; TEF/PIX integrados não são simulados.
- **Contratos:** filtros `status=active`, `table_id`, `channel` e `limit` em comandas; OpenAPI
  atualizado e testado. Nenhuma migração de banco foi necessária.
- **Estabilização:** quatro testes antigos do tablet foram atualizados para os fluxos 9.7/9.9
  (início de atendimento, CPF, metadados), mantendo as verificações de segurança.
- **Servidor:** acesso e reload das rotas SPA servidos pelo Horse/HTTP.sys validados, sem Vite.
- **Limitações:** barcode ausente no contrato; divisão somente calculada; sem integração TEF/PIX;
  sem KDS (Fase D). A alteração de quantidade pendente por cancelar + reincluir foi substituída na
  Fase D pelo endpoint transacional de quantidade.

## 18. Registro da Fase D (2026-12-04)

- **Quantidade transacional:** `POST /v1/establishments/{e}/orders/{o}/items/{i}/quantity`
  substitui cancelar + reincluir para itens ainda não enviados. Uma única transação bloqueia a
  comanda, valida versão/estado/permissão, ajusta a quantidade do item e dos complementos, preserva
  a identidade do item, recalcula totais e registra auditoria; itens enviados não são alterados
  silenciosamente. O PDV usa o novo contrato com `If-Match`.
- **Domínio:** `production_items` por item comercial, com estados independentes
  `waiting/preparing/ready/delivered/cancelled`, quantidade, quantidade entregue, setor
  (snapshot), `sector_missing`, `direct_delivery`, pedido de cancelamento e versão. O estado
  consolidado do pedido é derivado no KDS, sem substituir o estado de cada item.
- **Criação no envio:** o envio da comanda e a submissão do tablet criam a projeção de produção na
  mesma transação, antes da impressão. A produção não depende da impressora; falha de impressão não
  esconde o item do KDS. Comandas antigas não recebem histórico inventado.
- **Setores:** o mapeamento categoria → setor existente é reutilizado. Produto com preparo e sem
  setor fica em "Sem setor" (pendência operacional, sem pronto automático); produto marcado como
  entrega direta nasce pronto para entrega.
- **Máquina de estados e eventos:** iniciar, pronto, entregar (inclusive parcial), solicitar,
  autorizar e negar cancelamento; idempotência nas transições já aplicadas; concorrência por
  `If-Match` (412); eventos imutáveis com ator, terminal, motivo, quantidade, desperdício potencial,
  estado anterior/novo, setor e horário do servidor, gravados na mesma transação. Pagamento, fiscal
  e fechamento não disparam preparo/entrega nem removem itens pendentes.
- **Cancelamento:** antes do envio vale o fluxo comercial existente; depois do envio o KDS pode
  solicitar com motivo, e a autorização exige permissão separada. O cancelamento autorizado é de
  **produção** e preserva o histórico e o item comercial; entregues não são revertidos, pagos são
  bloqueados explicitamente e o ajuste financeiro/fiscal continua nos fluxos comerciais.
- **Permissões:** `production.read`, `production.start`, `production.complete`,
  `production.cancel.request`, `production.cancel.authorize`, `production.delivery.confirm` e
  `production.configure`, substituindo o uso provisório de `orders.read` no KDS. Leitura e ações
  são separadas; a API é a autoridade e isola empresa/estabelecimento.
- **API/contratos:** quadro ativo com filtro de setor/status/limite, histórico por item, transições,
  entrega parcial e leitura de setores com limites. OpenAPI `0.5.0-production` atualizado somente
  para o implementado; testes de contrato exigem quadro, início, entrega e quantidade.
- **Sincronização:** polling de 4 s com snapshot ativo, pausa em aba oculta, backoff, indicador de
  leitura desatualizada e recuperação por recarga. A projeção ativa remove itens entregues. Não
  foram introduzidos SSE, WebSocket, Redis, Kafka ou Event Sourcing.
- **KDS `/cozinha`:** três colunas Aguardando/Em preparo/Pronto, abas no celular, filtros por setor
  e "Sem setor", cartões com comanda, mesa/chamada, setor, horário, tempo decorrido, produtos,
  quantidades, complementos, observações e ações permitidas. Modos interativo e visualização (TV),
  alerta visual e som opt-in com Web Audio, sem beep contínuo. Sem valores financeiros.
- **Visual:** identidade vermelho/creme/grafite preservada; cinza/âmbar/verde/azul para os estados,
  vermelho semântico para atraso/cancelamento; atraso e atenção também em texto, nunca só cor.
- **Validação:** TypeScript e build React; Vitest 89/89; Playwright 27/27; APIs de produção 6/6,
  comandas 5/5, caixa 2/2 e segurança 8/8; contratos 7/7; DUnitX 129/129 e 48/48. Evidências em
  `build/evidence/operational-web/phase-d/` (390/768/1024/1440/1920, claro/escuro, atraso,
  vazio, desconectado, multi-setor, visualização e entrega).
- **Limitações da fase:** o cancelamento autorizado no KDS não estorna pagamento/fiscal nem altera
  o estado comercial (isso permanece no PDV/Desktop); não há preparo parcial, apenas entrega
  parcial; a sincronização é snapshot, sem cursor `updated_since`; `terminal` dos eventos de ações
  Web ainda fica vazio; produtos com preparo e sem setor dependem da configuração no Desktop; não
  há tela Web de configuração de setores/limites. Comandas enviadas antes da migração 024 não têm
  projeção de produção.
- **Pendências anteriores mantidas:** código de barras no contrato do cardápio, evolução da
  divisão, TEF/PIX integrados, homologação fiscal, periféricos físicos, serviço do Windows instalado
  e paginação/sincronização incremental das comandas.
- **Sem release automático.** As alterações Android não relacionadas foram preservadas e não
  entraram no commit da fase. O `terminal` vazio foi resolvido na Fase E para ações Web, que passam
  a registrar `session:<hash>`; isso não altera os eventos históricos da Fase D.

## 19. Registro da Fase E (2026-12-04)

- **E.1 — Migração e terminal:** ensaio automatizado `scripts/test-migration-upgrade.py` cria um
  banco populado, remove somente as estruturas/histórico 024/025, reinicia o servidor e confere que
  empresa, produtos, comanda, pagamento e permissões antigas permanecem; um segundo reinício prova
  a reexecução segura. Eventos de ações Web gravam `session:<hash>` (sem IP e sem terminal físico
  fictício). Procedimento de backup/atualização/recuperação em `docs/deployment.md`.
- **E.2 — APIs:** `GET /salon/board` agrega mesas, comandas ativas, contagens de produção,
  chamados, pedido de conta e pendência comercial; `GET /orders/{id}/timeline` reúne marcos
  comerciais, eventos de produção, chamados e, com permissão financeira, pagamentos;
  `POST /orders/{id}/production-pending/{item}/resolve` regulariza produção cancelada.
- **E.3 — Dashboard e atendimento:** `/pedidos` reutiliza `OperationsShell`, AuthContext, MUI,
  React Query, `StateView`, `MoneyText`, catálogo e complementos do PDV. Mesas mostram sinais
  independentes; o detalhe tem abas Itens, Histórico, Chamados e Consumo. Abrir atendimento,
  incluir/alterar/enviar itens, entregar total/parcial e solicitar fechamento respeitam as
  permissões; valores só aparecem para perfis financeiros.
- **E.4 — Registro de pedidos:** o garçom usa o mesmo catálogo e o endpoint transacional de
  quantidade da Fase D.1. O envio cria produção pelo mesmo caminho do PDV/Desktop/tablet e o
  React Query invalida/polling a cada 4 s; não há cálculo comercial no cliente.
- **E.5 — Entregas e chamados:** fila de itens prontos ordenada por `ready_at`, com entrega total
  ou parcial e abertura da mesa; central de chamados com assumir/concluir usando
  `service_requests`, cuja trava no servidor impede duas pessoas assumirem o mesmo chamado.
- **E.6 — Timeline e regularização:** timeline somente leitura, filtros por item/tipo, ator,
  setor, terminal, motivo e valores condicionados a `orders.close`. Produção cancelada mantém o
  item comercial, marca `commercial_resolution=pending` e bloqueia o fechamento; o salão decide
  cancelar o item ou manter a cobrança com justificativa autorizada, gerando evento imutável.
- **Migração 025:** `commercial_resolution`, `commercial_resolved_by/at/reason` e índice de
  pendências; backfill de cancelamentos anteriores. A 024 permanece imutável.
- **Permissões:** reutilizadas `orders.read/write/cancel_item/close`, `floor.read`,
  `production.read/start/complete/delivery.confirm`, `service_requests.read/write` e
  `payments.read`; nenhuma permissão financeira é exigida para o garçom apenas consultar o salão.
- **Contratos:** OpenAPI `0.6.0-salon` com quadro, timeline, regularização e campos de pendência;
  o teste de contratos exige as três operações e `If-Match` na regularização.
- **Validação:** TypeScript e build; Vitest 89/89; Playwright 28/28; atualização de banco populado
  1/1; produção 9/9; comandas 5/5; caixa 2/2; segurança 8/8; contratos 7/7. Evidências em
  `build/evidence/operational-web/phase-e/` (390/768/1024/1440, claro/escuro, dashboard, detalhe,
  catálogo, entregas, chamados, timeline, pendência, vazio e desconexão).
- **Limitações:** a central de chamados não cria chamados pelo garçom (o tablet continua sendo a
  origem); não há atribuição nominal persistida além de `acknowledged_by`/`resolved_by`; a fila de
  entregas usa a projeção de produção e não tem cursor incremental; a timeline é derivada de
  marcos, não Event Sourcing; pagamento/estorno/fiscal continuam no PDV/Desktop. Preparo parcial
  continua no backlog.
- **Pendências anteriores mantidas:** código de barras no cardápio, evolução da divisão, TEF/PIX,
  homologação fiscal, periféricos, serviço instalado, paginação/incremental de comandas.
- **Sem release automático.** Alterações Android não relacionadas foram preservadas.

## 20. Registro da Fase F (2026-12-04)

- **F.1 — Identificação e projeções:** identificação pública usa a senha de balcão/retirada, `D<pedido>`
  para entrega e o número do pedido como fallback. O estado público deriva das contagens de itens
  (`received/preparing/ready/delivered/cancelled`); pronto só aparece quando não há item aguardando
  ou em preparo. Pagamento não define produção e pedido pago/fechado com produção pendente continua
  visível.
- **F.2 — Credencial e configuração:** `table_terminals.kind='display'` reutiliza código temporário,
  hash da credencial, revogação e renovação; o cookie `rf_panel` é HttpOnly/SameSite=Strict/Secure
  em HTTPS e restrito a `/v1/public/panel`. O cookie não abre `/v1/tablet/*`.
  `public_panel_settings` guarda modo, tema, canais, intervalos, áudio, mensagem e validades, com
  `GET/PUT .../public-panel/settings` sob `terminals.read/write`.
- **F.3 — Painel `/painel`:** colunas Em preparação/Prontos, códigos grandes, destaque temporário,
  concluídos recentes, relógio, tela cheia, áudio opt-in e polling de 4 s com reconexão/backoff.
  Tema claro/escuro vem da configuração; a interface não tem login nem CRUD.
- **F.4 — Rastreamento `/rastreio`:** token opaco de 256 bits por pedido, hash no banco, fragmento
  inicial trocado por cookie HttpOnly e removido da URL, expiração absoluta (7 dias padrão) e 24 h
  após a entrega. Timeline pública só com marcos, sem ator/terminal/motivo/valor. Respostas inválidas
  são genéricas e tentativas são limitadas. A emissão/revogação fica no PDV/salão (`orders.read`).
- **F.5 — Chamados:** a API de chamados passou a devolver `acknowledged_by_name`/`resolved_by_name`;
  o salão exibe o responsável sem consultas individuais.
- **F.6 — QR e operação local:** QR gerado no navegador por biblioteca local (`qrcode`), sem serviço
  externo; usa o endereço em uso e avisa quando é localhost. O rastreamento permanece na rede local.
- **Migração 026:** `kind` do terminal, configuração pública e tokens de rastreamento; upgrade
  ensaiado sobre banco populado junto de 024/025.
- **Contratos:** OpenAPI `0.7.0-public-panel`, com rotas administrativas do painel e rotas públicas
  de painel/rastreio; teste de contratos exige as operações e aceita `/v1/public/` sem sessão.
- **Validação:** TypeScript e build; Vitest 90/90; Playwright 29/29; painel/rastreamento 3/3; DUnitX 129/129 e 48/48;
  atualização de banco populado 1/1; produção 9/9; comandas 5/5; caixa 2/2; segurança 8/8;
  contratos 7/7. Evidências em `build/evidence/operational-web/phase-f/`.
- **Limitações:** a tela Desktop dedicada para editar a configuração pública ainda não foi criada;
  os valores padrão e a API já operam, e o cadastro do terminal display/pareamento está no Desktop.
  Não há cursor incremental, rastreamento fora da rede local, envio de link por WhatsApp/SMS ou
  impressão automática do QR em comprovante não fiscal. A timeline pública é agregada por estado,
  não uma cópia da timeline interna.
- **Sem release automático.** Alterações Android não relacionadas foram preservadas.
- ADRs: [`0020`](../adr/0020-production-and-kds.md), [`0021`](../adr/0021-salon-board-commercial-pending.md)
  e [`0022`](../adr/0022-public-panel-and-tracking.md).

## 21. Registro da Fase G (2026-12-04)

- **G.1 — Suítes do tablet estabilizadas:** `test-tablet-orders-api.py` e
  `test-tablet-attendance-api.py` passaram a usar o fluxo real 9.7/9.9 (terminal flutuante, sessão
  do garçom por PIN + código da mesa, assunção da comanda). Nenhuma verificação de segurança foi
  removida; o cenário legado de `self_open` sem mesa foi substituído pela regra efetiva
  (`attendance_required` até o garçom abrir a mesa) e os controles de idempotência, isolamento,
  fechamento e revogação foram preservados. Cobertura adicional da Fase F: expiração do código de
  pareamento, expiração absoluta e pós-entrega do token, duração/renovação/revogação da credencial
  do painel, reinício com o painel aberto, reconexão, ausência de credenciais no log e isolamento
  entre display, tablet, pedidos e filiais.
- **G.2 — Painel público no Desktop:** `TPublicPanelForm` em
  `Salão e mesas › Terminais › Painel público` (ícone na barra e menu de contexto), com cards
  Rhema, nome/modo/tema/mensagem, canais, ritmo, áudio, validades, logotipo da empresa, TV de
  exibição, criar/ativar/inativar, parear/renovar, revogar, copiar endereço e abrir a prévia no
  navegador. Usa `If-Match` e só habilita Salvar com alterações reais.
- **G.3 — Produção no Desktop:** o editor de setor passou a exibir e validar
  `attention_minutes`/`critical_minutes` (crítico > atenção, 1–1440), e o cadastro de produto
  ganhou "Exige preparo (produção no setor)". Categoria → setor já existia e foi validada em
  conjunto com o quadro/editor.
- **G.4/G.5 — Consumidor:** quatro destinos fixos (Cardápio, Meus pedidos, Chamar garçom, Minha
  conta), cabeçalho em duas linhas no celular preservando empresa/logotipo/mesa. `Meus pedidos`
  mostra o estado real do servidor por item e agregado (`received` a `delivered`, incluindo
  `partially_delivered`) com texto, ícone e etapas — sem percentual, previsão ou timeline interna.
  A entrega continua exclusiva do funcionário; o tablet só reflete. Confirmação do envio ganhou
  "Acompanhar meu pedido". Chamados e conta seguem os totais oficiais, e o carrinho sobrevive à
  navegação.
- **G.6 — Comprovante não fiscal:** `POST /orders/{id}/tracking-receipt` (balcão/retirada,
  `print_jobs.write`) emite novo token, grava `print_jobs.kind=tracking` com aviso não fiscal,
  código público, link e marcador de QR; o Desktop ESC/POS desenha QR modelo 2. XML/NFC-e não são
  tocados. Novo comprovante revoga o link anterior; reimpressão mantém o token até expirar.
  Migração 027 amplia o CHECK de `print_jobs.kind`.
- **G.7 — PWA e validação:** polling de 15 s no tablet com pausa/backoff, sem fila offline nem
  cache de respostas `/v1`; service worker só precacheia o shell estático. Playwright cobre
  navegação, pedido, entrega parcial refletida, chamados, conta, desconexão, pareamento,
  revogação, reinício do navegador e atualização do app.
- **Contratos:** OpenAPI `0.8.0-phase-g` com os campos de produção do atendimento e o comprovante;
  o teste de contratos exige a operação, `print_jobs.write` e `base_url`.
- **Validação executada:** TypeScript e build web; Vitest 92/92; Playwright 30/30; tablet
  pedidos 6/6, consumo/chamados 3/3 e sessão 9/9; painel/rastreamento 7/7; atualização 023→027
  1/1; contratos 7/7; DUnitX 129/129 e 48/48. Captura Desktop automatizada com todos os checks
  aprovados (`desktop-report.json`). Evidências em
  `build/evidence/operational-web/phase-g/` (tablet 390/768/1024/1440 e temas; cardápio, opções,
  carrinho, confirmação, acompanhamento parcial, chamados, conta, desconexão; Desktop painel
  público, configuração de setor e produto com preparo).
- **Limitações:** a validação em aparelhos físicos (Chrome Android/PWA instalada, impressora
  térmica e leitura do QR no papel) não foi executada nesta sessão; o rastreamento continua restrito
  à rede local; o comprovante é acionado pelo operador, não automático no fechamento; a credencial
  do painel usa a duração do cookie (renovada a cada leitura) e não um vencimento absoluto no
  servidor; a projeção do tablet não expõe preparo parcial por quantidade além da entrega.
- **Sem release automático.** As alterações Android não relacionadas foram preservadas.
- ADRs: [`0022`](../adr/0022-public-panel-and-tracking.md) e
  [`0023`](../adr/0023-consumer-tracking-and-non-fiscal-receipt.md).

## 22. Registro da Fase H — homologação e release candidata (2026-12-04)

- **H.1 — Segurança:** validade absoluta da credencial de display (90 dias configuráveis, cookie
  limitado ao restante, renovação apenas por novo pareamento, revogação imediata, backfill de
  displays na migração 028); permissões `tracking.issue`/`tracking.revoke` separadas de
  `orders.read`, sem concessão automática a perfis existentes; token do comprovante cifrado por
  DPAPI de máquina (sem chave fixa), materializado somente em leitura autorizada, retenção de 30
  dias e reimpressão segura; HTTP de TV apenas com `RHEMALICE_FOOD_PANEL_ALLOW_HTTP=true` ou
  loopback. Nenhum XML fiscal foi alterado.
- **H.2 — Instalação Windows:** teste real elevado no PowerShell 5.1 aprovado (instalação limpa,
  serviço/delayed-auto, URL ACL, HTTP.sys, HTTPS/CA, firewall, publicação web, Firebird, admin
  inicial, atualização com serviço em execução, desinstalação preservando dados). PowerShell 7
  bloqueado por ausência de `pwsh`; reinício do Windows e acesso por outra máquina aguardam
  validação assistida. Nenhuma credencial padrão foi criada.
- **H.3 — Atualização e recuperação:** ensaio 023→028 com banco populado, cópia de backup antes da
  atualização, preservação de empresa/produto/comanda/pagamento/usuário/perfil/terminal,
  reexecução segura e backfill de display em 028. Procedimento de backup/rollback documentado em
  `docs/homologation/update-recovery.md`.
- **H.4 — Cenários operacionais:** mapa passo a passo em
  `docs/homologation/operational-scenarios.md`, coberto pelas suítes reais (tablet, salão, PDV,
  KDS, painel, produção, caixa, divisão, impressão) e Playwright.
- **H.5/H.6 — Checklists:** equipamentos físicos e fiscal/pagamentos documentados; SEFAZ simulada
  validada (3/3), SEFAZ real/TEF/PIX dependem de credenciais e homologação externa.
- **H.7 — Desempenho:** 10/25/50 pollers simultâneos (cardápio + painel) no hardware registrado,
  0 erros; p95 de 380 ms/1,44 s/2,41 s, CPU 2,0/5,0/7,8 s por janela e memória privada +5,8/+8,6/
  +17,8 MB. Não é declaração de capacidade máxima nem de 50 aparelhos físicos.
- **H.8 — Runner:** `validate.py` passou a encerrar a árvore de processos no timeout, mantém logs
  por etapa e relatório; Full continua experimental. Uma execução direcionada revelou e corrigiu
  uma assertion antiga de `test-sample-data.py` (versão máxima do schema).
- **H.9/H.10 — Evidências e release:** evidências comerciais consolidadas em
  `build/evidence/commercial/phase-h/`; release candidata 0.9.28 gerada localmente, sem upload e
  sem declaração de homologação comercial. Limitações em `docs/homologation/README.md`.
- **ADRs:** [`0024`](../adr/0024-phase-h-security-and-release.md).
