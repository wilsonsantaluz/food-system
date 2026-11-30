# Proposta de regras: comandas, pedidos, caixa e pagamentos (D9)

- **Status:** PROPOSTA — **não aprovada**. Nada aqui é regra de negócio até o responsável
  marcar a decisão na seção final. Itens aprovados passam para `business-rules.md`.
- **Data:** 2026-11-30
- **Base:** decisões D9/D10 (`architecture/progress.md`), `business-rules.md`,
  `requirements.md`, cadastros existentes (mesas, ambientes, cardápios, preços por canal).

Cada regra traz a **recomendação** (o que será implementado se aprovada como está) e,
quando há escolha real, as **alternativas**. O código entre colchetes (ex.: `[CM-03]`)
serve para aprovar, recusar ou alterar item a item.

## 1. Escopo da primeira versão

- `[ES-01]` **Atendimento de salão por mesa** (comanda de mesa), operado pelo Desktop e
  pelo React em tablets/celulares do garçom.
- `[ES-02]` **Balcão/retirada** como comanda sem mesa, no mesmo fluxo.
- `[ES-03]` **Fora da v1:** delivery (endereços, taxa de entrega, motoboy), reservas,
  estoque/ficha técnica, comissão de garçom, programa de fidelidade, integração TEF
  (maquininha integrada). Ficam registrados como próximos módulos.

## 2. Conceitos

| Termo | Proposta |
|---|---|
| **Comanda** | Conta aberta de consumo. Tem número sequencial **por estabelecimento e por dia de operação**, canal (`salon` ou `counter`), mesa (opcional), responsável que abriu, estado e itens. |
| **Item** | Produto lançado na comanda, com quantidade, **preço unitário congelado**, observação e estado. |
| **Envio à produção** | Itens lançados são agrupados num "pedido" enviado à cozinha/bar (impressão ou tela). |
| **Conta** | Fechamento da comanda: subtotal, taxa de serviço, descontos, acréscimos e total. |
| **Pagamento** | Uma ou mais formas de pagamento que quitam a conta. |
| **Caixa** | Período de movimento de um operador num ponto de caixa, com abertura, sangrias/suprimentos e fechamento. |

## 3. Comanda e mesa

- `[CM-01]` Uma mesa pode ter **uma comanda aberta por vez** (recomendado).
  - Alternativa A: várias comandas na mesma mesa (uma por cliente).
- `[CM-02]` Abrir comanda exige mesa **ativa** e sem comanda aberta; registra quem abriu,
  quando e (opcional) número de pessoas.
- `[CM-03]` Estados: `open` (aceita itens) → `closing` (conta emitida, itens bloqueados) →
  `paid` (quitada) → `closed`. Também `cancelled` (sem itens cobrados).
  `closing` pode voltar para `open` com permissão.
- `[CM-04]` Numeração: sequencial por estabelecimento que **reinicia a cada dia de operação**
  (ex.: 1, 2, 3…), mais o UUID interno.
  - Alternativa: sequência contínua, sem reinício.
- `[CM-05]` Transferir **comanda inteira** para outra mesa livre: permitido, auditado.
- `[CM-06]` Transferir **itens** entre comandas abertas: permitido com permissão
  `orders.transfer`, auditado (origem, destino, quem, quando).
- `[CM-07]` **Juntar mesas**: a comanda de uma mesa é unida à de outra (itens migram,
  a de origem é encerrada como `merged`).
- `[CM-08]` Comanda aberta não expira sozinha; o fechamento do dia de operação lista as
  comandas abertas e exige decisão (transferir, fechar ou cancelar).

## 4. Itens

- `[IT-01]` O item só pode ser de **produto ativo, disponível na filial e presente em
  cardápio ativo do canal** (mesma regra do `menu-view`).
- `[IT-02]` **Preço congelado no lançamento**: o valor do item é o preço vigente no momento
  em que foi lançado. Mudanças de preço depois não alteram comandas abertas.
  - Alternativa: recalcular no fechamento.
- `[IT-03]` Produto **sem preço vigente não pode ser lançado** (nunca vale zero por omissão).
- `[IT-04]` Quantidade inteira ≥ 1 na v1.
  - Alternativa: quantidade fracionada (ex.: 0,350 kg) para produtos por peso — exige
    definir unidade e arredondamento. Recomendado deixar para depois.
- `[IT-05]` Observação livre por item (até 140 caracteres), sem alterar preço.
  Adicionais com preço (ex.: "+ bacon") ficam para uma versão com "complementos".
- `[IT-06]` Estados do item: `pending` (lançado, não enviado) → `sent` (enviado à
  produção) → `delivered` (opcional). Também `cancelled`.
- `[IT-07]` **Cancelamento de item:**
  - `pending`: o próprio garçom cancela, sem motivo.
  - `sent` ou depois: exige permissão `orders.cancel_item` **e motivo** obrigatório; gera
    aviso de cancelamento para a produção; fica na auditoria com o valor.
