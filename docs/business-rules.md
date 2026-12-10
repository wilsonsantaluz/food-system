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

As definicoes abaixo devem ser lidas junto com a autorizacao da Etapa 3 registrada
a seguir. Onde houver definicao expressa mais recente, ela substitui a hipotese antiga.

Nao foram determinados campos obrigatorios, restricoes cadastrais, numeracao de
documentos, estados de pedidos, controle de estoque, precificacao, gorjetas,
tributacao, formas de pagamento, abertura ou fechamento de caixa, cancelamentos,
devolucoes, autorizacao de descontos, reservas ou sincronizacao offline.

Nao se deve implementar defaults que possam ser confundidos com regras
comerciais aprovadas. Registrar a origem de cada regra antes de implementa-la.

## Perguntas para refinamento com o negocio

Proposta para comandas, pedidos, caixa e pagamentos (aguarda aprovacao, D9):
[proposals/orders-and-payments-proposal.md](proposals/orders-and-payments-proposal.md).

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

## Baseline autorizada da Etapa 3 — 2026-11-28

Fonte: `phase-3-implementation.md` e autorizacao do responsavel nesta conversa.

- **BR-3-01:** um grupo agrega empresas e cada empresa agrega estabelecimentos.
  Identificadores sao globais; CNPJ e atributo opcional do estabelecimento.
- **BR-3-02:** CNPJ informado tem formato/DV validado, preserva zeros iniciais e
  aceita o formato alfanumerico. Isso nao consulta nem certifica situacao cadastral.
- **BR-3-03:** catalogo pertence a empresa; disponibilidade e oferta pertencem
  ao estabelecimento. Nao compartilhar catalogos automaticamente entre empresas.
- **BR-3-04:** usuarios possuem identidade local e vinculos explicitos. Nenhuma
  permissao e inferida de um ID enviado pelo cliente ou de um nome de perfil.
- **BR-3-05:** alteracoes referenciadas preservam integridade e historico. Contrato
  inicial usa `active` para inativacao e nao publica DELETE de organizacoes.
- **BR-3-06:** pais nao sao alteraveis no contrato inicial. Transferencia entre
  grupos/empresas nao e uma simples edicao de campo e aguarda caso de uso proprio.
- **BR-3-07:** mesas pertencem a ambientes, que pertencem a estabelecimentos;
  identificacao de mesa e unica por ambiente. Ocupacao, reserva e atendimento nao
  fazem parte desse cadastro.
- **BR-3-08:** produto nao e duplicado para variar preco. Resolver oferta por
  produto/estabelecimento/canal/vigencia, sem sobreposicoes ambiguas e sem float.

As regras tecnicas reversiveis da primeira fatia (nomes de exibicao, GUID canonico,
versao e erros) estao no ADR-0004 e no modelo de dados. Nomes repetidos nao sao
proibidos por suposicao. O responsavel aprovou posteriormente CNPJ normalizado
unico em toda a instalacao, inclusive entre empresas e registros inativos; a
migracao 003 aplica a regra sem editar a 001. CNPJ ausente continua opcional.
Politicas de sessao e recuperacao aprovadas estao em `security-proposal.md`.

## Aprovacoes adicionais de catalogo e precos

Fonte: respostas explicitas do responsavel nesta conversa.

- Categoria e unidade de medida obrigatorias no produto; codigo unico por empresa,
  sem distinguir maiusculas/minusculas.
- Precos iniciais em BRL, centavos inteiros nao negativos, por produto,
  estabelecimento, canal e vigencia, sem faixas adicionais de almoco/jantar.
- Vigencias sem sobreposicoes para a mesma chave; ausencia de preco nao gera fallback.

Essas aprovacoes foram implementadas nas fatias 3.2/3.3 (ver `phase-3-report.md`).

## Regras tecnicas reversiveis da Etapa 3 (aguardam validacao comercial)

- Disponibilidade: sem registro, o produto esta disponivel na filial; registro ativo com
  `available = false` o retira do cardapio daquela filial.
- Vigencia de preco semiaberta `[inicio, fim)`, em UTC; sem preco vigente o item aparece
  sem valor (nunca preco padrao). Delivery e salao tem precos proprios.
