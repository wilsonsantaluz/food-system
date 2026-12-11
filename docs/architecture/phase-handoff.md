# Retomada por fases: pedidos, caixa e fiscal

Documento de passagem entre sessões. Cada fase do plano
(`docs/proposals/consumer-orders-study.md`) deve ser feita em **uma sessão nova** do Claude
Code. Abra a sessão, aponte este arquivo e a fase. Ao terminar, atualize a seção "Estado" e
faça commit.

**Prompt sugerido para abrir cada sessão:**

> Leia `docs/architecture/phase-handoff.md` e execute a **Fase N** inteira (migração, API,
> testes, documentação, commit). Não refaça o estudo.

## Estado (atualizar ao fim de cada fase)

| Fase | Situação | Commit |
|---|---|---|
| Base: comandas de salão e balcão, perfis tributários, tabelas fiscais (migração 008) | feito | 7ae38c8 |
| ACBr r49437 fixado, provider ACBr, `GET .../fiscal/status` | feito | 4163c8e |
| Aba Fiscal (NFC-e) em Organização no Desktop | feito, falta conferir o visual | 402a329 |
| 1 Caixa (migração 009, `/cash-sessions`, pagamento exige caixa) | feito; CX-05 adiado (ver Fase 1) | commit "Caixa (Fase 1)" |
| 2 Formas de pagamento e fiado | feito; o lançamento do fiado fica para a Fase 3 | commit "Formas de pagamento (Fase 2)" |
| 3 Clientes (inclui fechar o fiado) | feito | commit "Clientes e fiado (Fase 3)" |
| 4 Delivery e retirada | feito | commit "Delivery e retirada (Fase 4)" |
| Telas antes da Fase 5 (pedido do responsável, 2026-11-30): Desktop Caixa | feito, falta conferir o visual | commit "Tela de Caixa" |
| Telas: Desktop Pedidos em abas (salão, balcão, retirada, entrega; itens, fechar, pagar, etapas) | removido do Desktop na 0.9.60 (chamado #29): Pedidos é só web, o menu abre /pedidos | commit "Tela de Pedidos" |
| 5 Complementos e perguntas | feito; migracao 013, API, Desktop e capturas em dois temas (ver `../phase-5-report.md`) | commit "Complementos e perguntas (Fase 5)" |
| Fase 5, telas no padrão: aba Complementos e "Personalizar" dos Pedidos com `TRhemCard`/`TRhemDataGrid`/`TRhemButton` (sem `TStringGrid`/`TGroupBox`); ícone `minus` | feito | commit "Telas da Fase 5 no padrão" |
| 6 Impressão por setor | feito; migrações 014 (impressão) e 015 (correção do `utc_now`), API, tela Impressão no Desktop, capturas | commit "Impressão por setor (Fase 6)" |
| 7 Rachar conta e senha | feito; migração 016, API `split`, pagamento por item, senha, Desktop Pedidos | commit "Rachar conta e senha (Fase 7)" |
| 8 NFC-e: emissão, consulta, retransmissão, cancelamento, inutilização | implementado pelo responsável (migração 017); **homologação SEFAZ em standby** (certificado, CSC, credenciais) | 196abb4 "fase7" |
| Fase 9: PWA de autoatendimento por mesa (tablet) | em andamento; ver `pwa-phase-handoff.md` | |
| Telas: React (garçom) | pendente (depois da Fase 9) | |
| Tela VCL de cadastro/consulta de clientes (a API da Fase 3 existe; o Desktop só tem o seletor do fiado) | pendente, sessão pontual | |

## Como compilar e testar

- Build isolado, sem fechar o app do usuário. No Git Bash:
  `export RHEMALICE_FOOD_BUILD_DIR="<scratchpad>\full"` e depois `cmd //c "scripts\\build-delphi.cmd"`.
  O build oficial (`scripts\test-delphi.cmd` sem a variável) exige o Desktop fechado.
- DUnitX: `scripts\test-delphi.cmd` (núcleo 90, Desktop 38; reexecutar apos alteracoes).
- API (Python, com a mesma variável): `scripts/test-*.py`: contracts, security-api,
  organization-api, catalog-api, sample-data, server-infra, fiscal-api, orders-api, cash-api,
  customers-api, delivery-api, options-api.
  Nos testes, `fixture()` de `test-orders-api.py` guarda as formas da empresa em `self.pm`
  (código → id) e `pay(path, "DIN", 1000)` registra um pagamento.
  Cada teste sobe o servidor num diretório temporário. Nunca use o banco real.
- `test-sample-data.py` confere o número da última migração (16). Atualize a cada migração nova.
- Banco do Consumer, para consulta: copie
  `%LOCALAPPDATA%\RAL Tecnologia\CreateInstall\CONSUMER.FDB` para o scratchpad e consulte com
  `scripts/fbdb.py` (usa o `RhemAliceFood.DbProbe.exe` do build). Nunca abra o original.

## Como fazer um módulo (copie o padrão das comandas)

| Camada | Arquivo de referência |
|---|---|
| Regras puras | `src/delphi/Domain/Rules/RhemAliceFood.Domain.Rules.Orders.pas` |
| Serviço (transação, autorização, auditoria) | `src/delphi/Application/Services/RhemAliceFood.Application.Services.Orders.pas` |
| Repositório SQL | `src/delphi/Infrastructure/Repositories/RhemAliceFood.Infrastructure.Repositories.Orders.pas` |
| Controller Horse | `src/delphi/Api/Controllers/RhemAliceFood.Api.Controllers.Orders.pas` |
| Composição | `Bootstrap/...DependencyInjection.pas` (factory + `AddFactory` + controller na lista) |
| Erros → HTTP | `Api/RhemAliceFood.Api.Middlewares.pas` (`HandleException`) |
| Migração | `Infrastructure/Migrations/...Schema.pas`, nova `TMigration.New(9, ...)`. Nunca altere as anteriores |
| Units novas | registrar no `RhemAliceFood.Server.dpr` |
| Teste de API | `scripts/test-orders-api.py` (fixture completa de empresa, cardápio, preços e mesas) |
| Cadastro simples (CRUD) | basta declarar em `Domain/Rules/...Resources.pas` (`R(...)`/`F(...)`) mais a tabela. A API sai pronta |

Permissões novas: um INSERT em `permissions` na migração, mais `GrantToInstallationRole`.
O escopo `establishment` serve para operação da filial; `company` serve para cadastro da
empresa.

## Armadilhas já resolvidas (não repetir)

- **FireDAC + Firebird, parâmetro preparado:** depois de `Prepare`, atribua com `.Value`
  quando o tipo da coluna não for exatamente o do `AsXxx`. `AsInteger` em SMALLINT dá erro
  338 (`er_FD_AccParDefChanged`). BLOB: `DataType := ftBlob` mais `SetBlobRawData`.
- Firebird: `POSITION`/`VALUE` entre aspas; parâmetro comparado a `''` precisa de `CAST`;
  `FROM RDB$DATABASE`; hífen em `SIMILAR TO` é `[-]`; índice único parcial via
  `COMPUTED BY (IIF(cond, coluna, NULL))`; `ALTER COLUMN x DROP NOT NULL` funciona.
- `TMigration.New` recebe *open array*: não concatene arrays (`[...] + F()`). Use um
  `INSERT ... VALUES` por linha. **Não** use `SELECT 'literal' ... UNION ALL`: o resultado vira
  CHAR do maior literal e grava espaços à direita (a 008 gravou `'orders.read       '`; o
  Firebird compara ignorando, o Delphi não, e `POST /v1/roles` recusava `orders.*`). A 009
  corrigiu os códigos com `TRIM`.
- Ordem de lançamento: `created_at` tem formatos diferentes (`UtcNowText` no Delphi,
  `utc_now()` no banco, com milissegundos) e empata no mesmo milissegundo. Para ordenar
  movimentos use `rowid` com gerador (`StampTrigger(..., ASequence = True)`), como em
  `cash_movements`.
- Colunas opcionais de recurso declarativo precisam aceitar NULL. O motor grava NULL
  explícito e o DEFAULT não se aplica.
- Variável de `for` não pode ser parâmetro `out` (E1019).
- Em `uses` de implementação sem `System.SysUtils`, `ExtractFilePath` não existe.
- Erros 500: o log do servidor (`<dados>\logs`) traz `request_id`, classe e, para FireDAC,
  `fdcode`. O `ok()` de `test-orders-api.py` imprime a linha do log quando recebe 500.
- **Edição de arquivos:** heredoc longo no Bash quebra. Use a ferramenta Write ou um script
  Python gravado em arquivo. Em Python, use string *raw* (`r'...'`) para caminhos com `\`
  (`\b`/`\a` já corromperam `build-delphi.cmd`). `.pas` em UTF-8 com BOM e CRLF; `.dfm` em
  ASCII com `#nnn` para acentos e CRLF.
- ACBr: o provider precisa da pasta `fiscal\schemas\NFe` (o build copia). Sem ela, até o
  status falha. O detalhe do erro do provider vai só para o log.

## Roteiro de cada fase

### Fase 1 — Caixa (CX-01..05)
- Migração 009: `cash_sessions` (filial, operador, aberto_em, saldo_inicial, observação,
  fechado_em, valores informados por forma, diferença, versão) com índice único "um aberto
  por operador e filial". `cash_movements` (sessão, tipo `supply|withdrawal|payment|change`,
  forma, valor, motivo, quem, quando). `order_payments.cash_session_id`.
