# Implantação do RhemAlice-Food Server

O servidor é independente dos clientes. Desktop, React/PWA, tablets e integrações acessam
só a API REST. O banco (Firebird Embedded) fica no servidor e nunca é exposto na rede.
Em produção há **um só processo HTTP** (ADR-0018): `RhemAliceFood.Server.exe` (Horse + HTTP.sys)
serve a API, o React administrativo e a PWA dos tablets na mesma origem, com **HTTPS nativo do
Windows**. Node.js/Vite só existem no desenvolvimento; IIS, nginx, Caddy ou Apache não são usados.

## Pacote

Saída do `scripts\build-delphi.cmd` (padrão `build\delphi`):

- `RhemAliceFood.Server.exe`, `RhemAliceFood.AdminTool.exe` e `RhemAliceFood.Desktop.exe`;
- `libsodium.dll` e a pasta `firebird\` (runtime embutido + `firebird.conf` do projeto);
- a pasta `fiscal\schemas\NFe` (XSD da NF-e/NFC-e usados pelo ACBr, ADR-0017). É obrigatória
  para qualquer operação fiscal. A emissão usa a criptografia do Windows, então não há DLL
  de OpenSSL;
- a pasta `web\`: o build de produção do React (`npm run build` em `src\web` **antes** do
  `build-delphi.cmd`). O servidor publica sozinho a pasta `web` ao lado do executável;
- licenças `Horse-LICENSE.txt`, `Trysil-LICENSE.md`, `firebird\IDPLicense.txt`/`IPLicense.txt`.

## Setup: instalar, atualizar, reparar e remover (recomendado)

Correção do registro do serviço, idempotência e evidências de validação Windows:
[release 0.9.7](release-0.9.7.md).
Correção do pedido de administrador no Setup: [release 0.9.8](release-0.9.8.md).
Correção do estilo e abertura do Setup: [release 0.9.9](release-0.9.9.md).
Abertura do Desktop e da URL dos tablets ao concluir: [release 0.9.10](release-0.9.10.md).

`RhemAliceFood.Setup.exe` é o assistente para o restaurante: não há script para rodar à mão. Ele pede
administrador sozinho e mostra uma verificação (versão instalada e publicada, serviço, servidor
respondendo, aplicativo dos tablets, certificado, firewall) com a ação certa no botão principal:
**Instalar**, **Atualizar para X** ou **Aplicar e reparar** (grava as Opções editadas); **Opções** (pastas, portas, nomes na rede, certificado de
domínio próprio, origem das versões) e **Remover** (o banco sempre fica).

Ao concluir, a tela final simplificada mostra um **QR Code grande** da página HTTP `/setup`, orientação
de Wi-Fi e passos curtos para Android e iPhone/iPad. Endereços, serviço, banco, migrations, certificado,
validade, SHA-256 da CA, identificador e logs ficam em **Informações técnicas**, recolhidas e fechadas
por padrão.

- **Origem das versões:** `https://santaluz.ddns.net/rhemalice-food/` (padrão) ou a pasta do próprio Setup
  se ela tiver `latest.json` (instalação offline por pendrive). `--source <url|pasta>` troca a origem.
- **Segurança:** o `latest.json` é assinado (ECDSA P-256, chave pública embutida no Setup) e cada arquivo
  só é usado se o SHA-256 e o tamanho baterem com o manifesto. Pacote adulterado é recusado.
- **Atualização segura:** para o serviço e os programas da pasta, faz backup do banco e dos programas em
  `<DataDir>\backups\<data>-<versão>` (mantém os 3 últimos), roda o instalador do pacote e confere
  `/health`; se falhar, restaura programas e banco e religa o serviço. Log em `<DataDir>\logs\setup-*.log`.
- Aberto de dentro da pasta instalada, o Setup se copia para `%TEMP%` e reabre (para poder se atualizar).
- `--verify-only <pasta>`: sem tela, confere manifesto e pacote e extrai em `<pasta>` (diagnóstico).

Por dentro, o Setup executa o `scripts\install-server.ps1` que vem no pacote assinado (seção abaixo).

