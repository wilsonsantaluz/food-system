# Estudo: pedidos, caixa e pagamentos do Consumer → plano para o RhemAlice-Food

- **Data:** 2026-11-30
- **Fontes:** prints do fluxo completo de um pedido delivery até a impressão da comanda,
  feitos pelo responsável, e o banco do Consumer 16.4.3.2. O banco foi lido só em uma cópia.
- **Objetivo (pedido do responsável):** o módulo de pedidos do RhemAlice-Food deve ter
  todas estas funções: caixa (abertura e fechamento), pagamentos, delivery, complementos e
  impressão. A NFC-e entra como etapa à parte.

## 1. O que o Consumer faz

| Área | Comportamento observado | Tabelas |
|---|---|---|
| Pedido | Abas com vários pedidos abertos; número sequencial; "Iniciado em / Criado por"; atendente selecionável; observação; pedido agendado; senha; nº de pessoas; origem (Desktop, Comanda Mobile, Cardápio Digital, iFood, Totem) | `PEDIDOS`, `PEDIDOORIGEM`, `PEDIDOSENHA`, `PEDIDOMESAS` |
| Tipos | Entregar no endereço, Retirar no local, Consumir no local (mesa/comanda/balcão) | `TIPOENTREGA`, `DELIVERY` |
| Etapas | Iniciado → Preparando → Pronto → Em Rota → Finalizado, com data e hora de cada uma; opção "alterar para Finalizado/Entregue após pagar" | `DELIVERY` (PREPAROINICIADOEM, SAIUENTREGAEM, ENTREGUEEM, RETIRADOEM...) |
| Itens | Busca por categoria (abas), código, faixa de preço (por tamanho "34,90 – 54,90"); "Adicionar (F11)" ou "Personalizar (Enter)"; adicionais pagos ("Ketchup extra 1,50") e inclusos ("molho incluso") como subitens; tipos: produto, complemento, combo, por tamanho, personalizado (meio a meio), fracionado, serviço | `ITENSPEDIDO` (CODIGOPAI, VALORCOMPLEMENTO, VALORFILHO, CODIGOITEMPEDIDOTIPO), `ITEMPEDIDOTIPO`, `PRODUTODETALHE`, `PRODUTOTAMANHO` |
| Perguntas | "Escolha até 3 adicionais", "Deseja borda recheada?", "Escolha a fruta", com mínimo e máximo de respostas e de quantidade, por produto | `WIZARDPERGUNTAS`, `WIZARDOPCOES`, `WIZARD` |
| Cliente | Localizar ou cadastrar cliente; vários endereços; telefones; CPF/CNPJ; limite de fiado e saldo em conta-corrente | `CONTATOS`, `ENDERECO`, `CONTACORRENTE` |
| Entrega | Taxa por região, com tempo estimado ("Atualizar Taxa"); por CEP ou polígono; entregador; endereço copiado no pedido | `TAXAENTREGA`, `TAXAENTREGACEP`, `TAXAENTREGAPOLIGONO`, `ENTREGADOR` |
| Caixa | Caixa **por usuário**: "Caixa Fechado" → abrir com saldo inicial e observação; saldo atual = inicial + entradas − saídas; fechamento com saldo informado (conferência); o pagamento mostra "Caixa aberto" | `CAIXA` (SALDOINICIAL, SALDOFINAL, SALDOFINALINFORMADO), `CAIXAOPERACAO` (entrada/saída por forma, sangria/suprimento, contas a pagar) |
| Pagamento | Atalhos A-Dinheiro, P-Pix, C-Crédito, B-Débito, D-V.Refeição, F-Fiado, O-Outros; valor com "auto preencher" (falta pagar) e cédulas rápidas (2, 5, 10, 20, 50, 100); calculadora de troco; observação; "Total pago / Falta pagar"; "Conferir e rachar a conta" (pagamento por item); "Taxas e Descontos"; imprimir cupom | `PAGAMENTOS` (forma, caixa, NSU, autorização, troco, observação), `FORMASPAGAMENTO` (código fiscal tPag, ativa), `PAGAMENTOPARCIAL` |
| Formas | Cadastráveis: Dinheiro, Cheque, Débito, Crédito, VA, VR, Crédito loja, Vale presente, Depósito, Pix manual/online, Transferência, Fidelidade, Sem pagamento, Outros | `FORMASPAGAMENTO`, `MEIOPAGAMENTO` (POS/TEF) |
| Impressão | Comanda de produção por cozinha ("Cozinha principal"): data e hora, nº do pedido, tipo (DELIVERY), itens com adicionais, entregador; fila com tipo (cozinha ou fechamento), origem (automática ou manual) e situação; aviso quando não há impressora configurada | `COZINHAS` (impressora/IP/porta), `PEDIDOIMPRESSAO`, `TIPOIMPRESSAO`, `ORIGEMIMPRESSAO` |
| Itens transferidos | Transferência de itens entre pedidos | `ITEMPEDIDOTRANSF` |