- API: `POST /v1/establishments/{e}/cash-sessions` (abrir), `GET .../cash-sessions/current`,
  `POST .../cash-sessions/{id}/movements` (sangria ou suprimento com motivo),
  `POST .../cash-sessions/{id}/close` (valores contados por forma; **fechamento cego**: o
  esperado só aparece depois). `GET .../cash-sessions?date=` (gerência).
- Regra: `Pay` exige caixa aberto do operador (`cash_not_open`, 409) e grava o vínculo.
  Troco em dinheiro sai do caixa.
- Permissões: `cash.operate`, `cash.manage`. Testes novos em `test-cash-api.py`. Ajuste o
  `test-orders-api.py` para abrir o caixa antes de pagar.

**Feito (como ficou):**
- Migração 009: `cash_sessions` (status `open|closed`, índice único do caixa aberto por
  filial e operador), `cash_session_totals` (por forma: esperado, contado, diferença),
  `cash_movements` (`rowid` dá a ordem), `order_payments.cash_session_id`, permissões.
- Unidades: `Domain.Rules.Cash` (esperado e conciliação, testes DUnitX em
  `tests/delphi/RhemAliceFood.Cash.Tests.pas`), `Application.Services.Cash`,
  `Infrastructure.Repositories.Cash`, `Api.Controllers.Cash`. Erro `ECashConflict` → 409.
