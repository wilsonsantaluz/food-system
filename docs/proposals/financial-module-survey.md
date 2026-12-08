# Módulo financeiro — levantamento e plano

- **Status:** PLANO. Nada foi implementado; aguarda as decisões da seção 5.
- **Data:** 2026-12-08
- **Referência:** Consumer 16.4.3.2 (RAL Tecnologia), usado só como benchmarking funcional.

## 1. Fonte e limites

| Item | Valor |
|---|---|
| Instalação | `C:\Program Files (x86)\RAL Tecnologia\Consumer` |
| Banco em uso | `%LOCALAPPDATA%\RAL Tecnologia\CreateInstall\CONSUMER.FDB` (Firebird; serviço local 4.0.2) |
| Banco vazio de instalação | `...\Consumer\Arquivos\CONSUMER.FDB` |
| Configuração | `Consumer.exe.config` e demais `*.config` em `Arquivos` (localizados, não abertos) |

Método: cópia do arquivo aberta pelo Firebird embarcado do projeto, só leitura de estrutura
(colunas, chaves, nomes de gatilhos), cadastros de fábrica, permissões e nomes de parâmetros. A
cópia foi apagada. Nenhum dado pessoal, credencial ou valor comercial foi extraído, e nenhum
executável ou código do Consumer foi inspecionado.

**Telas:** conferidas por capturas enviadas pelo responsável (formas de pagamento, categorias,
fornecedores, contas a pagar e a receber, fiado e DRE). A base quase não tem movimento, então
baixa, estorno e totais não foram vistos funcionando (seção 6).

## 2. Como o Consumer trata o financeiro

Menu Financeiro (pelas permissões): Formas de Pagamento, Categoria de Contas, Fornecedores,
Contas a Pagar, Contas a Receber e Conta Corrente (Fiado).

### 2.1 Formas de pagamento
- Cadastro: descrição, ativa, código fiscal (tPag), on-line, de sistema, credenciadora.
- De fábrica: Dinheiro, Cheque, Crédito, Débito, Crédito Loja, vales (alimentação, refeição,
  presente, combustível), Pix manual e on-line, depósito, transferência, fidelidade e as
  on-line de marketplaces.
- Bandeira é cadastro próprio (no banco, "operadora de cartão"): Visa, Mastercard, Amex, Elo,
  Hipercard e outras. Credenciadora/adquirente é outro cadastro (40 empresas, com CNPJ).
- **Taxa e prazo são definidos por forma + bandeira** (percentual e dias), zerados de fábrica.
- Tela: lista de formas e de bandeiras; para a forma escolhida, marca-se quais bandeiras
  vincular, com "dias p/ receber" e taxa em cada uma. Nova forma pede descrição, tipo e
  credenciadora/adquirente; nova bandeira, descrição e identificação fiscal.
- A adquirente é um atributo da forma: taxas diferentes por adquirente exigem formas separadas.
  Não há taxa por faixa de parcelas.
- O pagamento guarda o **percentual de taxa aplicado** e a **data de crédito**, além de NSU,
  autorização, número da parcela, caixa e maquininha.

### 2.2 Categorias de contas
- Dois níveis na tela: categoria principal ou subcategoria de uma principal (árvore).
- O grupo de DRE definido na principal é repassado às subcategorias.
- Tipo: receita ou despesa. Grupos de DRE: Operacional, Outro, Financeiro, Imposto, IR/CSLL.
  **Nenhuma categoria de fábrica vem ligada a um grupo.**
- 59 categorias de fábrica: 3 de receita (vendas, fiado, outras) e, nas despesas, fornecedores,
  predial, pessoal, equipamentos, empréstimos, impostos e administrativo.
- Exclusão lógica (data de exclusão). Regras de bloqueio: a confirmar.

### 2.3 Fornecedores
Nome, razão social, CPF/CNPJ, RG/IE, endereço completo, dois telefones e e-mail; exclusão
lógica. A tela busca o endereço pelo CEP e tem só a aba "Geral", sem histórico financeiro.
O vínculo financeiro é o título a pagar. Não há tabela de compra ligada ao fornecedor.

### 2.4 Contas a pagar
- Lançamento: categoria, fornecedor (ambos com inclusão rápida), descrição, vencimento, valor e
  "salvar e novo" mantendo categoria e fornecedor.
- **Repetir esta conta:** número de repetições e frequência (mensal); os títulos são criados na
  hora. Não há modelo de recorrência separado.
- **Conta paga:** data, descontos, juros/multa e valor pago, no próprio título. Não há histórico
  de pagamentos parciais.
- Filtros: todas, pagas, a pagar, vencidas; período (vencimento, entre outros) com atalhos;
  categoria, fornecedor, descrição; colunas opcionais de desconto e juros.
- Colunas: lançamento, vencimento, categoria, descrição/fornecedor, valor previsto, valor pago,
  data do pagamento e situação.
- O banco prevê competência e conta bancária, que não aparecem no formulário de inclusão. Não há
  vínculo com nota fiscal. O pagamento pode sair do caixa.

### 2.5 Contas a receber
É a **lista dos recebimentos das vendas**, mais lançamentos manuais de "Outras Receitas" (valor,
forma, data do pagamento, data do crédito, operadora, taxa e observação). Não há tabela própria
de títulos a receber.
- Abas Recebimentos e Formas de Pagamento.
- Filtro por data do recebimento, do crédito ou da abertura do pedido; opção de exibir
  operadora/maquininha e dados fiscais.
- Colunas: tipo, pedido, valor previsto, % taxa, valor, forma, pagamento, origem, crédito, caixa,
  situação.
- Há uma só data de crédito: não separa prevista de efetiva, e não há conciliação.