### Servidor ou Terminal (a partir da versão seguinte à 0.9.40)

Na primeira página o Setup tem as abas **Servidor** e **Terminal**:

- **Servidor** (padrão): tudo o que está descrito acima (serviço, banco, certificados, HTTP.sys, firewall).
- **Terminal**: computador que só usa o Desktop do servidor da rede. Informe o **endereço do servidor**
  (`192.168.10.113:8090` ou `https://servidor:8443`; sem porta, http usa 8090 e https usa 8443). O Setup baixa o
  mesmo pacote assinado e instala **somente** `RhemAliceFood.Desktop.exe`, `libsodium.dll`, `styles\`,
  `version.txt` e `RhemAliceFood.Setup.exe` (para atualizar/remover) em `Program Files\RhemAliceFood Terminal`
  (editável em Opções). **Não** cria serviço, banco, certificado, HTTP.sys nem regra de firewall e não pede
  nome de estabelecimento, IP nem portas.
- **Configuração gravada:** `station.ini` (`[Station]` `ServerUrl=...`, o mesmo arquivo e formato de "Configurar
  estação") em `%LOCALAPPDATA%\RhemAliceFood\Desktop` do usuário que executou o Setup (ou
  `RHEMALICE_FOOD_DESKTOP_DATA_DIR`); outro usuário do Windows na mesma máquina usa "Configurar estação". O Setup
  também grava `%ProgramData%\RhemAliceFood Terminal\terminal.ini` (pasta, endereço, versão), que marca a máquina
  como terminal. Nessa máquina o Setup abre já na aba Terminal.
- **/health:** o Setup testa `<endereço>/health` ao instalar e **só avisa** se não responder (servidor desligado,
  firewall do servidor 8090/8443 fechado, HTTPS sem a CA confiável); a instalação não é bloqueada.
- **Atalho da Área de Trabalho** (opção da tela final) vale nos dois modos.
- **Atualizar um terminal:** execute o Setup de novo (ou o `RhemAliceFood.Setup.exe` da pasta do terminal) na aba
  Terminal: troca só os programas do Desktop (guarda a versão anterior em
  `%ProgramData%\RhemAliceFood Terminal\backups`; volta sozinho se a cópia falhar), mantém `station.ini` e não cria
  serviço. A atualização do servidor segue como antes. O aviso de versão nova dentro do Desktop de um terminal não
  abre o Setup (ele só abre quando o servidor é desta máquina).
- **Remover** (aba Terminal): apaga a pasta do Desktop, o atalho da Área de Trabalho e `terminal.ini`; preserva
  `station.ini` e os logs. Remover o servidor segue como antes (o banco sempre fica).
- **Servidor já presente:** se esta máquina já tem o serviço `RhemAliceFoodServer`, escolher Terminal pede
  confirmação (o servidor não é alterado nem removido); o inverso (instalar servidor numa máquina terminal) também
  pede confirmação. A regra continua: **uma instalação de servidor por rede**.
- Log do terminal: `%ProgramData%\RhemAliceFood Terminal\logs\setup-*.log`. Código: `src/delphi/setup/`
  (`RhemAliceFood.Setup.Terminal.pas`, `...Engine.pas`, `...Main.pas/.dfm`). O Setup é a exceção documentada das
  telas do Desktop: o motor (`Engine`/`Terminal`) não tem VCL e a tela só exibe e delega.

## Publicar uma versão (desenvolvimento)

1. `VERSION` com a versão nova (major.minor.patch); `npm run build` em `src\web`; `scripts\build-delphi.cmd`.
2. `powershell -ExecutionPolicy Bypass -File scripts\publish-release.ps1 -Upload`
   gera `rhemalice-food-<versão>.zip`, `RhemAliceFood.Setup-<versão>.exe`, `latest.json` e
   `latest.json.sig` em `build\releases` e envia por `scp` para `oracle-ubuntu:/srv/rhemalice-food/releases`
   (o manifesto é trocado por último, junto com a assinatura).
   A Oracle usa a chave OpenSSH já configurada no alias; não requer senha.
   Para um destino alternativo com autenticação por senha, informe `-RemoteHost usuario@servidor`
   e `-Upload -PromptPassword` (pede a senha uma vez), ou `-RemotePassword` /
   `RHEMALICE_FOOD_RELEASE_PASSWORD`. Nesse modo o script usa `sftpc.exe`/`sexec.exe` do Bitvise,
   envia os arquivos versionados e o alias `RhemAliceFood.Setup.exe` e só então troca
   `latest.json.sig`/`latest.json` com `mv -f`. Manualmente, a pasta no servidor é
   `/srv/rhemalice-food/releases` (envie primeiro os arquivos versionados e o alias, e o manifesto +
   assinatura por último).
3. Chave de assinatura: `%APPDATA%\RhemAliceFood\release-signing.key` (DPAPI do usuário que publica; criada
   uma vez com `-NewKey`). **Guarde uma cópia**: sem ela, os Setups já distribuídos não aceitam versões novas.

Servidor de releases: arquivos em `/srv/rhemalice-food/releases` na VPS Oracle,
servidos diretamente pelo Caddy existente (`ia-portal-web`), com volume somente leitura e rota
`/rhemalice-food/`. O alias SSH local `oracle-ubuntu` usa o usuário `opc` e a chave já configurada;
em outra estação configure esse alias ou informe `-RemoteHost opc@163.176.147.34` com a chave apropriada.
O túnel e o nginx da máquina 192.168.1.61 ficam preservados como retorno, mas não são dependências
dos downloads. O ia-portal continua usando seus próprios túneis. Não enviar a chave privada de
assinatura para a VPS. Decisão e retorno: [ADR-0025](adr/0025-release-hosting-oracle.md).
Por orientação do responsável, a VPS mantém somente a última versão (atualmente 0.9.31).
Pacote e Setup somam 39,22 MB; o alias do Setup usa hard link para não duplicar espaço.
Todos os Setups continuam consultando `latest.json` na URL original.
Testes de geração/assinatura: `python scripts\test-release.py` (elevado).

## Instalação manual pelo script (alternativa)

Em um PowerShell **elevado**, na pasta do projeto (ou do pacote com a pasta `scripts`):

```powershell
powershell -ExecutionPolicy Bypass -File scripts\install-server.ps1
# com nome próprio na rede (DNS local) e endereço divulgado aos tablets:
powershell -ExecutionPolicy Bypass -File scripts\install-server.ps1 -HostNames pdv.restaurante.local -PublicHost pdv.restaurante.local
```

O instalador é **idempotente** (rode de novo para atualizar binários, IPs/nomes ou portas) e faz:

| Etapa | Resultado |
|---|---|
| Binários | pacote copiado para `C:\Program Files\RhemAliceFood` (`-InstallDir`), sem `.ini`, `dcu` nem executáveis de teste; a pasta `web` é espelhada |
| Dados graváveis | `C:\ProgramData\RhemAliceFood` (`-DataDir`): banco, imagens, logs, `RhemAliceFood.Server.ini` e `certificates\` |
| Configuração | no `.ini` só as chaves gerenciadas (`DataDir`, `Bind=0.0.0.0`, `Port`, `HttpsPort`, `AllowedHosts`, `WebRoot`, `PublicHost`, `EstablishmentName`, `InstallationId`, `ServerIp`, `CaThumbprint`, `ServerThumbprint`) são escritas; o resto é preservado |
| Certificado | CA interna exclusiva da instalação (10 anos, chave não exportável, confiável neste computador) e certificado do servidor assinado por ela (365 dias), com SAN de IP (`IPAddress=`); a CA existente é **sempre preservada**. Renovação diária local às 03:00 pela tarefa `RhemAlice-Food renovacao certificado (<serviço>)`, sem internet |
| HTTP.sys | `netsh http add sslcert ipport=0.0.0.0:8443` (AppID fixo do produto) e URL ACL das duas portas (modo console de diagnóstico) |
| Firewall | entrada TCP 8090 e 8443, perfis Domínio e Privado (grupo "RhemAlice-Food (RhemAliceFoodServer)") |
| Serviço | `RhemAliceFoodServer`: início automático atrasado, LocalSystem, sem usuário logado, reinício após falha; `RHEMALICE_FOOD_CONFIG` aponta para o `.ini` em ProgramData. Parada de atualização pede parada normal, aguarda timeout, identifica o PID e só encerra o executável do serviço |
| Atualização | recupera o `.ini` pelo ambiente do serviço, localiza e valida o banco existente (gbak) e aborta se ele não existir; o Setup faz backup consistente (`gbak`), dos binários, INI, certificados e imagens antes de trocar arquivos |
| Conferência | `https://localhost:8443/health`, `https://localhost:8443/setup` e `http://localhost:8090/setup` |

