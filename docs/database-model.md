# Modelo inicial de dados

## Criterios

Um identificador globalmente unico prepara entidades para uma eventual
sincronizacao. Toda tabela de negocio que pertença a uma unidade devera definir
explicitamente seu escopo de empresa ou filial apos aprovacao do modelo.

Montantes nao devem ser armazenados em ponto flutuante binario. A representacao
em centavos inteiros e uma possibilidade a validar por moeda, escala e regras de
arredondamento antes de implementar valores monetarios.

## Entidades candidatas

| Entidade | Responsabilidade candidata | Relacionamentos pendentes |
|---|---|---|
| Empresa | Identificar uma pessoa juridica ou organizacao | Vinculo com estabelecimentos e regras de isolamento |
| Estabelecimento | Representar uma unidade de operacao | Pertencimento a empresa, grupos de acesso e escopo de dados |
| Usuario | Identificar um operador | Associacao a usuarios globais ou locais, filiacao e credenciais |
| Permissao | Descrever uma capacidade autorizada | Granularidade, atribuicao por usuario ou funcao e precedencia |
| Produto | Catalogo de itens comerciais | Unidade, categoria, preco, variantes e disponibilidade |
| Pedido | Registrar uma intencao de venda | Ciclo de vida, origem, idempotencia, itens e operacao local |
| Cliente | Identificar um consumidor | Requisitos de privacidade, unicidade e retencao |

As entidades sao hipoteses de levantamento e nao constituem um esquema
aprovado. Cardinalidades, campos, restricoes de unicidade e exclusao ainda
precisam de decisao do negocio.

## Relacionamentos a confirmar

- Uma empresa possui varios estabelecimentos ou permite associacoes
  compartilhadas?
- Usuarios sao compartilhados entre empresas ou limitados a uma unidade?
- Produtos, precos, cardapios e estoque sao globais, por empresa ou por filial?
- Qual entidade define a chave de idempotencia e seu prazo de validade?
- Como representar vendas e lancamentos financeiros com moeda e arredondamento?

## Estrategia de migracoes SQLite

- Manter scripts ordenados e numerados em `src/delphi/migrations`, nomeados
  `NNNN_descricao.sql`.
- Executar DDL e registro da versao numa transacao quando a operacao permitir;
  documentar explicitamente qualquer excecao.
- Manter uma tabela de controle de migracoes com identificador, data de
  aplicacao e checksum apos definir a politica de integridade e reversao.
- Aplicar migracoes no inicio do processo de composicao da infraestrutura,
  nunca durante a criacao de um formulario cliente.
- Nao editar silenciosamente uma migracao ja publicada: adicionar uma nova
  migracao e atualizar testes de upgrade.
- Testar banco vazio, upgrade de cada versao suportada e restricoes relevantes.
- Parametrizar valores SQL e incluir operacoes financeiras atomicas em
  transacoes.

O esquema operacional e os formatos de versao, reversao e checksum ainda nao
foram implementados nem aprovados.