- Rotas: além das listadas, `GET .../cash-sessions/{id}`. Abertura `{opening_cents, note?}`;
  movimento `{kind: supply|withdrawal, amount_cents, reason}` (sempre em dinheiro);
  fechamento com If-Match `{counted: [{method, amount_cents}], note?}`. Forma não informada
  conta zero.
- Cego: com o caixa aberto, a resposta traz `expected_cents`/`totals` nulos e só suprimentos
  e sangrias. Depois do fechamento, tudo.
- `cash.operate` mexe só no próprio caixa; caixa de outro operador e a lista do dia exigem
  `cash.manage`. `Pay` trava a sessão (`WITH LOCK`) e grava os movimentos `payment` e
  `change`. Esperado em dinheiro = inicial + suprimentos − sangrias + recebido − troco.
- Na Fase 2, `cash_movements.method` e `cash_session_totals.method` passam a guardar a
  forma cadastrada (hoje é o texto do enum: cash, pix, debit, credit, voucher).
- **Adiado: CX-05 (dia de operação aberto pelo gerente).** O caixa usa a data local do
  servidor (`LocalBusinessDate`), igual às comandas. Fazer junto com as telas ou quando o
  responsável pedir; envolve a numeração das comandas (CM-04).

### Fase 2 — Formas de pagamento e fiado
- Recurso declarativo `payment-methods` (empresa): descrição, `fiscal_code` (tPag NFC-e: 01
  dinheiro, 03 crédito, 04 débito, 10 VA, 11 VR, 17 Pix, 05 crédito loja, 90 sem pagamento,
  99 outros), exige referência, troco permitido, ativa. Na migração, pré-cadastre os do
  Consumer para cada empresa existente. Na criação de empresa, o serviço de organização
  cadastra os mesmos.
- `order_payments.method` passa a ser `payment_method_id` (manter o enum antigo só na
  migração de dados de teste). Observação no pagamento.
- Fiado: exige cliente (fase 3) e lança débito na conta-corrente do cliente, respeitando o
  limite (bloqueia se passar). Recebimento de fiado fica como movimento de caixa.

**Feito (como ficou):**
- Migração 010: `payment_methods` (empresa: `code` único, `description`, `fiscal_code` tPag,
  `requires_reference`, `allows_change`, `on_account`, `position`, ativa). Índice único "uma
  forma 01 por empresa": ela é a **gaveta** do caixa (saldo inicial, suprimento, sangria e
  troco saem dela). Pré-cadastro: DIN, PIX, DEB, CRE, VR, VA, FIADO e OUTROS ativas; CHQ
  (exige referência), TRF, PRES e SEMPAG inativas. As empresas existentes recebem as formas
  na migração; as novas, pelo gatilho `companies_payment_methods` (AFTER INSERT). Usei um
  gatilho em vez do serviço de organização porque ele cobre também a carga de exemplo e a
  importação do Consumer.
- `order_payments`: `payment_method_id` (NOT NULL, FK), `fiscal_code` (tPag congelado no
  pagamento, para a NFC-e da Fase 8) e `note`. A coluna `method` (enum da 008) ficou anulável,
  só com os dados antigos, convertidos por código (cash→DIN, pix→PIX, debit→DEB,
  credit→CRE, voucher→VR). A conversão roda na migração, mas nenhum teste a exercita com
  dados: os bancos de teste nascem vazios, e o banco real está na 007, sem pagamentos.
- `cash_movements.method` e `cash_session_totals.method` agora guardam o id da forma
  (VARCHAR(36), FK). Para mudar o tipo, a chave primária dos totais foi derrubada e recriada
  (o Firebird não altera coluna de índice de constraint).
