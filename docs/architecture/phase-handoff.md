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
| 1 Caixa | **próxima** | |
| 2 Formas de pagamento e fiado | pendente | |
| 3 Clientes | pendente | |
| 4 Delivery e retirada | pendente | |
| 5 Complementos e perguntas | pendente | |
| 6 Impressão por setor | pendente | |
| 7 Rachar conta e senha | pendente | |
| 8 NFC-e: emissão, consulta, retransmissão, cancelamento, inutilização | pendente | |
| Telas: Desktop (pedidos em abas, caixa) e React (garçom) | pendente | |

## Como compilar e testar

- Build isolado, sem fechar o app do usuário. No Git Bash:
  `export RHEMALICE_FOOD_BUILD_DIR="<scratchpad>\full"` e depois `cmd //c "scripts\\build-delphi.cmd"`.
  O build oficial (`scripts\test-delphi.cmd` sem a variável) exige o Desktop fechado.
- DUnitX: `scripts\test-delphi.cmd` (núcleo 65, Desktop 38).
- API (Python, com a mesma variável): `scripts/test-*.py`: contracts, security-api,
  organization-api, catalog-api, sample-data, server-infra, fiscal-api, orders-api.
  Cada teste sobe o servidor num diretório temporário. Nunca use o banco real.
- `test-sample-data.py` confere o número da última migração. Atualize a cada migração nova.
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
- `TMigration.New` recebe *open array*: não concatene arrays (`[...] + F()`). Use INSERT
  com `SELECT ... UNION ALL`.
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

### Fase 3 — Clientes
- Recursos `customers` (empresa: nome, telefones, CPF/CNPJ validado, e-mail, observação,
  limite de fiado) e `customer-addresses` (CEP, logradouro, número, complemento, bairro,
  cidade, UF, referência, principal, região de entrega).
- `customer_ledger` (crédito e débito, saldo, pedido, pagamento, quem). Busca por telefone e
  nome.

### Fase 4 — Delivery e retirada
- `orders.channel` ganha `pickup` e `delivery` (migração: ampliar o CHECK). Campos de
  entrega no pedido: cliente, endereço copiado, região, taxa, tempo estimado, agendado_para,
  entregador (usuário), observação, atendente.
- Recurso `delivery-zones` (filial: descrição, taxa, tempo estimado, ativa).
- Etapas: `order_stages` (`started|preparing|ready|dispatched|delivered|picked_up`) com
  horário e usuário; `POST .../orders/{id}/stage`. Opção "finalizar ao pagar".
- Taxa de entrega entra no total (como a taxa de serviço) e fica fora da base da taxa de
  serviço.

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

### Fase 7 — Rachar conta e senha
- Pagamento vinculado a itens (`payment_items`), divisão igual (FC-05), senha do pedido.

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

## Pendências conhecidas (fora das fases)

- `RhemAliceFood.Server.dproj` sem os caminhos do ACBr: compilar pela IDE falha; pelo script
  funciona.
- Build oficial em `build\delphi` desatualizado desde o ACBr; o banco real
  (`%LOCALAPPDATA%\RhemAliceFood`) ainda está na migração 007 (com o cardápio do Consumer
  importado e backup `rhemalice-food.pre-consumer.fdb.bak`).
- Taxa de serviço por filial (`establishments.service_fee_bps`) ainda sem tela ou rota de edição.
- IBS/CBS ainda não entra no XML (o perfil já tem os campos).
