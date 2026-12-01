# Implantação do RhemAlice-Food Server

O servidor é independente dos clientes. Desktop, React/PWA, tablets e integrações acessam
só a API REST. O banco (Firebird Embedded) fica no servidor e nunca é exposto na rede.

## Pacote

Saída do `scripts\build-delphi.cmd` (padrão `build\delphi`):

- `RhemAliceFood.Server.exe` e `RhemAliceFood.AdminTool.exe`;
- `libsodium.dll` e a pasta `firebird\` (runtime embutido + `firebird.conf` do projeto);
- a pasta `fiscal\schemas\NFe` (XSD da NF-e/NFC-e usados pelo ACBr, ADR-0017). É obrigatória
  para qualquer operação fiscal. A emissão usa a criptografia do Windows, então não há DLL
  de OpenSSL;
- licenças `Horse-LICENSE.txt`, `Trysil-LICENSE.md`, `firebird\IDPLicense.txt`/`IPLicense.txt`;
- opcional: build do React (`src\web\dist`) para publicar pelo servidor.

## Configuração (`RhemAliceFood.Server.ini` ao lado do executável)

```ini
[Server]
DataDir=C:\ProgramData\RhemAliceFood
Bind=0.0.0.0
Port=8090
AllowedHosts=192.168.0.10,servidor-pdv,pdv.minhaempresa.local
AllowedOrigins=
WebRoot=C:\RhemAliceFood\web
TrustProxy=false
TabletAllowHttp=false
```

Variáveis `RHEMALICE_FOOD_*` têm precedência sobre o `.ini`. Sem configuração: loopback
`127.0.0.1:8090` e dados em `%LOCALAPPDATA%\RhemAliceFood` (console) ou
`%ProgramData%\RhemAliceFood` (serviço). Logs: `<DataDir>\logs\server-AAAA-MM-DD.log`.

## Primeira instalação

1. Copie o pacote para, por exemplo, `C:\RhemAliceFood`.
2. Banco novo: basta abrir o `RhemAliceFood.Desktop.exe` nesta máquina. Como no Consumer, ele sobe o
   servidor local (o serviço, se instalado; senão `RhemAliceFood.Server.exe --background`), o
   servidor cria e migra o banco e, sem nenhum usuário, o Desktop pede o administrador
   (`POST /v1/setup/administrator`, aceito só na própria máquina do servidor e só uma vez; senha
   com no mínimo 6 caracteres). Pelo console continua valendo
   `RhemAliceFood.AdminTool.exe bootstrap`. Vindo da versão
   SQLite: `RhemAliceFood.AdminTool.exe import-sqlite` (o `.sqlite3` é preservado).
3. Serviço (PowerShell elevado):
   `powershell -ExecutionPolicy Bypass -File scripts\install-service.ps1 -BinaryPath C:\RhemAliceFood\RhemAliceFood.Server.exe`
   Início automático (atrasado), LocalSystem, sem usuário logado, reinício após falha.
   Parar/iniciar: `sc stop RhemAliceFoodServer` / `sc start RhemAliceFoodServer`.
   Remover: `install-service.ps1 -Uninstall` (dados e configuração ficam).
4. Firewall: libere só a porta da API na rede privada
   (`New-NetFirewallRule -DisplayName "RhemAlice-Food API" -Direction Inbound -Protocol TCP -LocalPort 8090 -Profile Private -Action Allow`).

Modo console para diagnóstico: `RhemAliceFood.Server.exe` (Enter encerra). Fora do
loopback e sem elevação, reserve a URL do HTTP.sys uma vez:
`netsh http add urlacl url=http://+:8090/ user=Todos`.

## Rede local (tablets, celulares, computadores)

- `Bind=0.0.0.0` e `AllowedHosts` com o IP fixo e/ou nome do servidor; o cabeçalho Host de
  outros nomes é recusado (`invalid_host`).
- React publicado pelo servidor (`WebRoot`): os dispositivos abrem `http(s)://servidor:porta/`;
  as rotas `/v1` e `/health` continuam iguais.
- Desktop VCL em outra máquina: `RHEMALICE_FOOD_API_URL=https://pdv.minhaempresa.local`.
- React hospedado fora do servidor: build com `VITE_API_BASE_URL` e a origem em `AllowedOrigins`.
- Rotas do React: `/admin` (consultas web) e `/tablet` (autoatendimento da mesa, PWA). Produção
  usa o `dist` de `npm run build` copiado para `WebRoot`, nunca `npm run dev`. Atualizar o
  frontend = substituir o conteúdo de `WebRoot`; os tablets recebem a versão nova pelo Service
  Worker quando estiverem sem atendimento. Service Worker e instalação da PWA só funcionam em
  HTTPS (ou `localhost`); o roteiro de HTTPS/DNS/quiosque é a Fase 9.6
  (`docs/architecture/pwa-phase-handoff.md`).

## HTTPS em produção

Credenciais e tokens não devem trafegar em HTTP sem proteção. Decisão (ADR-0018): o próprio
`RhemAliceFood.Server.exe` serve API, React e PWA com **HTTPS nativo do HTTP.sys** (certificado
próprio associado por `netsh http add sslcert`, nunca o certificado fiscal A1), configurado pelo
instalador na Fase 9.6. Proxy reverso (IIS/Caddy/nginx) não é dependência de produção; quem já
usa um mantém `Bind=127.0.0.1` e `TrustProxy=true` (`X-Forwarded-For`/`X-Forwarded-Proto`).

Tablets de autoatendimento (Fase 9.2): o cookie do terminal recebe `Secure` quando a requisição
chega por HTTPS. Por HTTP, a API só aceita o tablet a partir do próprio servidor (loopback); na
rede local, só com `TabletAllowHttp=true` (`RHEMALICE_FOOD_TABLET_ALLOW_HTTP`), opção explícita
para testes antes do HTTPS — não use em produção.

## Backup

Online: `firebird\gbak.exe -b C:\ProgramData\RhemAliceFood\rhemalice-food.fdb backup.fbk -user SYSDBA`.
Também copie `<DataDir>\images`. Restauração: `gbak -c` com o serviço parado.

## Máquina de desenvolvimento (IDE)

Com o RAD Studio fechado: `powershell -ExecutionPolicy Bypass -File scripts\setup-dev.ps1`
(sem Visual Studio 2022, acrescente `-SodiumDll <caminho da libsodium.dll>`). O script baixa as
dependências fixadas (Trysil, Horse, Firebird, Fortes Report antes do ACBr, ACBr congelado),
instala na IDE os pacotes visuais (Virtual TreeView e RhemAlice-Food), grava o Library Path com
caminhos absolutos e faz um build completo para deixar os arquivos de execução em `build\delphi`.
ACBr e Fortes não têm componente em nenhum `.dfm` do projeto, então não precisam de pacote.
Parar o servidor iniciado em segundo plano: encerre o processo `RhemAliceFood.Server.exe` (ou
sinalize o evento `Local\RhemAliceFoodServerStop`).
