# ADR-0015: Horse com provider HTTP.sys como transporte REST

- **Status:** aceito (decisão do responsável, 2026-11-29)
- **Substitui:** o adaptador Indy manual (`Api.Server` com roteamento próprio) e a regra
  "preservar o Indy" do AGENTS.md.
- **Dependência:** Horse 3.3.16, commit `1a4157e0`, MIT (`dependencies/horse.lock.json`,
  `scripts/prepare-horse.ps1`). Compilado do fonte, sem Boss e sem pacotes.

## Decisão

- REST sobre o **Horse**: rotas, parâmetros, query, middlewares, request/response e
  escopo por requisição (`THorseRequest.Services`) do próprio framework.
- Transporte **HTTP.sys** (`Horse.Provider.HttpSys`, define `HORSE_PROVIDER_HTTPSYS`):
  primeiro da lista avaliada, embutido no Horse (sem DLL nem pacote), estável com
  Delphi 13 Win32 e com parada graciosa. O spike comparou HTTP.sys e IOCP: Host arbitrário
  chega à aplicação, corpo lido sob demanda (limites antes da leitura), binário, 204 e 500
  requisições concorrentes sem falha. mORMot 2 e CrossSocket são pacotes externos e não
  foram necessários.
- O transporte é substituível por define (`RHEMALICE_FOOD_HTTP_PROVIDER` = HTTPSYS | IOCP |
  INDY no `build-delphi.cmd`). No Linux/Docker será `HORSE_PROVIDER_EPOLL` (HTTP.sys só
  existe no Windows).
- Middlewares próprios só onde o contrato exige formato específico: envelope
  `{"error","request_id"}`, códigos 401/403/412/428/429, CORS por lista configurável e
  Host permitido. `horse-jhonson`, `handle-exception` e `horse-cors` alterariam esses
  contratos e não foram adotados.
- Um único executável: console (debug) e serviço do Windows (`--service <nome>`), com o
  mesmo `TServerHost`.

## Consequências

- HTTP.sys exige reserva de URL para escutar fora do localhost ou em `+` (rede local):
  o serviço roda como LocalSystem; em console sem elevação use
  `netsh http add urlacl url=http://+:8090/ user=Todos`.
- URLs não canônicas (`..`, `%2e%2e`) são recusadas pelo kernel com 403 antes da aplicação.
- IPv6: o provider informa `127.0.0.1` como IP remoto de clientes IPv6 (limitação do
  Horse 3.3.16); a auditoria registra esse valor nesses casos.
- 404/405 do roteador saem no envelope JSON pelo hook `OnResponse`; o cabeçalho `Allow`
  é o do Horse.