- API: `POST .../orders/{id}/payments {payment_method_id, amount_cents, reference?, note?,
  idempotency_key}`. Erros 422: `invalid_reference:payment_method_id` (inexistente ou de
  outra empresa), `payment_method_inactive`, `required_field:reference`, `customer_required`
  (fiado), `amount_exceeds_balance` (valor acima do saldo em forma sem `allows_change`). 409
  `cash_method_missing` se a empresa ficar sem forma 01 e houver troco, sangria ou
  fechamento. O pagamento na resposta traz `payment_method_id`, `method_code`,
  `method_description`, `fiscal_code` e `note`. Cadastro com `on_account` e `allows_change`
  juntos: 422.
- Caixa: fechamento `{counted: [{payment_method_id, amount_cents}]}`. Totais e movimentos
  trazem `payment_method_id` e `method_code` (os totais também `method_description`), com a
  gaveta primeiro e depois a ordem do cadastro.
- `TOrderRules.Change` recebe `AAllowsChange` (o enum `TPaymentMethod` saiu).
  `TCashRules.Expected` recebe o id da gaveta.
- **Para a Fase 3:** ao criar `customers`, aceitar `customer_id` no pagamento quando a forma
  for `on_account`, lançar o débito em `customer_ledger` respeitando o limite e **não**
  gerar movimento de caixa para o fiado (não entra dinheiro). Hoje o `Pay` recusa a forma
  com `customer_required` antes de gravar qualquer coisa. O recebimento de fiado entra como
  movimento de caixa, na forma usada para quitar.

### Fase 3 — Clientes
- Recursos `customers` (empresa: nome, telefones, CPF/CNPJ validado, e-mail, observação,
  limite de fiado) e `customer-addresses` (CEP, logradouro, número, complemento, bairro,
  cidade, UF, referência, principal, região de entrega).
- `customer_ledger` (crédito e débito, saldo, pedido, pagamento, quem). Busca por telefone e
  nome.

**Feito (como ficou):**
- Migração 011: `customers` (empresa: `name`, `phone`, `phone2`, `document`, `email`, `note`,
  `credit_limit_cents` NOT NULL DEFAULT 0), CPF/CNPJ único por empresa (índice parcial);
  `customer_addresses` (`customer_id`, `zip_code`, `street`, `number`, `complement`,
  `district`, `city`, `state` UF, `reference`, `is_primary`), índice único "um principal ativo
  por cliente" (segundo principal: 409 `duplicate_record`; desmarque o anterior antes);
  `customer_ledger` (`kind debit|credit`, `amount_cents`, `balance_cents` = saldo depois do
  lançamento, filial, pedido, pagamento, forma, caixa, movimento, `idempotency_key`, nota,
  quem; `rowid` dá a ordem). `order_payments.customer_id` e `cash_movements.customer_id`.
  Permissões `customers.read` e `customers.write` (escopo filial).
- Cadastro declarativo em `Domain.Rules.Resources`: telefones e documento só dígitos, documento
  validado com `TOrderRules.ValidCustomerDocument`, e-mail simples (uma @, sem espaço). Campo
  `fkMoney` opcional agora recebe o padrão (limite 0). Duas novidades no motor genérico:
  `SearchField` aceita vários campos separados por vírgula (a busca procura em qualquer um) e
  `BranchWrite` deixa quem é vinculado só à filial alterar o cadastro da empresa (só clientes
  e endereços usam).
- Regras puras em `Domain.Rules.Customers` (`Debit` respeita o limite, `Credit` vai até o saldo,
  `Available`), testes em `tests/delphi/RhemAliceFood.Customers.Tests.pas`. Saldo positivo =
  o cliente deve. Sem limite (0), o fiado fica bloqueado. Recebimento não gera saldo a favor.
- Fiado no `Pay`: forma `on_account` exige `customer_id` (422 `customer_required`,
  `invalid_reference:customer_id`, `customer_inactive`, `credit_limit_exceeded`); outras formas
  com `customer_id` dão 422 `invalid_field:customer_id`. O cliente é travado (`WITH LOCK`), o
  pagamento grava `customer_id` e **não** gera movimento de caixa; o débito vai para o
  `customer_ledger`. Continua exigindo o caixa aberto (o pagamento fica no caixa de quem vendeu).
- Serviço `Application.Services.Customers`, com repositório e controller próprios:
  `GET /v1/companies/{c}/customers/{id}/account[?limit=1..200, padrão 50]` (customers.read; a
  filial pode ler) devolve limite, saldo, disponível e lançamentos (mais novos primeiro).
  `POST /v1/establishments/{e}/customers/{id}/receipts {payment_method_id, amount_cents,
  reference?, note?, idempotency_key}` (payments.write): exige caixa aberto, forma ativa e que
  não seja fiado, valor até o saldo (`amount_exceeds_balance`). Grava um movimento `payment`
  sem comanda, com `customer_id` e motivo "Recebimento de fiado", e o crédito no extrato.
  Reenvio com a mesma chave devolve o extrato sem duplicar.
