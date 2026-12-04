# Google Drive — configuração pendente

O envio para o Google Drive **não foi implementado nesta entrega** porque não há Client ID
OAuth fornecido e o fluxo não pode ser validado sem credencial real. A operação local de backup
e restauração continua disponível e não depende do Drive.

## O que será necessário

1. No Google Cloud Console, criar um projeto e habilitar a **Google Drive API**.
2. Criar credencial **OAuth client ID** do tipo **Desktop app**.
3. Cadastrar a tela de consentimento; o escopo será somente
   `https://www.googleapis.com/auth/drive.file` (arquivos criados pelo próprio aplicativo).
4. Informar o Client ID ao responsável pela instalação. Não é necessário Client Secret para
   aplicativo instalado com PKCE.
5. O Desktop abrirá o navegador do sistema, receberá o retorno em `127.0.0.1` e enviará o
   refresh token ao serviço; o token será cifrado com DPAPI.
6. O serviço renovará o acesso, enviará o arquivo compactado do backup e manterá a retenção
   remota. A senha/chave de recuperação do arquivo cifrado será exibida uma única vez para o
   administrador guardar fora do servidor.

Enquanto o Client ID não existir, não invente credenciais nem habilite um botão que falhe.
