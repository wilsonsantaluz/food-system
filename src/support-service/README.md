# Serviço de suporte

Recebe os chamados do RhemAlice-Food. Página do suporte em `<url>/admin` (usuário `admin`).

Teste: `python -m unittest` nesta pasta.

## Publicar no VPS

1. Crie o bot no `@BotFather`, envie uma mensagem a ele e leia o `chat.id` em
   `https://api.telegram.org/bot<TOKEN>/getUpdates`.
2. Crie o `.env` nesta pasta (não versionar). O `TELEGRAM_CHAT_ID` é só o número:

       SUPPORT_ADMIN_PASSWORD=<12 caracteres ou mais>
       SUPPORT_PUBLIC_URL=https://santaluz.ddns.net/rhemalice-food/suporte
       TELEGRAM_TOKEN=<token>
       TELEGRAM_CHAT_ID=<chat id>

3. No VPS o serviço roda por `systemd` (fora do Docker do IA-Portal), só em 127.0.0.1:9096:
   `support_service.py`, `pages.py` e `.env` em `/opt/rhemalice-support/`, `rhemalice-support.service` em
   `/etc/systemd/system/`; depois `systemctl enable --now rhemalice-support`.
   Atualizar código: copiar os arquivos .py e `systemctl restart rhemalice-support`.
   Dados: `/var/lib/rhemalice-support/`. Log: `journalctl -u rhemalice-support`.
4. No Caddyfile montado no container `ia-portal-web` (Docker em
   `unix:///run/ia-portal-docker.sock`), antes do bloco `/rhemalice-food/*`:

       handle_path /rhemalice-food/suporte/* {
           reverse_proxy 127.0.0.1:9096
       }

   Editar no próprio arquivo (é montado direto) e reiniciar o container: o Caddy tem `admin off`.
