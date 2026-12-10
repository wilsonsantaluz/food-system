# Release 0.9.45

- Menu **Docs** no console web (botao com icone de livro no cabecalho, rota `/admin/docs`): topicos de ajuda e o tutorial "Do produto ao cardapio no tablet" em video (2 min 46 s), hospedado no servidor de releases (`/rhemalice-food/docs/`). Sem internet a pagina mostra o passo a passo.
- Desktop: as telas Catalogo e Cardapios foram desativadas e mostram um aviso para o console web (Catalogo > Montar cardapio); os atalhos "novo produto" e "novo cardapio" do painel ficam ocultos. O seletor "Lancar item" do pedido nao mudou.
- Cartao-comanda: codigo na impressao, fila/KDS e confirmacao no tablet; troca/abertura de comandas por sessao removida do tablet.
- Dados de partida (migracao 054): plano de contas, unidades de medida e categorias de cardapio.
- Restaurante de demonstracao (opcao no Setup, so em instalacao nova): tamanhos, opcoes, porcao de camarao com grade 4/8/12, pizzaria e fotos de licenca livre (creditos em `assets/demo-images/CREDITS.md`).
- Nao verificado: aviso do Desktop na tela real (GUI nao foi aberta); download do video durante o Setup (nao implementado; o video toca direto do servidor).
