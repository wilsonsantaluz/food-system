# Release 0.9.44

- Salao/pedidos: regularizar uma pendencia de producao cancelada com a decisao "Cancelar o item comercialmente" retornava 409 (`item_already_cancelled`) quando a linha da comanda ja estava cancelada, e o botao "Confirmar regularizacao" parecia nao funcionar. A pendencia agora e encerrada sem tentar cancelar de novo (`TOrderService.ResolveOrderProductionPending`); teste em `scripts/test-production-api.py` (chamado #13).
- Desktop remoto: a API so aceita outra maquina por HTTPS (403 `https_required` em `/v1`), mas "Testar conexao" respondia OK por HTTP porque `/health` e liberado. O teste agora avisa que se deve usar `https://IP:8443` e o erro de login 403 explica a causa (chamado #12). `docs/deployment.md` corrigido (dizia que o Desktop remoto continuava por HTTP).
- Nao verificado: a mensagem do 409 original (o log nao registra o corpo; causa inferida do print, item "Cancelado"); fluxo HTTPS remoto com CA no terminal.
