# Release 0.9.48

- Pagina /setup do servidor: os links dela (ex.: /setup?platform=ipad&step=2) voltavam para o PDV porque a excecao do service worker so reconhecia /setup puro ou /setup/. Agora aceita tambem a query. Quem ja tem o service worker antigo precisa fechar todas as abas do endereco e abrir de novo (ou Ferramentas do desenvolvedor > Application > Service Workers > Unregister) para o novo valer.
- Nao verificado: o service worker novo em um navegador com o antigo ja instalado.