- Não mudei o CHECK de `cash_movements.kind` (constraint sem nome na 009): o recebimento de
  fiado é `payment` com `customer_id` e sem `order_id`. No fechamento ele conta na forma usada.
- **Fora desta fase:** importar clientes do Consumer (`CONTATOS`, `ENDERECO`, `CONTACORRENTE`)
  no `ConsumerImport`; estorno de fiado (ainda não existe estorno de pagamento); região de
  entrega no endereço (Fase 4, com `delivery-zones`); telas.
- **Para a Fase 4:** o pedido de entrega aponta `customers` e copia o endereço de
  `customer_addresses` (o endereço do cadastro pode mudar depois). Ao criar `delivery-zones`,
  avaliar `customer_addresses.delivery_zone_id` (opcional).

### Fase 4 — Delivery e retirada
- `orders.channel` ganha `pickup` e `delivery` (migração: ampliar o CHECK). Campos de
  entrega no pedido: cliente, endereço copiado, região, taxa, tempo estimado, agendado_para,
  entregador (usuário), observação, atendente.
- Recurso `delivery-zones` (filial: descrição, taxa, tempo estimado, ativa).
- Etapas: `order_stages` (`started|preparing|ready|dispatched|delivered|picked_up`) com
  horário e usuário; `POST .../orders/{id}/stage`. Opção "finalizar ao pagar".
- Taxa de entrega entra no total (como a taxa de serviço) e fica fora da base da taxa de
  serviço.

**Feito (como ficou):**
- Migração 012: `delivery_zones` (filial: `description` única na filial, `fee_cents` 0..999999,
  `estimated_minutes` 0..1440, ativa). O CHECK sem nome de `orders.channel` (008) é localizado
  pelo texto em `RDB$TRIGGERS` e trocado num `EXECUTE BLOCK` (sem `:` nas variáveis, para o
  FireDAC não criar parâmetros) por `ck_orders_channel` com `salon|counter|pickup|delivery`.
  `orders` ganhou `customer_id`, `customer_name`, `customer_phone`, `address_id`, o endereço
  copiado (`delivery_zip_code` ... `delivery_reference`), `delivery_zone_id`,
  `delivery_fee_cents` (NOT NULL, 0), `estimated_minutes`, `scheduled_for`, `courier_id` e
  `attendant_id` (usuários), `note`, `stage` e `finish_on_payment`. `order_stages` (etapa,
  entregador do momento, quem, quando; `rowid` dá a ordem). Permissões `delivery_zones.read` e
  `delivery_zones.write` (escopo filial).
- Regras puras em `Domain.Rules.Delivery` (canais, etapas, `CheckAdvance`, `FinalStage`,
  `DeliveryFee`), testes em `tests/delphi/RhemAliceFood.Delivery.Tests.pas`.
  `TOrderRules.Total` recebe a taxa de entrega: soma no total, fica fora da base da taxa de
  serviço, e o desconto pode cobri-la.
- Abertura `POST .../orders` aceita, além de `channel`/`table_id`/`people`: `customer_id`,
  `address_id`, `delivery_zone_id`, `scheduled_for`, `courier_id`, `attendant_id`, `note`,
  `finish_on_payment`. Entrega exige cliente ativo, endereço ativo **desse** cliente e região
  ativa da filial (`required_field:*`, `invalid_reference:*`, `customer_inactive`,
  `delivery_zone_inactive`). Endereço, região, entregador só na entrega; agendamento e
  "finalizar ao pagar" só em retirada e entrega (senão 422 `invalid_field:*`). Cliente,
  atendente e observação valem para todos os canais. Taxa de serviço só no salão (inclusive
  no reabrir). Retirada e entrega lançam itens do cardápio e preços do canal `delivery`.
- `POST .../orders/{id}/details` (If-Match, comanda aberta): mesmos campos; ausente mantém,
  `null` limpa. Reenviar a mesma região atualiza a taxa ("Atualizar Taxa"). Trocar o cliente da
  entrega exige o endereço novo junto.
- `POST .../orders/{id}/stage {stage, courier_id?}` (orders.write, sem If-Match): só retirada e
  entrega (409 `stage_not_applicable`); a etapa só avança, pode pular (409
  `invalid_stage_transition`); etapa de outro canal é 422 `invalid_field:stage`; pedido
  cancelado é 409 `order_cancelled`. A etapa final não depende do pagamento. Com
  `finish_on_payment`, o pagamento que quita leva à etapa final (registrada com quem recebeu).
- Resposta do pedido: `customer_*`, `delivery_address` (objeto ou null), `delivery_zone_id` e
  `_description`, `delivery_fee_cents`, `estimated_minutes`, `scheduled_for` (UTC), `courier_id`,
  `attendant_id`, `note`, `stage`, `finish_on_payment`; no detalhe, `stages`. Lista com
  `?channel=`.
