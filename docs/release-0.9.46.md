# Release 0.9.46

- Setup: instalacao incompleta (servico do Windows registrado, mas a pasta dos programas apagada a mao) deixa de ser tratada como atualizacao. O Setup mostra "Incompleta" e a instalacao refaz tudo; se existir banco, guarda uma copia em `backups\` e o mantem; sem banco, remove o servico abandonado e segue como instalacao nova.
- Comanda obrigatoria: o tablet e o PDV so abrem pedido com o codigo do cartao-comanda (o cliente nao digita: le o QR Code pela camera ou por foto). Filial sem cartoes cadastrados nao envia pedido pelo tablet; cadastre em Salao > Cartoes de comanda.
- Impressao de serie de cartoes com QR Code (Salao > Cartoes de comanda > Imprimir serie): prefixo, digitos, numero inicial e final (ate 500), 6/8/12/21 por folha A4.
- PDV: "Nova venda" e mesa livre pedem o codigo da comanda; a mesa e opcional (sem mesa e venda de balcao).
- Tablet: cardapio com um cartao por linha (foto grande, composicao completa e "Adicionar ao carrinho"), categorias em barra lateral com icones, cabecalho enxuto, carrinho com abas Carrinho / Meus pedidos / Minha conta, "Meus pedidos" separado por comanda, so tema escuro, escala reduzida em celular.
- Correcao: duplo toque no envio do tablet com cartao-comanda podia dar erro 500; agora devolve a mesma resposta.
- Cozinha desligada: testes cobrem entrega, retirada e balcao sem fila de producao (etapas manuais, fechamento e pagamento seguem normais).
- Nao verificado: o Setup com instalacao incompleta em maquina real (so compilado); camera do tablet em aparelho real; Desktop ainda nao pede o codigo da comanda.