## 2. O que o RhemAlice-Food já tem (commit 7ae38c8)

Comanda de salão e balcão: abrir (mesa única), lançar com preço congelado, enviar, cancelar
item (com motivo depois de enviado), transferir mesa, fechar com taxa de serviço (com
isenção por produto) e desconto, reabrir, pagamentos (dinheiro, Pix, débito, crédito, vale)
com troco e idempotência, cancelar comanda. Perfis tributários. Tabelas de documento fiscal.

## 3. Lacunas e plano (fases, cada uma com migração, API, testes e tela)

1. **Caixa** (pré-requisito do pagamento, CX-01..05): abrir com saldo inicial e observação;
   sangria e suprimento com motivo; saldo atual por forma; fechamento cego com saldo
   informado e diferença; um caixa aberto por operador; o pagamento grava o caixa aberto do
   operador.
2. **Formas de pagamento cadastráveis** por empresa (descrição, código fiscal tPag, ativa,
   exige referência ou NSU), com as do Consumer pré-cadastradas. Observação no pagamento;
   **Fiado** na conta-corrente do cliente, com limite e bloqueio; **Outros**.
3. **Clientes**: nome, telefones, CPF/CNPJ, e-mail, vários endereços, limite de fiado e saldo.
4. **Delivery e retirada**: tipos do pedido = salão (mesa), balcão, **retirada** e
   **entrega**. Taxa de entrega por região com tempo estimado. Endereço copiado no pedido.
   Etapas Iniciado → Preparando → Pronto → Em rota → Finalizado (retirada: Pronto →
   Retirado), com horários e entregador. Pedido agendado. Observação do pedido. Atendente.
5. **Complementos e perguntas**: grupos de perguntas por produto (mínimo e máximo de
   respostas e de quantidade); opções com preço (adicional pago) ou sem preço (incluso).
   O item ganha subitens; o total do item inclui os adicionais. Meio a meio cobra a média
   (C4). Tamanhos já são produtos separados (C2).
6. **Impressão**: setores de produção (cozinha, bar...) na categoria, com impressora por
   setor (opcional, PR-03); fila de impressão (comanda de produção, pré-conta, cupom de
   pagamento; automática ou manual; reimpressão marcada). Impressão ESC/POS pelo Desktop do
   caixa (F5). O servidor só monta o texto.
7. **Conta**: "conferir e rachar" (pagamento vinculado a itens), divisão igual, taxas e
   descontos na tela de pagamento, senha do pedido.
8. **Fiscal** (já iniciado): emissão automática ao quitar, consulta, retransmissão,
   cancelamento e inutilização, contingência offline e DANFE NFC-e no cupom.

Telas: o Desktop (caixa) ganha **Pedidos em abas** (como no Consumer) e **Caixa**. O React
(garçom no tablet ou celular) ganha a comanda de mesa e o lançamento de itens com
complementos.

Fora deste plano (citados no Consumer): integrações iFood, 99Food e Keeta, cardápio
digital próprio, TEF/POS integrados, estoque e ficha técnica, campanhas/CRM, contas a pagar
e DRE.