- Não fiz `customer_addresses.delivery_zone_id`: a região é da filial e o endereço é da
  empresa; a região é escolhida no pedido. Sem taxa por CEP ou polígono (o Consumer tem),
  sem cadastro próprio de entregador (é um usuário). Retirada e entrega usam o mesmo
  contador diário das comandas.
- **Para a Fase 6:** a comanda de produção de entrega deve trazer canal, cliente, endereço
  copiado, entregador e observação do pedido. **Para a Fase 8:** `delivery_fee_cents` vai em
  `vOutro` junto com a taxa de serviço; `vDesc` rateado sobre itens.

### Fase 5 — Complementos e perguntas
- `option_groups` (empresa: pergunta, mín./máx. de respostas, mín./máx. de quantidade),
  `option_group_items` (opção: produto ou texto, preço adicional, incluso),
  `product_option_groups` (produto ↔ grupo, ordem).
- Item com subitens: `order_items.parent_item_id`, `kind` (`product|addon|included`).
  Validação de mínimo e máximo no lançamento. Meio a meio: grupo de sabores com preço = média
  dos produtos escolhidos (C4).

### Fase 6 — Impressão por setor
- `production_sectors` (filial: nome, impressora/IP/porta opcionais); categoria →
  setor. `print_jobs` (pedido, tipo `production|bill|receipt|fiscal`, setor, origem
  `auto|manual`, situação, texto pronto, reimpressão).
- `Send` gera um job por setor. O Desktop do caixa consulta e imprime em ESC/POS (F5); sem
  impressora, mostra a prévia como no Consumer.

**Feito (como ficou):**
- Migração 014: `production_sectors` (filial: `name` único na filial, `printer_name` do Windows,
  `printer_host` + `printer_port` para rede, `paper_columns` 32..64, padrão 48), `sector_categories`
  (filial: categoria → setor; índice único "uma categoria ativa por filial"), `print_jobs` (pedido,
  `kind production|bill|receipt`, `origin auto|manual`, `status pending|printed|failed`, `reprint`,
  `reprint_of`, setor e nome do setor congelados, colunas, `content` em BLOB de texto UTF-8,
  `attempts`, `last_error`, quem e quando criou e imprimiu; `rowid` dá a ordem). Permissões
  `production_sectors.read|write` e `print_jobs.read|write` (escopo filial). O tipo `fiscal` ficou
  para a Fase 8 (o DANFE NFC-e entra como novo `kind`).
- Recursos declarativos `production-sectors` e `sector-categories` (filial).
- Regras puras em `Domain.Rules.Printing` (`TPrintRules.Build`: texto de largura fixa; produção sem
  valores, com adicionais `+` e inclusos `=` recuados; pré-conta e comprovante com subtotal, taxas,
  desconto, total, pagamentos, troco, "Falta pagar" e "NÃO É DOCUMENTO FISCAL"; marca
  "*** REIMPRESSÃO ***"). Testes em `tests/delphi/RhemAliceFood.Printing.Tests.pas`.
- `Application.Services.Printing`: `TProductionQueue` implementa `IOrderPrintQueue`, declarada no
  serviço de pedidos (sem dependência circular) e injetada no `TOrderService` pela composição. O
  `Send` chama a fila na mesma transação com os itens principais que estavam pendentes. **Sem setor
  ativo na filial, nada é gerado** (PR-03). Item cuja categoria não tem setor vai num trabalho
  "Produção" sem setor (impressora do caixa). O texto usa a hora local do servidor.
- Rotas: `GET .../print-jobs[?status=open|pending|printed|failed&order_id=&limit=1..200]` (`open` =
  pendentes + falhas, mais antigos primeiro; demais, mais novos primeiro), `GET .../print-jobs/{id}`,
  `POST .../print-jobs/{id}/result {status: printed|failed, error?}` (impresso é final: 409
  `job_already_printed`), `POST .../print-jobs/{id}/reprint` (cópia manual com a marca, uma só vez),
  `POST .../orders/{id}/print {kind}`: `production` reimprime tudo o que foi enviado, por setor
  (409 `nothing_sent`), `bill` (pré-conta; 409 `order_cancelled`) e `receipt` (409 `nothing_paid`).
  A resposta traz a impressora atual do setor (`printer_name`, `printer_host`, `printer_port`).