- Usuarios vinculados a uma filial podem consultar (nao alterar) o catalogo da empresa.
- Cadastros nao sao excluidos fisicamente: inativacao. Novos vinculos a registros
  inativos sao recusados; vinculos existentes sao preservados.
- Imagens: PNG/JPEG ate 512 KiB e 4096 px, ate 5 por produto.
- Dados de exemplo (`AdminTool sample`) sao ficticios e nunca entram nas migracoes de producao.

## Complementos e perguntas - Fase 5 (2026-11-30)

Origem: `proposals/consumer-orders-study.md`, item 5, e
`architecture/phase-handoff.md`, Fase 5; media dos sabores: resposta C4 registrada
na proposta de pedidos. A fase adiciona perguntas por produto, limites de respostas
e quantidade, escolhas pagas ou inclusas e subitens congelados no pedido.

Detalhes tecnicos reversiveis desta implementacao:
- A quantidade de cada escolha e por unidade do produto principal. Respostas sao
  opcoes distintas; a soma das quantidades atende aos limites da pergunta.
- O preco adicional e cadastrado na escolha, em centavos. Um produto referenciado
  na escolha deve estar ativo. Escolha inclusa nao tem valor adicional.
- No grupo `average`, os produtos escolhidos precisam de preco vigente no cardapio
  do canal. A media e ponderada pelas quantidades escolhidas, arredondada para o
  centavo mais proximo (meio centavo para cima), sem ponto flutuante. Substitui o
  preco do principal; as linhas de sabores ficam inclusas. Um unico grupo de media
  pode compor o item. Nao existe fallback para sabor sem preco.
- Cancelar o principal cancela todos os subitens atomicamente. O subitem nao e
  cancelado separadamente; o motivo e a permissao para item enviado continuam exigidos.
- O subtotal soma principal e adicionais uma unica vez. A taxa respeita a isencao
  do produto do adicional; escolhas de texto herdam a isencao do principal.
- Inativar/editar a pergunta ou escolha nao altera pedidos ja lancados. Novas
  escolhas usam apenas vinculos, grupos e opcoes ativos da mesma empresa.

## Atendimento de salao pelo tablet - Fase 9.7 (2026-12-01)

Fonte: decisao explicita do responsavel nesta conversa; detalhamento e plano em
`architecture/pwa-phase-handoff.md` e ADR-0019.

- O terminal pertence a filial, nao a uma mesa fixa. O garcom inicia o atendimento no tablet com
  seu PIN individual e o codigo curto digitado da mesa.
- A API valida o funcionario e a mesa, abre ou continua a comanda de salao e registra o funcionario
  como responsavel/atendente. O consumidor so usa o tablet depois desse inicio.
- Uma mesa com comanda aberta pode ser continuada/assumida pelo funcionario autenticado; a acao e
  auditada. O tablet do consumidor nao troca nem libera a mesa.
- Ao encerrar/pagar, a sessao temporaria do tablet e liberada. Troca/liberacao antecipada exige
  operacao autorizada de funcionario.
- A associacao da comanda ao funcionario permite rastrear gorjeta por mesa, mas nao define calculo,
  distribuicao ou pagamento de gorjetas. A taxa de servico configurada permanece independente.
- A opcao aprovada de identificacao da mesa e codigo impresso digitado manualmente; QR/camera nao
  fazem parte da Fase 9.7.

## Cartao-comanda (2026-12-09)

Fonte: levantamento do socio com o cliente piloto em loco (sistema de referencia: Goomer) e decisao
do responsavel. Substitui, no que for incompativel, a "Fase 9.7" acima e as decisoes 1 a 4 e 6 de
`tablet-comandas.md`. Estado: **regras aprovadas, implementacao pendente**.

Principio: o sistema e flexivel. Controle leve, pensado para um restaurante e nao para um sistema
financeiro; o cliente e alguem querendo ser servido. Quando houver duvida, atender o caso de uso.

**Cartao e codigo**
- O cartao-comanda e um cartao fisico, por conta do cliente, com um codigo impresso (ex.: `REST-001`).
  O padrao de numeracao e do cliente. O cartao e impresso com o codigo e um QR Code que carrega so o codigo (Salao > Cartoes de comanda > Imprimir serie). O codigo pode ser digitado, lido por leitor de QR/codigo de barras que digita (PDV) ou pela camera do tablet (BarcodeDetector, quando o navegador tem).
