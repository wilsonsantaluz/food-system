# Restaurante de demonstração

Dados fictícios de um restaurante (Restaurante Sabor da Casa, filiais Centro e Shopping) para teste e
apresentação. Não cria usuários nem credenciais e nunca é carregado sem pedido explícito.

## O que contém
- Cardápio com categorias de entradas, pratos, bebidas, sobremesas, lanches, guarnições e "Para compartilhar".
- **Guarnições com tamanhos e preço próprio** (`product_sizes` + `prices.size_id`): Arroz branco, Feijão
  tropeiro, Mandioca frita e Batata frita em "Serve até 1 pessoa", "Serve até 2 pessoas" e "Serve de 3 a 4
  pessoas" (ex.: arroz R$ 5,00 / R$ 8,00 / R$ 14,00). Delivery com +10%.
- **Grupos de opções**: "Escolha as guarnições" (1 a 2), "Ponto da carne" e "Deseja adicionais?" (ovo, queijo,
  bacon com adicional), ligados aos executivos e ao hambúrguer.
- Ambientes e mesas, estoque, vendas dos últimos 7 dias e 13 fotos (~1,2 MB).

## Como é carregado
- Migrações de exemplo versionadas (`sample_migrations`, gerador `scripts/sample-data.py`):
  1 = restaurante, 2 = operação, 3 = cardápio e opções. Cada uma só grava o que falta; as já aplicadas nunca
  são editadas (checksum). Mudanças novas entram como a migração seguinte.
- Linha de comando: `RhemAliceFood.AdminTool.exe sample` (pede a frase `CARREGAR EXEMPLO`). Depois da migração,
  copia `demo-images\<CÓDIGO>.jpg` (fotos em `assets/demo-images/`, copiadas pelo build para a saída e para o
  pacote) para `<banco>\images\<id>.bin`.
- **Setup**: a opção "Carregar restaurante de demonstração" aparece só em instalação nova, sem banco. O
  `install-server.ps1 -LoadDemo` roda o `sample` antes de iniciar o serviço; o administrador é criado depois.
  Se já existir banco, a demonstração não é carregada.

## Fotos
As fotos de `assets/demo-images/` foram redimensionadas (até 960 px, JPEG) e entram em todo pacote. Troque os
arquivos mantendo o nome `<CÓDIGO>.jpg` (BEB01..04, ENT01..03, PRA01..04, SOB01..02). Os itens novos (guarnições,
compartilhar, executivos, hambúrguer) ainda não têm foto.

## Testes
`scripts/test-sample-data.py` (carrega, repete, tamanhos, opções, fotos e menu pela API) e
`scripts/test-sample-fresh.py` (instalação nova: demonstração antes do administrador).