Parâmetros: `-Port 8090`, `-HttpsPort 8443`, `-HostNames`, `-PublicHost`, `-EstablishmentName`, `-ServerIp`,
`-InstallationId`, `-NewCertificateAuthority` (migração explícita), `-CertificateThumbprint`
(certificado já importado em `LocalMachine\My`, para domínio próprio), `-PackageDir`, `-InstallDir`,
`-DataDir`, `-Name`, `-NoStart`.

**Remover:** `install-server.ps1 -Uninstall` tira serviço, firewall, URL ACL e associação SSL e
preserva dados e configuração; `-RemoveCertificates` também remove a CA e o certificado do servidor;
`-RemoveFiles` apaga a pasta de binários. O banco **nunca** é apagado pelo instalador.

Se a rede do servidor estiver como **Pública**, o instalador avisa: mude para Privada
(Configurações › Rede e Internet), senão o firewall bloqueia os tablets.

Primeiro uso: abra o `RhemAliceFood.Desktop.exe` nesta máquina; sem nenhum usuário ele pede o
administrador (`POST /v1/setup/administrator`, aceito só na própria máquina e uma vez). Pelo
console: `RhemAliceFood.AdminTool.exe bootstrap`.

## Página de configuração dos dispositivos (HTTP local)

Com HTTPS ligado, o servidor publica `http://<IP do servidor>:<porta HTTP>/setup` (também acessível por
HTTPS). A página é um assistente responsivo, mobile-first, em três etapas: instalar o certificado,
verificar a conexão segura e instalar o aplicativo. Ela detecta Android, iPhone/iPad ou Windows pelo
navegador e permite trocar manualmente; mostra somente as instruções do aparelho escolhido, com textos
curtos e botões grandes. No Android há orientações recolhíveis por fabricante (Samsung, Xiaomi/Redmi/POCO,
Motorola e padrão). A etapa 2 abre a mesma página por HTTPS e confirma a conexão segura; a etapa 3 orienta
a PWA/Adicionar à Tela de Início e o modo quiosque opcional. A seção de segurança mostra a impressão
digital SHA-256 da CA. A página é servida por HTTP somente para instalar a CA antes da confiança HTTPS:
não autentica, não mostra dados comerciais e não permite operações. Confira a impressão digital com a
tela final do Setup ou com o Desktop, pois a página HTTP não tem autenticação criptográfica. Nenhuma
chave privada, PFX ou credencial é exposta.