- `[IT-08]` Itens nunca são apagados: cancelados continuam visíveis na comanda e na auditoria.

## 5. Envio à produção (cozinha/bar)

- `[PR-01]` O garçom lança vários itens e **envia** de uma vez; cada envio vira um pedido
  numerado para a produção.
- `[PR-02]` Destino da produção por **categoria** (ex.: Bebidas → bar, Pratos → cozinha).
  Precisa de um cadastro novo "setor de produção" na categoria.
- `[PR-03]` v1: impressão do pedido por setor **ou** apenas listagem na tela; a tela de
  cozinha (KDS) com status fica para depois.
  - **Precisa de decisão:** o cliente usa impressora térmica por setor hoje?
- `[PR-04]` Reenvio/reimpressão: permitido, marcado como "REIMPRESSÃO".

## 6. Conta e fechamento

- `[FC-01]` Subtotal = soma dos itens não cancelados (centavos, inteiros).
- `[FC-02]` **Taxa de serviço** configurável por estabelecimento (padrão **10%**), aplicada
  sobre o subtotal, **opcional para o cliente**: pode ser removida no fechamento, ficando
  registrado quem removeu.
  - Arredondamento: meio centavo para cima, sobre o valor total da taxa.
  - Alternativa: sem taxa de serviço na v1.
- `[FC-03]` **Couvert** (artístico/por pessoa): fora da v1, salvo se o cliente usar hoje.
- `[FC-04]` **Desconto** em valor ou percentual, sobre a conta (não por item na v1):
  - até um limite por perfil (ex.: garçom 0%, caixa 5%, gerente sem limite);
  - acima do limite, exige autorização de um usuário com permissão `orders.discount`
    (login e senha na hora) e motivo.
- `[FC-05]` **Divisão da conta**: dividir o total em N partes iguais para pagamento
  (centavos restantes vão para a primeira parte). Divisão por itens fica para depois.
- `[FC-06]` "Pré-conta" (impressão para conferência na mesa) leva a comanda a `closing`.
- `[FC-07]` Total nunca negativo; desconto não pode ultrapassar o subtotal.

## 7. Pagamentos

- `[PG-01]` Formas na v1: **dinheiro, Pix, cartão de débito, cartão de crédito** e
  **vale-refeição**. Cada forma é um cadastro (ativa/inativa) por empresa.
- `[PG-02]` Cartões e Pix são **registrados manualmente** (valor e, opcionalmente, NSU/
  código de autorização); a máquina de cartão continua separada (sem TEF na v1).
- `[PG-03]` **Vários pagamentos** na mesma conta, até quitar o total. Pagamento parcial
  mantém a comanda em `closing` com saldo devedor.
- `[PG-04]` **Troco** apenas em dinheiro: pago em dinheiro acima do saldo gera troco;
  nas demais formas o valor não pode exceder o saldo.
- `[PG-05]` Estorno de pagamento antes do fechamento definitivo: permissão
  `payments.refund` + motivo; depois do documento fiscal emitido, segue o fluxo fiscal.
- `[PG-06]` Todo pagamento é **idempotente** (chave enviada pelo cliente) para evitar
  lançamento duplicado em reenvio por falha de rede (RNF-05).

## 8. Caixa

- `[CX-01]` Pagamentos só podem ser registrados com **caixa aberto** pelo operador.
- `[CX-02]` Abertura com valor de fundo de troco; **sangria** e **suprimento** com motivo.
- `[CX-03]` Fechamento: o operador informa os valores contados por forma de pagamento; o
  sistema mostra a diferença em relação ao esperado. **Fechamento cego** (o operador não vê
  o esperado antes de informar) é recomendado.
- `[CX-04]` Um caixa por operador por vez; vários caixas por estabelecimento simultâneos.
- `[CX-05]` "Dia de operação" do estabelecimento: aberto pelo gerente, fechado quando não
  houver comandas abertas nem caixas abertos (define a numeração de `[CM-04]`).

## 9. Documento fiscal (D10)

- `[FI-01]` A emissão de NFC-e fica com o **NFEServer** (serviço fiscal independente, com
  contingência e reenvio próprios). O RhemAlice-Food envia a venda **depois que a comanda
  é quitada**, fora da transação do pagamento, e guarda o protocolo/status retornado.
- `[FI-02]` Falha ou indisponibilidade do NFEServer **não bloqueia** o fechamento: a venda
  fica com status fiscal "pendente" e é reenviada (saída transacional / outbox).
- `[FI-03]` Emissão automática ou por pedido do cliente (CPF na nota): **precisa de
  decisão** e do contrato REST do NFEServer, ainda não disponível.