### 2.6 Fiado (conta corrente)
- Lista de clientes com saldo, situação, limite, percentual atingido e total geral; filtros de
  saldo zerado e arquivados, e opção de ocultar os nomes.
- Extrato ao lado: data, histórico, fiado, pago, saldo final, detalhes e **estornar** por linha.
- Ações **Registrar Dívida** (débito manual, sem pedido) e **Registrar Pagamento**.
- No cliente: limite, bloquear venda após o limite, arquivar fiado.
- Não há vencimento; logo, não há bloqueio por atraso. Sem fechamento periódico ou convênio.

### 2.7 Relatórios
Recebimentos (pedidos e fiado), Resumo Financeiro, DRE Simplificado, Histórico do Caixa e Meu
Negócio. O DRE é anual, por mês e total, com exportação para Excel e impressão: receita bruta
(pedidos e outras), impostos e devoluções, receita líquida, custo da mercadoria vendida, lucro
bruto e margem, despesas operacionais, lucro operacional.

No exemplo capturado, o custo aparece negativo e **aumenta** o lucro (receita de 109,59, lucro de
4.488,36, margem acima de 4.000%). A causa não foi apurada; vale como caso de teste para o nosso.

## 3. O que o RhemaFood já tem

| Tema | Hoje | Falta |
|---|---|---|
| Formas de pagamento | Cadastro por empresa na API (código fiscal, referência, troco, fiado) | Tela de cadastro; bandeira, taxa e prazo |
| Fornecedores | Cadastro na API e na web | Endereço; ligar a recebimento de estoque (hoje só o nome em texto) e a contas a pagar |
| Fiado | Limite, débito no pagamento, extrato e recebimento com caixa e idempotência na API | **Telas de extrato e de recebimento**; estorno de lançamento |
| Caixa | Abertura, fechamento por forma, suprimento, sangria | Pagamento de despesa identificado |
| Cartão | Cobrança integrada com NSU, autorização, bandeira, adquirente e parcelas | Previsão de crédito e taxa |
| Contas a pagar, a receber, categorias | Não existem | Tudo |

## 4. Proposta

Implementação própria no contexto **Financial** (ADR-0028), dinheiro em centavos, taxas em
pontos-base, escopo empresa/filial, nada é apagado (cancelamento e estorno ficam registrados) e
migrações novas.

### Modelo
- `financial_categories`: empresa, pai (dois níveis), receita ou despesa, grupo de DRE, ativa.
  Semente própria e curta.
- `payables`: filial, fornecedor, categoria, descrição, documento, emissão, competência,
  vencimento, valor, série e número da parcela, situação (aberto, parcial, pago, cancelado).
- `payable_payments`: uma linha por baixa (valor, desconto, juros, multa, forma, data, vínculo
  com o movimento de caixa, estorno). Resolve o pagamento parcial.
- `card_fee_rules`: forma, bandeira e adquirente opcionais, faixa de parcelas, taxa, dias,
  vigência. Vale a regra mais específica.
- `receivables`: gerado dos pagamentos que não são dinheiro nem fiado (uma linha por parcela),
  com bruto, taxa, líquido, data prevista, data efetiva e situação; também aceita lançamento
  manual. O estorno do pagamento cancela o recebível.
- Fiado continua em `customer_ledger`, sem duplicar em `receivables`.

Parcelamento (uma compra dividida) gera todas as parcelas de uma vez e a soma fecha no centavo.
Recorrência (aluguel, internet) é um modelo que gera os próximos meses, cada título editável.

### Fases

| Fase | Entrega | Pronta quando |
|---|---|---|
| F1 | Fiado (Desktop e web): lista de devedores com saldo, limite e total; extrato; recebimento; dívida manual; estorno. Tela de formas de pagamento | Cliente quita parcial e total pela tela e o caixa fecha certo |
| F2 | Categorias e contas a pagar: parcelas, recorrência, baixa parcial, juros e desconto, estorno, filtros e totais | Título pago pelo caixa aparece no fechamento |
| F3 | Taxas e prazos; contas a receber de cartão e Pix; baixa manual do crédito | Venda gera líquido e data prevista; estorno cancela |
| F4 | Relatórios: a pagar, a receber, fluxo de caixa, despesas por categoria, recebimentos por forma, taxas de cartão e DRE simplificado | Totais batem com os lançamentos |

Depois, se houver demanda: conciliação com extrato da adquirente, contas bancárias com saldo
e convênio empresarial. O custo da mercadoria no DRE depende de o estoque ter custo confiável.

**Riscos:** a bandeira pode vir vazia da maquininha (aconteceu no ensaio com adquirente
simulada), então a regra de taxa precisa de um padrão por forma. Vendas anteriores à F3 não
terão recebíveis, salvo uma carga inicial.

## 5. Decisões

| # | Pergunta | Recomendação |
|---|---|---|
| D1 | Começar pelo fiado (F1), antes de contas a pagar? | Sim: a venda fiado já é possível e hoje não há como receber pela tela |
| D2 | Títulos a pagar por filial ou por empresa? | Por filial; categorias e fornecedores por empresa |
| D3 | Taxa por faixa de parcelas e por adquirente já na F3? | Sim; é onde se ganha do Consumer |
| D4 | Quantos meses gerar na recorrência? | 12 |
| D5 | Vencimento e bloqueio por atraso no fiado? | Não na primeira versão |

## 6. Ainda não visto

Baixa e edição de um título já gravado, estorno em funcionamento, relatórios Resumo Financeiro e
Recebimentos, e regras de exclusão de categorias. Nada disso muda as fases.

O pedido original terminava em "Taxas de cartão", na lista de relatórios; se havia mais seções,
elas não chegaram.
