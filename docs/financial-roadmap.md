# Módulo financeiro — diretrizes e roteiro

Guia de trabalho das próximas sessões. O levantamento que o justifica está em
[proposals/financial-module-survey.md](proposals/financial-module-survey.md): leia só a seção da
fase em andamento.

**Como retomar:** ver a tabela "Situação", pegar a primeira fase não concluída, seguir os passos
dela e atualizar a tabela ao terminar.

## Situação

| Fase | Assunto | Estado |
|---|---|---|
| F1 | Fiado e formas de pagamento | Fiado **suspenso**; falta só a tela Desktop de formas de pagamento |
| F2 | Categorias e contas a pagar | Web **feita**, aguardando validação |
| F3 | Taxas, prazos e contas a receber de cartão e Pix | Web **feita**, aguardando validação |
| F4 | Relatórios e DRE simplificado | Web **feita**, aguardando validação |

Base no início: versão 0.9.38 publicada; última migração `042_fiscal_reissue`.

## Diretrizes

Valem as invariantes do `AGENTS.md`. Específicas do financeiro:

- Contexto **Financial** (ADR-0028); fiado continua em People, onde já está.
- Dinheiro em centavos (Int64); taxas em pontos-base; parcelas somam exatamente o total.
- Nada se apaga: cancelamento e estorno são registros novos ligados ao original, com autor e motivo.
- Quem recebe ou paga em dinheiro precisa de caixa aberto; o movimento entra na mesma transação.
- Toda gravação de dinheiro é idempotente.
- Categorias e fornecedores por empresa; títulos e recebimentos por filial.
- Migrações novas a partir da 043; nunca editar as publicadas nem recriar o banco de demonstração.
- Tela nova primeiro na web (2026-12-08); o responsável decide depois se compensa fazer no Desktop.
  CRUD sem modal.
- Rota nova com escrita entra também em `src/web/src/shared/api/proxyRules.ts`.
- Consumer é só referência funcional: nada de código, textos ou layout copiados.

## F1 — Fiado e formas de pagamento

**2026-12-08:** o responsável suspendeu o fiado (provavelmente não vai usar; contas a receber
cobre a necessidade). Não fazer as fatias 2 a 4 nem retomar o assunto sem pedido. A tela web da
fatia 1 ficou fora do menu. Reavaliar o tratamento do fiado ao desenhar a F3.

Já existe: limite e débito no pagamento; `GET /v1/companies/{c}/customers/{id}/account`;
`POST /v1/establishments/{e}/customers/{id}/receipts` (exige caixa, idempotente); caso de uso
`Application.People.ReceiveCustomerPayment`; tabela `customer_ledger`; CRUD de
`/v1/companies/{c}/payment-methods`.

Fatias, nesta ordem, cada uma testada e commitada:

1. **Receber pela web:** lista de clientes com saldo, limite, percentual usado e total geral
   (conferir se a API já entrega o saldo na lista; senão, criar a consulta); extrato; receber
   parcial ou total. **Feita:** `GET /v1/companies/{c}/customer-accounts` e tela
   `/admin/gestao/fiado`; o teste de tela é `test-web-registrations.py WebCustomerAccounts`.
   Não verificado: aparência no tema escuro e em tela estreita; extrato mostra só os 200 últimos.
2. **Dívida manual:** débito sem pedido, respeitando o limite, com motivo obrigatório e permissão.
3. **Estorno:** de recebimento (sai do caixa) e de dívida manual. Débito vindo de pedido não se
   estorna por aqui. Precisa de coluna que ligue o estorno ao lançamento original.
4. **Desktop:** tela "Fiado" com as mesmas ações.
5. **Formas de pagamento:** cadastro na web (**feito**) e no Desktop (pendente).

Pronta quando: o cliente quita parcial e total pela tela, o caixa fecha certo e o estorno devolve
o saldo. Testes: `scripts/test-customers-api.py`, `test-cash-api.py`, `test-split-api.py` e o
passo novo em `test-web-registrations.py`.

## F2 — Categorias e contas a pagar

`financial_categories` (dois níveis, receita/despesa, grupo de DRE repassado às filhas),
`payables` e `payable_payments` (baixa parcial, desconto, juros, multa, estorno). Parcelamento e
repetição criam os títulos na hora. Pagamento pelo caixa aparece no fechamento. Filtros: abertos,
vencidos, pagos, período, categoria, fornecedor; totais. Fornecedor ganha endereço.