- Desktop: tela **Impressão** (`Desktop/RhemAliceFood.Desktop.Printing.pas/.dfm`, página 8, grupo
  Gestão, visível com `print_jobs.read` ou `production_sectors.read`), abas Fila, Setores e
  Categorias. Fila com prévia (TMemo em Consolas), Imprimir (F5), Impresso (marca sem imprimir) e
  Reimprimir; "Automático" consulta a fila a cada 5 s e imprime um pendente por vez. Impressora do
  caixa (pré-conta, comprovante e itens sem setor) e o "Automático" ficam em
  `%LOCALAPPDATA%\RhemAliceFood\Desktop\printing.txt`. `Desktop.EscPos`: ESC @, página 850, texto,
  avanço e corte; envio RAW pelo spooler do Windows ou TCP (`System.Net.Socket`, 5 s). O `.dfm` foi
  gerado por script, mas é texto normal. Captura: `python scripts/test-printing-desktop.py`
  (`build/evidence/printing`).
- Migração 015: `utc_now()` devolvia a hora **local** com sufixo Z (o `CAST` para `TIMESTAMP` sem
  fuso desfazia o `AT TIME ZONE 'UTC'`). Todo `created_at`/`updated_at` preenchido por gatilho desde
  a 001 estava adiantado/atrasado pelo fuso (−3 h aqui). A 015 corrige a função; **os registros já
  gravados não foram convertidos** (bancos beta). O teste de impressão compara com o UTC real.
- Não testado com impressora física (nem rede nem spooler): só prévia e o envio ESC/POS em teste de
  unidade dos bytes. Não há tela para pedir pré-conta/comprovante a partir de Pedidos (só pela API);
  fica para a próxima rodada de telas.
- **Para a Fase 8:** `kind` `fiscal` (DANFE NFC-e) entra na mesma fila; ampliar o CHECK de
  `print_jobs.kind` numa migração nova.

### Fase 7 — Rachar conta e senha
- Pagamento vinculado a itens (`payment_items`), divisão igual (FC-05), senha do pedido.

**Feito (como ficou):**
- Migração 016: `order_counters.last_call` (senha do dia, no mesmo contador do número),
  `orders.call_number` VARCHAR(10), `payment_items` (pagamento, item principal, quantidade e parte
  do valor).
- Regras puras: `TOrderRules.Split` (1..99 partes, centavos que sobram na primeira) e
  `TOrderRules.ItemsShare` (valor dos itens × total ÷ subtotal: taxa de serviço, entrega e desconto
  rateados pelo subtotal, meio centavo para cima, limitado ao que falta pagar). Testes em
  `tests/delphi/RhemAliceFood.Split.Tests.pas`. O rateio é pelo subtotal, então item isento da
  taxa de serviço também carrega a parte proporcional da taxa (decisão simples; rever se o
  responsável pedir).
- `POST .../orders/{id}/split {parts?, items?: [{item_id, quantity?}]}` (orders.read, só calcula):
  `total_parts`/`balance_parts` (FC-05) e, para os itens, `items` com a parte de cada um,
  `items_cents` (soma das linhas, com adicionais) e `suggested_cents`. Pedido cancelado: 409.
- Pagamento: `items: [{item_id, quantity?}]` opcional. Só item principal não cancelado (adicionais e
  inclusos vão juntos); repetido, quantidade fora de 1..qtd: 422 `invalid_field:items`; item de
  outro pedido: 422 `invalid_reference:items`; quantidade acima do que falta quitar: 409
  `item_already_paid`. O **valor continua o informado** (pode ter gorjeta ou ser parcial); os itens
  só ficam registrados. O item no pedido traz `paid_quantity`; o pagamento traz `items`.
- Senha: balcão e retirada recebem a próxima senha do dia na abertura; `call_number` na abertura ou
  em `details` (até 10 caracteres) troca por outra (ex.: número do pager) sem consumir a sequência.
  Sai como "SENHA n" na comanda de produção e na pré-conta.
- Desktop Pedidos: senha no cabeçalho do pedido; grade de itens com marcação; no painel lateral,
  "Dividir em N" (mostra as partes do que falta e preenche a primeira), "Valor dos itens marcados"
  (preenche o valor sugerido e o próximo "Receber" quita esses itens) e botões Pré-conta e
  Comprovante (vão para a fila da tela Impressão). Captura: `python scripts/test-split-desktop.py`.
- Fora: "taxas e descontos na tela de pagamento" já existiam no fechamento; estorno de pagamento
  continua sem existir.

### Fase 8 — NFC-e completa
- Estender `IFiscalProvider`: `Emit`, `BuildOffline` (contingência tpEmis 9), `Transmit`,
  `Consult`, `Cancel`, `Invalidate`. Preencher a nota seguindo `AlimentarNFCe` do exemplo
  oficial: `trunk2/Exemplos/ACBrDFe/ACBrNFe/Delphi/Frm_ACBrNFe.pas`, r49437, baixe por HTTP
  `!svn/bc/49437/...`. Classes em `Fontes/ACBrDFe/ACBrNFe/Base/ACBrNFe.Classes.pas`.