O perfil iOS contém apenas o certificado público da CA (não é MDM); depois de instalado, habilite a
confiança total em Ajustes › Geral › Sobre › Ajustes de Confiança de Certificados.

## Identidade da instalação e renovação

Na instalação nova o Setup solicita o nome do estabelecimento, mostra o IP local detectado (editável) e
gera um identificador persistente. Atualizações leem esses valores do `.ini` do serviço, junto com o
banco efetivamente usado. O certificado do servidor vale 365 dias; a tarefa local diária reemite com a
mesma CA quando faltarem 30 dias, atualiza o HTTP.sys e reinicia o serviço somente se ele estava em
execução. Instalações existentes com certificado público não são convertidas sem marcar a opção
explícita **Migrar para HTTPS local offline** no Setup. Se o IP mudar, reemita o certificado; a URL da
PWA também muda e pode exigir reinstalação ou novo pareamento do tablet.

## Atualizar só o frontend

```powershell
powershell -ExecutionPolicy Bypass -File scripts\publish-web.ps1
```

Gera `npm run build`, copia para `web.nova` e troca as pastas (a anterior fica em `web.anterior`).
O servidor lê a pasta a cada requisição: não precisa reinstalar nem reiniciar. Os tablets recebem a
versão nova pelo Service Worker quando estiverem sem atendimento. `-SkipBuild` usa o `dist` existente;
`-Target` aponta outra pasta `web`.