**Feito:** categorias (`/admin/gestao/categorias-contas`, migração 043) e contas a pagar
(`/admin/gestao/contas-pagar`, migração 044). Pagamento na forma Dinheiro sai do caixa de quem paga
como sangria; o estorno volta como suprimento. Testes: `scripts/test-payables-api.py` e
`test-web-registrations.py WebPayables`.

Fornecedor tem um endereço opcional (migração 047), preenchido à mão.

Dados de partida (migração 054): o plano de contas do Consumer (10 despesas e 2 receitas principais,
com 62 subcategorias e o grupo do DRE nas principais) entra nas empresas existentes, só no que ainda não houver,
e nas empresas novas por gatilho. Vendas não são categoria: vêm dos pedidos. A migração também completa
unidades (UN, KG, L, POR...) e categorias de cardápio (Entradas, Pratos Principais, Lanches, Porções, Bebidas,
Sobremesas) das empresas existentes; empresa criada depois delas não recebe essas duas listas. Teste:
`scripts/test-default-data-api.py`.

Em aberto: as listas de categoria e
fornecedor da tela trazem só os 100 primeiros; aparência no tema escuro e em tela estreita não
verificada.
A linha de base R3 subiu para 55 (autorizado): contas a pagar usa o repositório do caixa.

## F3 — Contas a receber

`card_fee_rules` (forma, bandeira e adquirente opcionais, faixa de parcelas, taxa, dias, vigência)
e `receivables` gerados dos pagamentos que não são dinheiro nem fiado, uma linha por parcela, com
data prevista e efetiva. Lançamento manual de outras receitas. Estorno cancela o recebível. Prever
bandeira vazia vinda da maquininha.

**Feito:** `/admin/gestao/taxas` e `/admin/gestao/contas-receber` (migração 045). Os recebíveis são
atualizados quando a lista é consultada (a F4 precisa chamar a mesma atualização); só entram vendas
feitas depois da migração. Parcelas seguintes caem de 30 em 30 dias. Receber é conferir o depósito e
não mexe no caixa, inclusive em outra receita recebida em dinheiro. Testes:
`scripts/test-receivables-api.py`, `test-card-payments-api.py` (estorno) e
`test-web-registrations.py WebReceivables`.

## F4 — Relatórios

A pagar, a receber, fluxo de caixa, despesas por categoria, recebimentos por forma, taxas de cartão
e DRE anual por mês com exportação. Teste obrigatório no DRE: custo reduz o lucro e a margem nunca
passa de 100%. Custo da mercadoria só se o estoque tiver custo confiável; senão, omitir e avisar.

**Feito:** `/admin/gestao/resultado` (migração 046): DRE anual por mês, fluxo, despesas e receitas por
categoria, vendas e taxas por forma, exportação CSV. A pagar e a receber ficam nas próprias telas.
Custo da mercadoria entra pelas contas a pagar (o do estoque foi omitido e a tela avisa). Testes:
`scripts/test-receivables-api.py` e `test-web-registrations.py WebReceivables`.

Em aberto: impressão; vendas anteriores à 045 não têm taxa nem depósito no fluxo.

## Decisões pendentes

Valem as recomendações até o responsável dizer o contrário.

| # | Assunto | Recomendação | Necessária em |
|---|---|---|---|
| D2 | Títulos por filial | Sim | F2 |
| D4 | Meses gerados na repetição | Quantidade informada; sugerir 12 | F2 |
| D3 | Taxa por parcelas e adquirente | Sim | F3 |
| D5 | Vencimento e bloqueio por atraso no fiado | Não na primeira versão | F1 |

## Cada entrega

1. Compilar (`scripts\build-delphi.cmd`), testes do impacto, `python scripts/check_architecture.py`.
2. Commit na `main` por fatia. Push e publicação da versão só quando o responsável pedir.
3. Atualizar a tabela "Situação" e anotar o que não foi verificado.

## Fora do financeiro, ainda em aberto

- Teste de cancelamento e estorno no Smart TEF real (com o responsável).
- Confirmar com o usuário que o erro `menu_id` não voltou na 0.9.38.
- Gerar novos tokens do Smart TEF antes de produção.