- Cada estabelecimento cadastra seus codigos (por prefixo e faixa), ativos ou inativos. A comparacao
  ignora maiusculas e espacos nas pontas.
- O codigo e a identificacao da comanda do inicio ao fim: tablet, salao, PDV, cozinha, KDS,
  comprovante e caixa.
- Um codigo tem no maximo **uma comanda aberta** no estabelecimento. Pago, pendurado ou cancelado, o
  codigo fica livre para outro pedido.

**Fluxo fisico**
- Os cartoes ficam no caixa. O garcom entrega um ao cliente que chega, sem ordem nem ligacao fixa com
  a mesa. Ao fechar, o cartao volta ao caixa.
- Uma mesa pode ter varias comandas (varios cartoes), cada uma uma conta.
- O cliente guarda o cartao e pode mudar de mesa. A comanda **acompanha o cartao**: a mesa e so o
  lugar onde ela esta agora.

**Tablet**
- O tablet sabe apenas a mesa. O cliente navega, monta o carrinho, faz observacoes e chama o garcom
  sem informar codigo.
- Ao **confirmar** uma operacao (enviar pedido, pedir a conta, fechar) o tablet pergunta o codigo da
  comanda e a operacao segue com ele. O tablet nao guarda qual comanda esta ativa.
- Codigo livre: abre a comanda na mesa do tablet e grava o pedido. Codigo com comanda aberta: acrescenta
  nela; se o tablet esta em outra mesa, a comanda **passa para a mesa atual** e o historico guarda as
  mesas por onde passou. Codigo inexistente ou inativo: recusa com mensagem clara.
- O garcom abre a mesa com o PIN, como hoje. O PIN tambem vale para as acoes de gestao abaixo.

**Fechamento**
- Pedir a conta exige o codigo; cada comanda e cobrada separadamente.
- **Unir** comandas: os itens de uma passam para outra; a absorvida e encerrada sem cobranca e seu
  codigo fica livre.
- **Mover itens** entre comandas e **ratear** (partes iguais ou por itens) ficam disponiveis ao
  garcom ou gerente. Rachar o pagamento ja existe no PDV.
- Unir, mover itens, trocar de mesa e liberar um cartao abandonado exigem PIN de garcom ou gerente,
  com autor e motivo registrados; nada se apaga.

**Seguranca leve (aceita pelo perfil do cliente)**
- Digitar o codigo de outra comanda e tecnicamente possivel; nao ha defesa alem de: o codigo precisa
  existir e estar ativo, o salao mostra o terminal, a mesa e o horario de cada item, e o garcom
  cancela o que veio por engano.

## Identificacao administrativa do terminal (2026-12-02)

Fonte: solicitacao explicita do responsavel ao revisar o modal de terminais.

- O nome do terminal e obrigatorio (1 a 60 caracteres apos remover espacos nas pontas),
  definido e alterado somente no gerenciamento por usuario autorizado.
- O pareamento pode registrar plataforma/modelo do dispositivo, mas nunca substituir
  o nome administrativo, inclusive em registros legados marcados como nome automatico.
- Ativar/inativar preserva o nome salvo. A edicao carrega o campo `name` do registro.
- Exclusao definitiva continua restrita a terminais sem atendimento ou historico
  de negocio; credenciais e codigos de pareamento nao impedem, sozinhos, essa exclusao.
- Essa decisao substitui a sugestao de nome/apelido opcional introduzida na Fase 9.9.
  Nao muda a regra de que o terminal pertence a filial e a mesa vem do atendimento.

**Comanda obrigatoria (2026-12-10)**: nao ha mais operacao sem cartao-comanda. O tablet sempre pede o codigo ao
confirmar (filial sem cartoes cadastrados nao consegue pedir: cadastre a faixa antes). No PDV web, "Nova venda" e
o toque numa mesa livre pedem o codigo (mesa opcional; sem mesa = balcao); cartao com comanda aberta retoma essa
comanda e, informada uma mesa, ela passa para a mesa atual. Entrega e retirada seguem sem cartao. A API de pedidos
aceita `tab_code` ao abrir (`POST .../orders`); o Desktop ainda nao pede o codigo.