- Serviço `FiscalDocuments`: reservar o número em transação curta
  (`establishment_fiscal.nfce_next_number`); resolver a tributação de cada item com COALESCE
  (`product_fiscal` → perfil do produto → perfil padrão; origem padrão 0, PIS/COFINS 49);
  enviar fora da transação. Em falha de comunicação, gerar em contingência offline e guardar
  o XML; rejeição grava o código e o motivo. Desconto rateado em `vDesc`; taxa de serviço e
  entrega em `vOutro`; pagamentos com o `fiscal_code` da forma e `vTroco`.
- Rotas: `POST .../orders/{id}/nfce`, `GET .../fiscal/documents[?status=]`,
  `GET .../fiscal/documents/{id}` (+`/xml`), `POST .../fiscal/documents/{id}/consult`,
  `/retransmit`, `/cancel` (justificativa ≥ 15), `POST .../fiscal/invalidations`.
- Ligar `OrderPaidHook` (`Api.Controllers.Orders`) para emitir quando `nfce_enabled`. Hoje o
  gancho existe, mas não está registrado. Ao registrar, **logue** a exceção em vez de
  engolir.
- Teste: com o certificado autoassinado, a emissão cai em contingência com XML assinado e
  válido no XSD. Homologação real fica a cargo do responsável.

### Telas do Desktop

- **Caixa** (`Desktop/RhemAliceFood.Desktop.Cash.pas/.dfm`, página 6, menu "Caixa" no grupo
  Principal, visível com `cash.operate`): consulta `cash-sessions/current` (404 = fechado),
  abre com saldo inicial, lança suprimento ou sangria com motivo, fecha às cegas com um
  `TStringGrid` (uma linha por forma ativa que não é fiado; em branco conta zero) e, depois de
  fechar, mostra esperado, contado e diferença por forma. `TApiClient.PostAction` faz POST de
  ação com If-Match e resposta 200. Ctrl+1..6 não cobre a página 6.
- **Pedidos** (`Desktop/RhemAliceFood.Desktop.Orders.pas/.dfm`, página 7, visível com
  `orders.read`): um `TTabControl` com uma aba por pedido em andamento (abertos, em fechamento e
  retirada/entrega pagas que não terminaram). Novo pedido (tipo, mesa, cliente buscado por
  nome/telefone, endereço, região, observação, "finalizar ao pagar"); lançar itens do cardápio
  do canal (`menu-view`), cancelar item (motivo se enviado), enviar, mudar etapa, fechar com
  desconto e taxa de serviço, reabrir, receber (fiado usa o cliente do pedido) e cancelar. O
  `.dfm` foi gerado por script (`scratchpad`), mas é texto normal e abre no designer.
  Não tem: edição de `details` depois de aberto, entregador, transferência de mesa, pessoas,
  botões de pré-conta/comprovante (a API `POST .../orders/{id}/print` já existe).
  Complementos (Fase 5): card "Personalizar" com `TRhemDataGrid` (pergunta, escolha, adicional,
  qtde.); Adicionar/Retirar (ou duplo clique) mudam a quantidade da escolha focada, até o
  `max_quantity` da pergunta. O servidor valida mínimos e máximos no lançamento.

## Dados de demonstração

`build\delphi\RhemAliceFood.AdminTool.exe sample` (confirmar digitando `CARREGAR EXEMPLO`)
carrega o restaurante fictício "Sabor da Casa" (empresa, 2 filiais, catálogo, cardápios, preços,
mesas) pela migração `Infrastructure.Migrations.SampleData`, com histórico próprio. Use depois de
recriar o banco. Não cria usuários: o primeiro acesso pede o administrador.

## Pendências conhecidas (fora das fases)

- `RhemAliceFood.Server.dproj` sem os caminhos do ACBr: compilar pela IDE falha; pelo script
  funciona.
- Build oficial (`build\delphi`) refeito e banco real (`%LOCALAPPDATA%\RhemAliceFood`)
  migrado da 007 para a 010 em 2026-11-30, com ensaio antes numa cópia, e para a 011 no mesmo
  dia (bancos ainda são beta). A 012 (Fase 4) foi aplicada no banco real em 2026-11-30, sem backup (pedido do responsável; banco beta). Backups: `RHEMALICE-FOOD.pre-011.20261130-093952.fdb.bak`,
  `RHEMALICE-FOOD.pre-010.20261130-092117.fdb.bak` e `rhemalice-food.pre-consumer.fdb.bak`.
  013 a 018 aplicadas no banco real em 2026-12-01 (a 018 é da Fase 9.2, ver `pwa-phase-handoff.md`) (build oficial refeito com os apps fechados,
  servidor iniciado uma vez; `schema_migrations` conferido numa cópia).
  **A cada migração nova:** feche o app, refaça o build oficial e suba o servidor uma vez
  (ele aplica as migrações ao iniciar). Um servidor antigo recusa banco com migração mais nova.
- Taxa de serviço por filial (`establishments.service_fee_bps`) ainda sem tela ou rota de edição.
- IBS/CBS ainda não entra no XML (o perfil já tem os campos).
