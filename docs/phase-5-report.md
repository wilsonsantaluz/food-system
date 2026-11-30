# Fase 5 - complementos e perguntas

Data: 2026-11-30. Plano de referencia: `proposals/consumer-orders-study.md`,
Fase 5 de `architecture/phase-handoff.md`. As fases 6, 7, 8 e o cliente React
operacional permanecem pendentes; este relatorio nao as considera implementadas.

## Implementacao

- Migracao 013, adicionada sem editar as migracoes 001-012: perguntas, escolhas,
  vinculos com produtos e campos `parent_item_id`, `kind`, `option_id` nos itens.
  FKs compostas preservam empresa e pedido; produtos antigos continuam `product`.
- Cadastros por empresa: `option-groups`, `option-group-items`,
  `product-option-groups`. Usam os contratos e a infraestrutura existentes do
  catalogo, com `catalog.read/write`, auditoria, inativacao e ETag/If-Match.
  Nenhum framework de CRUD ou dependencia nova foi introduzido.
- `GET /v1/establishments/{e}/order-options/{product_id}`: perguntas e escolhas
  ativas da empresa da filial, autorizado com `orders.read`, incluindo usuarios
  vinculados apenas a filial. Produto de outra empresa retorna 404.
- `POST .../orders/{id}/items` aceita `options: [{option_id, quantity?}]`.
  Escolhas invalidas, repetidas, inativas, de outro grupo/produto/empresa ou fora
  dos limites sao rejeitadas antes da persistencia. Quantidades sao inteiras;
  numeros fora do intervalo sao rejeitados antes de converter Int64 para Integer.
- Principal e subitens sao gravados na mesma transacao com a comanda travada.
  Falha na auditoria desfaz todas as linhas. A resposta inclui `parent_item_id`,
  `kind` (`product|addon|included`) e `option_id`.
- Adicionais e sabores congelam os valores. Media dos sabores em centavos,
  ponderada pela quantidade e arredondada uma vez no preco unitario; sem preco
  vigente no cardapio do canal, nao ha fallback. Detalhes tecnicos registrados
  em `business-rules.md`.
- Envio inclui os subitens. Cancelamento e feito pelo principal e abrange seus
  filhos na mesma transacao, mantendo motivo e permissao para itens enviados.
- A taxa de servico usa divisao antes da multiplicacao para nao transbordar com
  muitos adicionais. Teste inclui `High(Int64)` a 100% e arredondamento de meio centavo.
- Desktop: aba Complementos no Catalogo, com cadastro de perguntas, escolhas e
  vinculos; paginacao das listas de consulta; edicao com versao. Tela Pedidos
  consulta as perguntas e permite informar quantidades numa `TStringGrid`.
  Controles estaticos e eventos estao nos `.dfm`; nenhuma consulta SQL no cliente.

## Validacao

Build isolado em `build/phase-continuation`, com Delphi 13 Win32. Bancos de teste
em diretorios temporarios; banco real e build oficial nao foram atualizados.

- DUnitX: 90 testes de nucleo e 38 de Desktop.
- API de complementos: 5 casos integrados, incluindo RBAC de filial, isolamento,
  inativacao, limites, rollback de auditoria, congelamento, cancelamento e media.
- Regressoes: contratos (6), seguranca (8), organizacao (8), catalogo (12),
  infraestrutura/servico Windows (14), fiscal existente (4), pedidos (3), caixa
  (2), clientes (2), delivery (3), dados de exemplo (1).
- Web: `npm test` (16 testes) e `npm run build` aprovados; nenhum comportamento
  React novo nesta fase.
- Capturas reais em `build/evidence/options`: cadastros e Pedidos em Glow e
  Windows Modern, 1600x900 no DPI do ambiente. Reproducao:
  `python scripts/test-options-desktop.py`, com a variavel de build isolado.
  O script cria dados ficticios e credenciais publicas de fixture num diretorio
  temporario, executa o Desktop e remove a base ao terminar.

## Verificacao visual e limites

Consultados `ui-mockups/README.md`, `index.html`, `digital-menu.html` e
`design-tokens.css`. Nao ha mock especifico para perguntas/complementos. Foram
preservados shell e ThemeManager, usando controles VCL padrao no frame novo.

As primeiras capturas mostraram superficies claras no tema escuro e corte do
formulario. A paleta central e a rolagem corrigem esses problemas. A grade de
perguntas distribui as colunas conforme o espaco disponivel; apenas a coluna de
quantidade e editavel. Os botoes, campos e listas do frame novo usam a aparencia
nativa do estilo instalado, em vez dos componentes desenhados das telas antigas.

A captura comprova carregamento e aparencia, nao homologacao com operadores.
Nao foi possivel afirmar abertura no IDE: os testes abrem os recursos DFM no
runtime VCL. Outros DPIs e dispositivos fisicos continuam exigindo verificacao.
A barra lateral de fechamento/pagamento ganhou rolagem para manter suas acoes
acessiveis em alturas menores. Enviar/cancelar item ganharam linha propria para
nao serem cortados ao lado do seletor de produto. Uso real com operadores
continua sem homologacao.

Nao houve teste com impressora, SEFAZ ou certificado real. A emissao NFC-e
completa e o cliente React de garcom pertencem a fases posteriores.
