# Proposta — Self-Service por quilo com balança (chamado #8)

Status: **proposta para decisão do proprietário** (2026-12-09). Nada implementado.

## Pedido do cliente

Restaurante self-service: registrar peso e valor do prato por comunicação com a balança.
Balança **Toledo Prix 4 Uno** (etiquetadora), conexão **por rede**, preço por quilo **configurável por
dia da semana** (ex.: segunda a quinta R$ 65,00/kg; sexta a domingo R$ 70,00/kg).

## O que a balança oferece (fontes públicas)

- Ethernet e Wi-Fi; USB e RS-232 para o computador ([manual Toledo](https://www.toledobrasil.com/blob/manuals/225_pt_manual_1694542893.pdf),
  [catálogo](https://www.toledobrasil.com/blob/products/1_pt_catalog_1676667576.pdf)).
- Cadastro de itens e vendas pelo software Toledo **MGV**.
- Imprime etiqueta com código de barras **EAN-13** (padrão GS1) configurável por estabelecimento, para leitura
  no ponto de venda.
- **Não confirmado:** o protocolo de rede para enviar preços (PLU) ou ler peso, e o formato exato do EAN-13
  (quantos dígitos de código, valor ou peso). Exige o manual técnico/integração da Toledo ou a configuração real da
  balança do cliente. **Não implementar protocolo de rede sem isso.**

## O que o sistema tem hoje

| Ponto | Situação | Efeito |
| --- | --- | --- |
| `order_items.quantity` | `INTEGER` entre 1 e 9999 | não aceita peso fracionário |
| `prices` | vigência por produto/estabelecimento/canal (`salon`, `delivery`), sem sobreposição | sem dia da semana e sem canal "quilo" |
| `products` | tem `unit_id`, **sem código de barras** | não há como casar a etiqueta com o produto |
| `SelfService` | terminais de mesa (tablet) | não é buffet por quilo; módulo novo ou extensão de `Sales` |
| Fiscal (NFC-e/ACBr) | quantidade inteira | venda por peso exige quantidade decimal em KG: verificar |
| Dispositivos | impressoras configuradas por estação no Desktop | a balança segue o mesmo padrão |

`docs/proposals/consumer-import-and-reference.md:63` e `orders-and-payments-proposal.md:62` já listavam
"venda por quilo" como alternativa futura.

## Opções

**A. Etiqueta (recomendada, fase 1).** A balança pesa e imprime a etiqueta; o caixa lê o código de barras; o
sistema decodifica e lança o item "Buffet por quilo". Não precisa do protocolo de rede. Leitor de código de
barras USB funciona como teclado, então serve **também no Web** (a dúvida sobre USB no navegador não se aplica).
Escolha a fonte do preço: (1) etiqueta traz o **valor** (a balança precisa ter o preço do dia cadastrado: manutenção
em dois lugares) ou (2) etiqueta traz o **peso** e o sistema calcula pelo preço do dia (fonte única, preferível, se a
Prix 4 Uno permitir etiqueta só com peso: **a confirmar**).

**B. Integração direta por rede (fase 2, só se necessário).** O sistema envia a tabela de preços do dia à balança e/ou
lê peso por TCP. Só no servidor ou no Desktop (navegador não abre socket TCP). Depende do protocolo Toledo.

## Desenho da fase 1 (opção A)

1. **Catálogo:** produto marcado "vendido por peso" (unidade KG) e código da balança; configuração por
   estabelecimento do formato da etiqueta (prefixo, dígitos do código, dígitos de valor/peso, divisor).
2. **Preço por quilo por dia da semana:** nova estrutura (migração nova; migrações publicadas não se editam),
   mantendo a regra de vigências sem sobreposição. Tela em Catálogo para editar a grade semanal.
3. **Pedidos:** guardar o peso (gramas) em coluna nova do item, com quantidade 1 e valor calculado, sem mudar a
   semântica de `quantity`. Descrição do item: "Buffet por quilo 0,452 kg".
4. **API:** `POST` de item por etiqueta (decodificação e preço no servidor; regra de domínio com testes).
5. **Telas:** campo "ler etiqueta" no PDV/caixa Desktop e Web; configuração do formato em Administração.
6. **Fiscal:** definir como o item por peso entra na NFC-e (quantidade decimal em KG) antes de liberar.
7. Contextos (ADR-0028): Catalog (produto/preço), Sales (item/PDV), Administration (configuração); sem
   unit por CRUD.

## Perguntas ao cliente e a você

1. A etiqueta da balança será impressa e lida por **leitor de código de barras** no caixa? Há leitor?
2. A etiqueta pode trazer só o **peso** (e o sistema calcula o preço do dia), ou a balança sempre grava o valor?
3. Fluxo: cliente se serve, pesa, e **paga no caixa** com a etiqueta (sem comanda), ou fica numa comanda/cartão?
4. Emitem **NFC-e**? Como querem tratar tara (prato) e taxa de serviço?
5. Prioridade em relação ao restante do roadmap (financeiro, tablet)?

## Esforço (estimativa)

Fase 1 média: migração, domínio (decodificador + preço por dia), API, PDV Desktop e Web, testes e
documentação. Fase 2 depende do manual técnico da Toledo.