- `[FI-04]` Regras tributárias (CFOP, NCM, CST/CSOSN) **não** fazem parte desta proposta;
  exigem cadastro fiscal do produto e validação do contador.

## 10. Permissões e auditoria

Novas permissões (escopo **estabelecimento**), concedidas por perfil como as atuais:

| Permissão | Uso |
|---|---|
| `orders.read` / `orders.write` | ver; abrir comanda, lançar e enviar itens |
| `orders.transfer` | transferir itens/comanda, juntar mesas |
| `orders.cancel_item` | cancelar item já enviado |
| `orders.discount` | conceder desconto acima do limite do perfil |
| `orders.close` / `orders.reopen` | emitir conta; reabrir comanda em `closing` |
| `payments.write` / `payments.refund` | registrar e estornar pagamentos |
| `cash.operate` / `cash.manage` | abrir/fechar o próprio caixa; ver e fechar caixas e o dia |

- `[AU-01]` Auditoria obrigatória (quem, quando, valor, motivo) para: cancelamento de item
  enviado, desconto, remoção da taxa de serviço, transferência, reabertura, estorno,
  sangria/suprimento e diferenças de caixa.
- `[AU-02]` Valores sempre em centavos `BIGINT`; nenhuma regra usa ponto flutuante.

## 11. Concorrência e operação

- `[OP-01]` Vários garçons na mesma comanda ao mesmo tempo: lançamentos são somados
  (sem conflito); alterações de estado (fechar, transferir, cancelar) usam controle de
  versão (`If-Match`) e falham com 412 se a comanda mudou.
- `[OP-02]` Todas as operações acontecem na rede local, sem internet (RNF-06). O
  aplicativo do garçom não guarda pedidos offline na v1: sem conexão com o servidor, avisa
  e não lança.

## 12. Decisões para o responsável

Marque cada item: **[A]** aprova como recomendado · **[X]** alternativa (indicar qual) ·
**[N]** fora da v1 · **[?]** precisa conversar.

| Código | Decisão | Marque |
|---|---|---|
| ES-01..03 | Escopo v1: salão por mesa + balcão; delivery/TEF/estoque fora | |
| CM-01 | Uma comanda aberta por mesa | |
| CM-04 | Numeração reinicia a cada dia de operação | |
| CM-05..07 | Transferir comanda/itens e juntar mesas | |
| IT-02 | Preço congelado no lançamento | |
| IT-04 | Quantidade inteira na v1 | |
| IT-07 | Cancelamento após envio com permissão e motivo | |
| PR-02 | Setor de produção por categoria | |
| PR-03 | Impressão por setor na v1? (impressora térmica existente) | A (opcional por estabelecimento) |
| FC-02 | Taxa de serviço 10% opcional, configurável | A |
| FC-04 | Limite de desconto por perfil + autorização acima | |
| FC-05 | Divisão igual da conta | |
| PG-01 | Formas: dinheiro, Pix, débito, crédito, vale-refeição | |
| PG-02 | Sem TEF na v1 (registro manual) | |
| CX-01..05 | Caixa obrigatório para receber; fechamento cego; dia de operação | |
| FI-01..03 | NFC-e via NFEServer após quitação; emissão automática ou a pedido? | Alterado: ver 12.1 |
| OP-02 | Sem lançamento offline na v1 | |

## 12.1 Respostas do responsável (2026-11-30)

- **PR-03:** impressão por setor **opcional**, configurável por estabelecimento (há clientes
  com impressora térmica por setor e clientes sem impressora).
- **FC-02:** taxa de serviço **aprovada** (o cliente usa).
- **FI-01..03 (substitui D10):** o NFEServer **não** será usado como serviço separado; a
  emissão fiscal é incorporada a este projeto como provider da Infrastructure
  (`fiscal-integration-plan.md`). NFC-e **parametrizável por estabelecimento**; quando
  ativada, é emitida **imediatamente** ao quitar a comanda. CPF é opcional: sem CPF a nota
  sai para consumidor final.
- Demais itens da tabela: aguardam marcação.
- Cardápio (importação do Consumer): um produto por tamanho; pizza meio a meio cobra a
  **média** dos sabores; preço do delivery igual ao do salão por enquanto; produtos podem ser
  marcados como isentos da taxa de serviço (`service_fee_exempt` em `product-fiscal`).

## 13. Ordem de implementação sugerida (após aprovação)

1. Comanda e itens (abrir, lançar, enviar, cancelar, transferir) + permissões e auditoria.
2. Envio à produção (pedido por setor; impressão se aprovada).
3. Conta (taxa, desconto, divisão) e pré-conta.
4. Caixa e pagamentos (com idempotência).
5. Saída fiscal para o NFEServer quando o contrato REST estiver disponível.

Cada passo é um módulo pelo `architecture/module-development-guide.md`, com testes DUnitX e
de API antes de seguir para o próximo.
