# Release 0.9.11 — Setup confiável, HTTPS local offline e atualização segura

## Comportamento

- **HTTPS local offline:** cada instalação tem uma Root CA própria (RSA 2048, SHA-256, CA=true,
  10 anos, chave não exportável) e um certificado de servidor de 365 dias assinado por ela, com SAN de
  IP (`IPAddress=`) e `localhost`. A CA existente é preservada em toda atualização; uma CA nova só é
  criada em instalação nova ou com a opção explícita de migração.
- **Renovação local:** tarefa agendada diária às 03:00 (`RhemAlice-Food renovacao certificado
  (<serviço>)`) reemite o certificado quando faltarem 30 dias, mantém a CA, atualiza o HTTP.sys e só
  reinicia o serviço se ele estava em execução. Não depende de internet, DNS ou serviços externos.
- **Identidade da instalação:** o Setup pede o nome do estabelecimento e mostra o IP local detectado
  (editável). Nome, IP e um identificador persistente ficam no `.ini` e são recuperados nas
  atualizações; não são solicitados novamente.
- **Página de configuração dos dispositivos:** `http://<IP>:<porta HTTP>/setup` (e a mesma rota por
  HTTPS) mostra endereço HTTPS, impressão digital SHA-256 da CA, instruções Android/iOS/Windows,
  download do certificado público `.crt` e do perfil iOS `.mobileconfig`, além do botão para abrir o
  sistema. A rota HTTP não autentica, não expõe dados comerciais e não permite operações.
- **Atualização segura:** o Setup descobre o `.ini` e o banco pelo ambiente do serviço, valida o banco
  existente com `gbak` e aborta se ele não for localizado. Faz backup consistente (`gbak`) do banco,
  binários, INI, certificados e imagens; se a instalação falhar, restaura binários, banco,
  configuração e imagens e religa o serviço.
- **Serviço do Windows:** parada normal com timeout, identificação do PID, confirmação de que o
  executável é o do serviço e encerramento apenas desse processo; tratamento de START_PENDING,
  STOP_PENDING, serviço ausente/parado, erro 1072 e arquivos bloqueados. Sem loops; aborta pedindo
  reinício quando o Windows impede a continuidade.
- **Sem rebaixamento:** uma fonte publicada mais antiga que a instalação não é instalada.
- **Certificado público existente:** não é convertido silenciosamente; a conversão para a CA local é
  uma opção explícita do Setup.

## Validação efetivamente executada

- Build Delphi incremental do servidor/Setup/Desktop: OK.
- `test-installer.py` (PowerShell 5.1): instalação nova com espaços/parênteses no caminho, reparo sem
  serviço, atualização com serviço em execução e arquivo bloqueado, conservação de banco, INI,
  imagens, IDs de firewall e CA; uninstall preservando dados: OK.
- Renovação local forçada em instalação temporária: certificado reemitido com a mesma CA e serviço
  religado: OK.
- Página `/setup`, download `.crt` e `.mobileconfig` em instalação temporária: HTTP 200 e tipos MIME
  corretos; `/health` e `/tablet/menu` por HTTPS validados com a CA da instalação (Windows/Schannel).
- `test-https.py` 7/7 e `test-server-infra.py` 18/18: OK.
- `test-release.py` 7/7: assinatura, download, extração e recusas de pacote adulterado: OK.
- Artefatos gerados: `build/releases/rhemalice-food-0.9.11.zip` (31,9 MB),
  `RhemAliceFood.Setup-0.9.11.exe` e manifesto assinado.

## Limites e pendências

- O upload para o servidor de distribuição (`192.168.1.61`) não foi concluído nesta sessão: a chave
  SSH não está disponível para autenticação não interativa (`Permission denied (publickey,password)`).
  Os artefatos estão prontos em `build/releases` para envio com
  `scripts\publish-release.ps1 -Upload` a partir do ambiente com a chave.
- A instalação real do Setup pela interface, o backup/rollback completo do Setup e a validação física em
  Android/iOS ficam para a homologação do proprietário.
- A tela final do Setup apresenta os dados em log (nome, IP, porta, serviço, banco, migrations por
  health, certificado, validade, SHA-256 da CA, identificador, URLs); o QR Code continua no Desktop
  (Rede e tablets).
- O Windows desta máquina está com a rede `SANTALUZ 2` no perfil Público; os tablets não alcançam o
  servidor até mudar para Privada.
