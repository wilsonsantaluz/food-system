# Release 0.9.47

- Rede: o Setup e o instalador escolhem o IP da rede local (192.168.x, 10.x, 172.16-31.x) antes de placas de VPN (26.x do Radmin/Hamachi, 100.64/10 do Tailscale). Um IP de VPN gravado por uma instalacao anterior e trocado pelo da rede local ao atualizar. O endereco divulgado aos tablets segue a mesma ordem.
- Pagina /setup do servidor (configuracao de dispositivos): quem ja abriu o tablet nessa origem via o PDV no lugar dela, porque o service worker devolvia o index.html. /setup agora e excluida desse atalho. Quem ja esta com o service worker antigo ve a pagina certa com Ctrl+Shift+R ou ao atualizar o app do tablet.
- Nao verificado: Setup numa maquina com VPN real; service worker novo em navegador com o antigo ja instalado.