## Configuração (`RhemAliceFood.Server.ini`)

Procurado, nesta ordem: `RHEMALICE_FOOD_CONFIG`; ao lado do executável; `%ProgramData%\RhemAliceFood\`.

```ini
[Server]
DataDir=C:\ProgramData\RhemAliceFood
Bind=0.0.0.0
Port=8090
HttpsPort=8443
AllowedHosts=192.168.0.10,caixa01,pdv.restaurante.local
PublicHost=pdv.restaurante.local
WebRoot=C:\Program Files\RhemAliceFood\web
TrustProxy=false
TabletAllowHttp=false
```

Variáveis `RHEMALICE_FOOD_*` têm precedência sobre o `.ini` (`RHEMALICE_FOOD_HTTPS_PORT`,
`RHEMALICE_FOOD_PUBLIC_HOST`, ...). `HttpsPort=0` (padrão sem instalador) desliga o HTTPS.
`WebRoot` vazio = pasta `web` ao lado do executável (se tiver `index.html`); `WebRoot=none` = não
publicar. Sem configuração: loopback `127.0.0.1:8090` e dados em `%LOCALAPPDATA%\RhemAliceFood`
(console) ou `%ProgramData%\RhemAliceFood` (serviço). Logs: `<DataDir>\logs\server-AAAA-MM-DD.log`.

## HTTPS nativo (ADR-0018)

- O HTTP.sys escuta as duas portas no mesmo processo: o prefixo `https://+:<HttpsPort>/` entra no
  mesmo URL group do HTTP (`RhemAliceFood.Api.HttpSys`); o fonte do Horse não é alterado.
- TLS é detectado na própria requisição (`pSslInfo` do HTTP.sys): cookie do terminal `Secure`,
  `https_required` e a mesma origem `https://` não dependem de cabeçalho. `X-Forwarded-Proto` só
  vale com `TrustProxy=true` (quem ainda usa proxy reverso).
