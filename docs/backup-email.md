# Backup, restauração e e-mail

## Backup local

No Desktop: **Backup** (menu lateral, disponível para administradores).

- **Diretório:** pasta absoluta protegida pelo administrador. Contém banco (`database.fbk` via
  `gbak`), `images`, `secrets` e a configuração do servidor. Trate como dado sensível.
- **Agendamento:** diário ou semanal, com horário local. Executado pelo serviço do Windows,
  independente do Desktop aberto.
- **Retenção:** quantidade de backups mantidos; os mais antigos são removidos após cada sucesso.
- **Fazer backup agora:** executa em segundo plano; o histórico mostra situação, tamanho e pasta.
- **Abrir pasta:** abre o backup selecionado no Explorador.

O banco em uso nunca é copiado como arquivo bruto; o `gbak` gera uma cópia lógica consistente.
O backup não substitui um plano de disco/energia.

## Restauração

1. Selecione um backup concluído no histórico e clique **Restaurar...**.
2. O servidor valida o `database.fbk` em uma cópia temporária.
3. Quando a validação termina, **reinicie o serviço** (ou o servidor em modo console).
4. No próximo início, antes das migrações, o servidor:
   - copia o banco atual para `<dados>\restore-preventive\<data>`;
   - restaura `images`, `secrets` e a configuração do backup;
   - substitui o banco pelo arquivo validado.

Se a validação falhar, nada é aplicado. A restauração é uma operação administrativa: confirme
que o backup escolhido é o desejado.

## SMTP

No Desktop: **Backup > E-mail**, ou peça ao administrador.

- Gmail: `smtp.gmail.com`, porta `587`, **STARTTLS**, usuário completo e **senha de aplicativo**
  (a senha comum da conta não funciona com SMTP).
- TLS direto: porta `465` (provedor precisa oferecer SMTPS).
- Outros provedores: consulte servidor, porta e modo TLS.
- **Enviar teste** usa a configuração já salva e envia para o e-mail de avisos (ou remetente).

A senha fica cifrada com DPAPI de máquina e não volta para a tela. O envio usa o `curl.exe` do
Windows (Schannel), sem bibliotecas externas. Mensagens ficam em fila persistente
(`mail-queue.json`) processada pelo serviço, com até três tentativas; falha de SMTP não bloqueia
o backup nem o atendimento.

## Primeiro acesso e recuperação

- **Convidar** (Usuários): cria o usuário com uma senha interna aleatória (nunca exibida) e envia
  um código de uso único válido por 7 dias. O usuário define a própria senha.
- **Esqueci minha senha** (tela de acesso do Desktop ou portal Web `/`): envia um código válido por
  30 minutos. O código é de uso único; ao alterar a senha, as sessões anteriores são revogadas.
- Tokens são guardados como hash; pedidos repetidos têm limite por minuto.
- Sem SMTP ou sem e-mail cadastrado, o administrador usa **Usuários > Redefinir senha** no Desktop.
- O login continua sendo o identificador; o e-mail é usado somente para convite/recuperação.

## Google Drive

Pendente de Client ID OAuth fornecido pelo responsável. Sem credencial não há como validar o
fluxo PKCE nem publicar backups na nuvem; a operação local continua disponível. Passos para
quando a credencial existir: [google-drive-backup.md](google-drive-backup.md).
