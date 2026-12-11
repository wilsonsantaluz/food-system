# Release 0.9.49

- Desktop: Central de acesso agora e uma tela do menu (nao mais janela modal), com os cartoes em linhas e sem rolagem horizontal.
- Desktop: assistente inicial abre sozinho em instalacao sem empresa. Passos: grupo economico, empresa, filial, salao e mesas, cartoes-comanda e pareamento de tablet (codigo mostrado no fim). Se algo falhar, continua de onde parou sem duplicar.
- Assistente: botao "Carregar restaurante de demonstracao" (cardapio, fotos, salao e mesas) pelo novo endpoint POST /v1/installation/demo-data, so para o administrador da instalacao e sem duplicar ao repetir.
- Tablet: um cartao por linha com composicao completa, categorias fixas e carrinho com Meus pedidos separado por comanda; comanda obrigatoria lida por QR Code.
- Setup: instalacao incompleta e IP de VPN corrigidos (0.9.46 a 0.9.48).
