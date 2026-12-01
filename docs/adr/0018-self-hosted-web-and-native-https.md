# ADR-0018: React hospedado pelo próprio servidor e HTTPS nativo do HTTP.sys

- **Status:** aceito (decisão do responsável, 2026-12-01); **implementado na Fase 9.6** (2026-12-01)
- **Complementa:** ADR-0015 (Horse + HTTP.sys). **Substitui** a recomendação anterior de proxy
  reverso (Caddy/IIS/nginx) em `docs/deployment.md` e no plano da 9.6.

## Contexto

A instalação no restaurante deve ser a de um produto comercial autocontido para Windows. Os
tablets (PWA) precisam de HTTPS na rede local: fora de `localhost`, o navegador só registra o
Service Worker, permite instalar o app e guarda o cookie `Secure` do terminal sob HTTPS.

## Decisão

1. **Um só servidor HTTP em produção:** `RhemAliceFood.Server.exe` (Horse + HTTP.sys) serve a API
   REST, o React administrativo, a PWA do tablet e as futuras telas de garçom e cozinha, na
   **mesma origem**. Node.js e Vite só existem no desenvolvimento e no build (`npm run build`).
   Nginx, IIS, Apache e Caddy não são dependências de produção.
2. **Reaproveitar `TApiPipeline.StaticFiles`** (`Api.Middlewares`), sem outro servidor HTTP:
   `src/web/dist` é distribuído numa pasta `web` ao lado dos executáveis e `WebRoot` aponta
   para ela por padrão. Requisitos preservados ou acrescentados na 9.6:
   - fallback do React Router (`index.html`) só fora de `/v1` e `/health`; rota inexistente da
     API continua 404 JSON (nunca `index.html`);
   - MIME corretos: `.webmanifest` e `.json` já corrigidos na 9.1 (a tabela do Horse não conhece
     o primeiro e troca o segundo pelo formato do FireDAC); conferir `.js`, `.css`, `.woff2`,
     `.svg`, `.png`, `.ico`;
   - cache: `assets/` com hash = `immutable`; `index.html`, `sw.js` e manifesto = `no-cache`;
   - proteção contra path traversal mantida (testes em `test-server-infra.py`);
   - atualizar o frontend = substituir a pasta `web`, sem reinstalar o resto.
3. **HTTPS nativo do HTTP.sys** antes de qualquer proxy. Investigação (Horse `1a4157e0`,
   `Horse.Provider.HttpSys.pas`): o provider registra **um** prefixo fixo
   `http://<host|+>:<porta>/` (`HttpAddUrlToUrlGroup`, linha ~2068), mas expõe
   `THorseProvider.UrlGroupId` e a estrutura da requisição traz `pSslInfo`. Caminho previsto:
   acrescentar o prefixo `https://+:<porta>/` ao mesmo URL group depois do `Listen` (ou um ajuste
   mínimo e versionado no provider, se necessário) e detectar TLS por `pSslInfo <> nil`, sem
   depender de `X-Forwarded-Proto`. O certificado é associado por `netsh http add sslcert`
   (ou `HttpSetServiceConfiguration`). Proxy externo só com limitação técnica comprovada.
4. **Certificado TLS próprio**, nunca o certificado fiscal A1. Duas opções documentadas: CA
   interna instalada nos tablets Android (Configurações › Segurança › Instalar certificado CA)
   ou domínio próprio com certificado público e DNS local.
5. **Instalação automatizada e reversível:** serviço do Windows independente do Desktop,
   regra de firewall, URL ACL (`netsh http add urlacl`) e binding SSL criados pelo instalador
   com idempotência e tratamento de erro, e removidos na desinstalação. Binários em
   `Program Files`; dados graváveis (banco, imagens, logs, configuração) em `ProgramData`.
6. **Assistente de configuração** (planejado, interface administrativa): estado do serviço,
   portas HTTP/HTTPS, certificado, endereços de rede, teste de conectividade, verificação da
   publicação do React, endereço dos tablets com QR Code da PWA e diagnóstico de firewall e
   certificado.

## Consequências

- Até a 9.6, `TabletAllowHttp=true` (explícito) permite testar tablets por HTTP na rede local;
  o padrão recusa HTTP fora do loopback (`https_required`) e o cookie do terminal recebe
  `Secure` quando a requisição chega por HTTPS.
- `TrustProxy` continua existindo para quem já usa proxy, mas deixa de ser o caminho padrão.
- Linux/Docker (SaaS futuro) usa outro provider do Horse; lá TLS fica no ingress da plataforma.

## Implementação (Fase 9.6)

- `Api/RhemAliceFood.Api.HttpSys.pas`: `AddHttpsListener` acrescenta `https://+:<HttpsPort>/` ao URL
  group do provider (`THorseProviderHttpSys.UrlGroupId`) logo após o `Listen`; `RequestIsTls` lê
  `HTTP_REQUEST.pSslInfo` pelo RTTI do campo `FRequest` de `THttpSysRawRequest`. **Sem alteração no
  fonte fixado do Horse** (o lock continua conferindo a árvore limpa). Se uma versão futura do Horse
  renomear o campo, `RequestIsTls` falha com mensagem explícita (coberto por `test-https.py`).
- HTTP e HTTPS em portas diferentes (8090/8443 por padrão): o HTTP.sys associa o certificado por
  IP:porta. `TApiRequestContext.Secure` concentra a decisão (TLS real ou `X-Forwarded-Proto` com
  `TrustProxy`).
- `WebRoot` padrão = pasta `web` ao lado do executável; MIME por tabela própria; com HTTPS ligado,
  páginas pedidas por HTTP da rede recebem 308 para a porta HTTPS; `/rhemalice-food-ca.crt` serve a CA
  interna por HTTP.
- `scripts/install-server.ps1` (instalação/atualização/remoção) e `scripts/publish-web.ps1` (só o
  frontend). Assistente no Desktop: Salão e mesas › Terminais › Rede e tablets, sobre
  `GET /v1/establishments/{e}/deployment`.