- Com HTTPS ligado, **páginas** pedidas por HTTP de outro dispositivo recebem 308 para a porta HTTPS
  (o próprio servidor continua com HTTP). A API não é redirecionada: **o login e as demais rotas
  `/v1` de outra máquina por HTTP recebem 403 `https_required`** (só loopback usa HTTP); o Desktop
  de outra máquina deve usar `https://...:8443` em "Configurar estação" com a CA confiável
  (chamado #12). `/health` segue liberado por HTTP, por isso "Testar conexão" responde OK mesmo assim.
- Certificado: **sempre um certificado próprio**, nunca o certificado fiscal A1.
  - **CA interna** (padrão do instalador): cada tablet instala a CA uma vez (abaixo).
  - **Domínio próprio**: certificado público (ex.: Let's Encrypt por DNS) importado em
    `LocalMachine\My`, `install-server.ps1 -CertificateThumbprint <hash> -HostNames pdv.seudominio.com.br
    -PublicHost pdv.seudominio.com.br` e um registro no DNS local (roteador) apontando o nome para o
    IP fixo do servidor. Os tablets já confiam; não há CA para instalar. Renove antes de vencer e rode
    o instalador de novo com o novo hash.
- Servidor com **IP fixo** (reserva DHCP no roteador): o certificado e o QR Code usam o IP; se ele
  mudar, rode o instalador de novo (gera certificado novo com o IP atual).

## Assistente "Rede e tablets" (Desktop)

Salão e mesas › Terminais › **Rede e tablets** (exige `terminals.read`). Consulta
`GET /v1/establishments/{e}/deployment` e mostra: serviço do Windows, portas HTTP/HTTPS,
certificado (assunto, emissor, validade), publicação do React (`web`), firewall, endereços de rede e
CA interna, com as pendências em português. Mostra o **endereço dos tablets com QR Code** (aba
Aplicativo) e o **QR Code do certificado da CA** (aba Certificado da CA). "Testar HTTPS" abre
`/health` pelo endereço escolhido a partir desta máquina, validando o certificado.

## Tablets Android (PWA)

1. **Rede:** o tablet no mesmo Wi-Fi do servidor (de preferência uma rede só do restaurante).
2. **Confiar no HTTPS (CA interna, uma vez por tablet):** no Desktop, aba "Certificado da CA", leia
   o QR Code (abre `http://<servidor>:8090/rhemalice-food-ca.crt`) e baixe o arquivo. Depois:
   Configurações › Segurança e privacidade › Mais configurações de segurança › Criptografia e
   credenciais › **Instalar certificado** › **Certificado CA** › escolha o arquivo (o nome do menu varia
   por fabricante). O Android pede o bloqueio de tela do aparelho para instalar CAs.
3. **Abrir e instalar o app:** leia o QR Code da aba "Aplicativo" (`https://<servidor>:8443/tablet`)
   no Chrome; aparece "Instalar aplicativo" (ou menu ⋮ › Instalar app). Abra pelo ícone criado.
4. **Parear:** em Terminais, selecione o terminal da mesa e **Gerar código**; digite no tablet.
5. **Fixar a tela (quiosque):**
   - Android: Configurações › Segurança › **Fixar app** (Fixação de tela / Screen pinning) ligado, com
     "Pedir PIN para liberar". Abra o app do RhemAlice-Food, toque em Recentes › ícone do app ›
     **Fixar**. O consumidor não sai do app sem o PIN.
   - Tela: desligue o bloqueio automático ou use o maior tempo; mantenha o tablet no carregador.
     Nas opções do desenvolvedor, "Permanecer ativo" mantém a tela ligada carregando.
   - Gerenciamento centralizado (Android Enterprise/MDM com modo quiosque dedicado) é opcional e fica
     a critério do restaurante; o sistema não depende dele.

## Painel público, rastreamento e comprovante (Fases F/G)

1. No Desktop, em Salão → Terminais, cadastre um terminal com tipo **Painel de exibição** e gere o
   código de pareamento. No navegador da TV, abra `http://<ip-do-servidor>:8090/painel` e informe o
   código. O cookie de painel é HttpOnly e fica restrito à projeção pública; ele não abre o
   administrativo nem as rotas do tablet. A credencial tem validade absoluta no servidor
   (`credential_days`, padrão 90); renovar o cookie não estende esse prazo. Renove pareando a TV de
   novo; revogar invalida na próxima leitura. Displays existentes recebem 90 dias na migração 028.
   HTTP para a TV só funciona com opt-in explícito `RHEMALICE_FOOD_PANEL_ALLOW_HTTP=true` (ou
   loopback); prefira HTTPS. O opt-in deve ser feito na configuração do serviço e documentado.
2. A configuração pública (modo retirada/acompanhamento, canais, tema, tempos, áudio e mensagem)
   usa `GET/PUT /v1/establishments/{id}/public-panel/settings` com `terminals.read/write`. Na
   ausência de linha, valem os padrões seguros: retirada, tema escuro, 4s, 15s de destaque, 30s
   após entrega, áudio desligado. No Desktop, a tela **Salão e mesas › Terminais › Painel público**
   edita esses campos, mostra o logotipo da empresa, permite criar/ativar/inativar a TV, parear ou
   renovar a credencial, revogar, copiar `http(s)://<servidor>/painel` e abrir a prévia.
3. O rastreio é emitido no PDV/salão para balcão, retirada e entrega. Exige `tracking.issue`;
   revogar exige `tracking.revoke`. O token aparece só no fragmento `/rastreio#t=...` e é trocado
   por cookie HttpOnly; a URL sem fragmento pode ser compartilhada pelo QR local. O QR usa o
   endereço aberto no navegador; se estiver em `localhost`, não vale para outro aparelho. Use
   sempre o IP/nome de rede do servidor.
4. Revogar o terminal no Desktop invalida o painel na próxima leitura. Revogar o token (ou emitir
   outro) invalida o rastreio; links expirados respondem de forma genérica.
5. Em HTTPS, os cookies do painel/rastreio saem `Secure`; em HTTP local, use apenas na rede do
   estabelecimento. Não publique a porta da API na internet.
6. **Comprovante não fiscal (opcional):** no link de rastreio do PDV/salão, use **Imprimir
   comprovante**. A API emite um token novo (o anterior deixa de valer), enfileira um trabalho
   `tracking` e o Desktop imprime o QR ESC/POS. O papel traz “COMPROVANTE NAO FISCAL”, código
   público e instruções; não é XML, não é NFC-e e não altera a nota. O token não fica em texto
   puro no banco: o trabalho guarda um marcador e o token cifrado por DPAPI da máquina, revelado
   somente na leitura autorizada (`print_jobs.read`). Reimprimir o mesmo trabalho mantém o token
   até expirar; gerar outro comprovante renova o link. Comprovantes impressos/falhos são removidos
   após 30 dias, salvo os referenciados por reimpressão. Sem impressora, marque a prévia como
   impressa ou configure a impressora do caixa. Restaurar o banco em outra máquina impede decifrar
   comprovantes antigos; emita novos.

## Recuperação após reinício e quedas

- **Servidor reiniciado:** o serviço sobe sozinho (início atrasado, sem usuário logado) e reinicia
  após falha (5 s, 5 s, 30 s). Migrações rodam antes de abrir as portas.
- **Tablet reiniciado:** abra o ícone do app (ou deixe o app fixado); o cookie do terminal dura
  400 dias e é renovado a cada uso, então não precisa parear de novo. O carrinho não é guardado
  (não há fila offline): sem conexão, o tablet avisa e espera.
- **Queda de rede/servidor durante o envio:** o tablet consulta o resultado pela chave do envio
  (idempotente) quando a conexão volta; nada é lançado em dobro.
- **IP do servidor mudou:** rode `install-server.ps1` de novo (certificado e QR Code novos) e
  reabra o endereço nos tablets; o pareamento continua valendo.
- **Certificado perto de vencer:** o assistente avisa com 30 dias; rodar o instalador renova.

## Modo console e diagnóstico

`RhemAliceFood.Server.exe` (Enter encerra) usa o mesmo `.ini`. Sem o instalador, fora do loopback e
sem elevação, reserve as URLs uma vez:
`netsh http add urlacl url=http://+:8090/ sddl=D:(A;;GX;;;BU)` (e `https://+:8443/` com HTTPS).
`/health` responde sem autenticação nas duas portas.

## Desktop em outra máquina

**Regra do produto: uma instalação (servidor) por rede.** Em cada máquina cliente rode o Setup e escolha a aba
**Terminal** (não "Servidor"): ele instala só o Desktop e grava o endereço do servidor da rede (seção "Servidor ou
Terminal" acima, a partir da versão seguinte à 0.9.40). Escolher "Servidor" numa segunda máquina cria um
servidor próprio, que é o erro do chamado #5 (o Desktop mostrou "serviço parado"). Sem o Setup (versões até a
0.9.40, ou instalação manual): copie `RhemAliceFood.Desktop.exe`, `libsodium.dll` e a pasta `styles` da pasta de
instalação do servidor (`C:\Program Files (x86)\RhemAliceFood`) para uma pasta do cliente, abra o Desktop e use
"Configurar estação" com o endereço do servidor.

Em "Configurar estação" use `https://192.168.0.10:8443` ou `https://pdv.restaurante.local:8443` (a
máquina precisa confiar na CA: importe `rhemalice-food-ca.crt` em "Autoridades de Certificação Raiz
Confiáveis" do computador; baixe-a em `http://<servidor>:8090/setup`). Endereço `http://IP:8090` de
outra máquina responde ao `/health`, mas o login recebe HTTP 403 (`https_required`). `RHEMALICE_FOOD_API_URL` tem precedência.

## Proxy reverso (opcional, legado)

Não é necessário. Quem já usa mantém `Bind=127.0.0.1`, `TrustProxy=true` e `HttpsPort=0`
(`X-Forwarded-For`/`X-Forwarded-Proto`). React hospedado fora do servidor: build com
`VITE_API_BASE_URL` e a origem em `AllowedOrigins` (as rotas `/v1/tablet/` nunca aceitam outra origem).

## Tablets por HTTP (somente testes)

`TabletAllowHttp=true` (`RHEMALICE_FOOD_TABLET_ALLOW_HTTP`) aceita tablets por HTTP na rede; sem
HTTPS o Android não instala o app nem registra o Service Worker. O assistente mostra a pendência
`tablet_http_allowed`. Não use em produção.

## Backup e e-mail

Use a tela **Backup** do Desktop: diretório, agendamento diário/semanal no serviço, retenção,
execução manual, histórico e restauração validada com cópia preventiva. A configuração SMTP
(convite, recuperação de senha e avisos) fica em **Backup > E-mail**.

Detalhes e procedimento de restauração: [backup-email.md](backup-email.md).

## Atualização de banco com atendimento aberto (Fases D/E)

Procedimento preferencial: executar fora do horário de atendimento, com todas as comandas
encerradas e o caixa fechado.

1. Gere o backup online acima e copie também `<DataDir>\images`, o `.ini` e a chave de assinatura.
2. Pare o serviço `RhemAliceFood` (ou a instância de console), instale o pacote novo e inicie.
   As migrações rodam antes de o servidor abrir as portas. Em caso de erro, o serviço não sobe e o
   log registra a migração; restaure o backup em vez de editar o banco.
3. Valide `/health`, login, uma empresa/filial, produto, comanda antiga, pagamento e documento
   fiscal. Abra `/pedidos`: mesas ocupadas devem continuar aparecendo com a comanda existente.
4. Comandas enviadas **antes** da migração 024 não recebem projeção/histórico de produção
   inventado. Elas continuam no salão e no PDV; a cozinha não deve reenviar itens antigos
   automaticamente. Se houver atendimento aberto na janela de atualização, acompanhe essas
   comandas pelo Desktop/PDV até o encerramento e evite tratá-las como itens novos do KDS.
5. A migração 025 marca como `pending` a produção cancelada cujo item comercial ainda está ativo.
   A comanda não fecha enquanto a pendência não for resolvida no salão (cancelar o item ou manter
   a cobrança com justificativa autorizada).
6. Reinicie o serviço uma segunda vez e confirme que ele sobe normalmente: a reexecução das
   migrações deve ser um no-op (histórico/checksum conferidos).

Recuperação: pare o serviço, rode `gbak -c` do backup sobre o caminho do banco, restaure
`images`, suba o serviço e repita as validações. Nunca apague ou recrie o banco de produção para
“resolver” uma migração.

## Máquina de desenvolvimento (IDE)

Com o RAD Studio fechado: `powershell -ExecutionPolicy Bypass -File scripts\setup-dev.ps1`
(sem Visual Studio 2022, acrescente `-SodiumDll <caminho da libsodium.dll>`). O script baixa as
dependências fixadas (Trysil, Horse, Firebird, Fortes Report antes do ACBr, ACBr congelado),
instala na IDE os pacotes visuais (Virtual TreeView e RhemAlice-Food), grava o Library Path com
caminhos absolutos e faz um build completo para deixar os arquivos de execução em `build\delphi`.
ACBr e Fortes não têm componente em nenhum `.dfm` do projeto, então não precisam de pacote.
Parar o servidor iniciado em segundo plano: encerre o processo `RhemAliceFood.Server.exe` (ou
sinalize o evento `Local\RhemAliceFoodServerStop`). Teste do HTTPS nativo (PowerShell elevado):
`python scripts\test-https.py` (certificado temporário, removido no fim).
