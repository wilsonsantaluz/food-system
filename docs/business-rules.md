# Regras de negocio e pontos de validacao

## Regras confirmadas

- O produto deve preparar suporte a multiplas empresas e estabelecimentos.
- Cada estabelecimento deve poder operar independentemente nesta etapa inicial.
- Clientes nao devem conectar-se diretamente ao banco de dados.
- Operacoes financeiras deverao preservar precisao fixa e usar transacoes.
- Pedidos que futuramente suportem sincronizacao deverao admitir idempotencia.

Esses requisitos estabelecem restricoes de arquitetura; nao definem os fluxos
comerciais que as satisfazem.

## Regras ainda nao especificadas

Nao foram determinados campos obrigatorios, restricoes cadastrais, numeracao de
documentos, estados de pedidos, controle de estoque, precificacao, gorjetas,
tributacao, formas de pagamento, abertura ou fechamento de caixa, cancelamentos,
devolucoes, autorizacao de descontos, reservas ou sincronizacao offline.

Nao se deve implementar defaults que possam ser confundidos com regras
comerciais aprovadas. Registrar a origem de cada regra antes de implementa-la.

## Perguntas para refinamento com o negocio

- Qual e o escopo do isolamento entre empresas, filiais e usuarios?
- Quais sistemas operacionais e ambientes locais cada unidade devera suportar?
- Como sao iniciados e encerrados os turnos, caixas, pedidos e comandas?
- Quais operacoes requerem autorizacao, justificativa e trilha de auditoria?
- Quais aliquotas, emissores, certificados e documentos fiscais serao aplicaveis
  em cada localidade?
- O modo offline devera permitir quais operacoes e como serao resolvidos
  conflitos de sincronizacao?
- Que requisitos de protecao de dados, disponibilidade, backup e retencao se
  aplicam?
