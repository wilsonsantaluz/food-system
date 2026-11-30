# Importação do cardápio do Consumer e funcionalidades de referência

- **Status:** PLANO — aguarda as decisões da seção 4.
- **Data:** 2026-11-30
- **Fonte analisada:** banco de dados do Consumer (RAL Tecnologia) instalado na máquina do
  responsável, `%LOCALAPPDATA%\RAL Tecnologia\CreateInstall\CONSUMER.FDB` (Firebird 4, ODS 13.0).
  A análise usou só uma **cópia** do arquivo, aberta pelo Firebird 5 Embedded do projeto. O
  banco e o produto instalados não foram abertos nem alterados. O banco em
  `Program Files\...\Arquivos\CONSUMER.FDB` é a base vazia de instalação (2 produtos).
- Os dados são do próprio responsável. Nada do código ou da interface do Consumer é copiado:
  só o conteúdo do cardápio é importado, e a lista de funcionalidades da seção 3 serve de
  referência de mercado.

## 1. O que existe no banco

| Conteúdo | Tabelas | Quantidade (ativos) |
|---|---|---|
| Categorias do cardápio | `ETIQUETAS` tipo `P` | 10 (Pizzas Tradicionais, Especiais, Doces, Lanches, Porções, Porções para Compartilhar, Refrigerantes e Águas, Cervejas, Drinks, Combos) |
| Produtos simples | `PRODUTOS` tipo 1 + preço em `PRODUTODETALHE` | 58 (57 com preço) |
| Produtos por tamanho (pizzas) | `PRODUTOS` tipo 5, `PRODUTODETALHE` × `PRODUTOTAMANHO` | 26 sabores × Pequena/Média/Grande |
| Complementos | tipo 3, `PRODUTODETALHECOMPLEMENTO` | 33 produtos, 360 vínculos |
| Combos | tipo 4 | 2 |
| Insumos e ficha técnica | tipo 2, `PRODUTOFICHA` | 76 insumos, 721 linhas |
| Montagem guiada | `WIZARD`, `WIZARDPERGUNTAS`, `WIZARDOPCOES` | 190 / 27 / 151 |
| Observações de preparo | `OBSERVACOES`, `ETIQUETASOBSERVACOES` | 5 / 6 |
| Fiscal por produto | `PRODUTOS`: NCM, CFOP, CST/CSOSN, origem, CEST, PIS/COFINS, ICMS, IBS/CBS; `CONFIGICMS` (115) | preenchido (117 marcados para NFC-e) |
| Unidades | `UNIDADECOMERCIALIZACAO` | un, kg, g, l… |
| Cozinha/impressão | `COZINHAS` (IP, porta, impressora) | 1 |

Preços são `NUMERIC` em reais (ex.: 54,90) e são convertidos para centavos sem perda.

## 2. Mapeamento proposto para o RhemAlice-Food

| Consumer | RhemAlice-Food |
|---|---|
| Etiqueta tipo `P` | `categories` (nome, ordem → `position`) |
| Unidade (sigla) | `units` (código em maiúsculas: UN, KG, L…) |
| Produto tipo 1 | `products` (código = código personalizado ou `CODIGO` do Consumer; descrição = nome) |
| Produto tipo 5 (por tamanho) | um produto por tamanho: "Calabresa (Grande)", código `86-G` |
| `PRODUTODETALHE.PRECOVENDA` | `prices` em centavos, canal salão, em cada filial escolhida, vigente a partir da importação |
| Produtos importados | um cardápio "Salão" por filial com todos os itens ativos |
| NCM, CFOP, CST/CSOSN, origem, CEST, PIS/COFINS | campos fiscais do produto (exigem a etapa 2 do plano fiscal) |
| Descontinuado = `S` | não importado |

**Não importados agora** (o RhemAlice-Food ainda não tem o conceito): complementos, combos,
insumos e ficha técnica, montagem guiada, observações pré-cadastradas e configuração
detalhada de ICMS (`CONFIGICMS`). O importador lista o que ficou de fora.

Execução: `AdminTool import-consumer <arquivo.fdb> --company <id> --establishments <ids>`.
O importador lê uma cópia do arquivo, é repetível (casa produtos pelo código e não duplica)
e grava tudo numa transação, com auditoria.

## 3. Funcionalidades do Consumer que servem de referência

Já previstas na proposta de comandas: comanda por mesa no celular, impressão por cozinha/setor
(IP e porta), taxa de serviço, NFC-e, TEF (fora da v1).

**Pontos novos** que valem regra própria:

- **Produto isento de taxa de serviço** (`ISENTOTAXASERVICO`): complementa a FC-02.
- **Pizza em partes / meio a meio** (`QTDMAXIMAPARTES` por tamanho): preço pela maior parte
  ou pela média é regra comercial a decidir.
- **Venda por quilo** (`ITEMPORKG`): quantidade fracionada (IT-04 alternativa).
- **Complementos com preço e montagem guiada**: perguntas obrigatórias ou opcionais
  (ex.: "ponto da carne").
- **Ficha técnica e estoque** de insumos.
- **Cardápio digital, totem e painel de senhas**; **integrações de delivery** (hubs);
  **CRM/campanhas**; **taxa de entrega por CEP**.
- **IBS/CBS** (reforma tributária) já presentes no cadastro fiscal do Consumer: o modelo
  fiscal do RhemAlice-Food deve prever esses campos desde o início.

## 4. Decisões

| # | Pergunta | Recomendação |
|---|---|---|
| C1 | Em qual **empresa/filiais** importar (a de exemplo "Restaurante Sabor da Casa" ou uma nova empresa real)? | Nova empresa cadastrada antes pela API/Desktop |
| C2 | Pizzas por tamanho como **um produto por tamanho** até existir o conceito de tamanho/variação? | Sim |
| C3 | Importar **depois** de criar os campos fiscais do produto, para os dados fiscais virem junto? | Sim: campos fiscais primeiro, importação em seguida |
| C4 | Incluir na proposta de comandas: produto isento de taxa de serviço e pizza meio a meio? | Isento: sim. Meio a meio: regra a definir |
| C5 | Preço de delivery igual ao do salão na importação? | Sim, só salão por enquanto |
