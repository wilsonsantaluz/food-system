# ADR-0027: Dext substitui o Horse

> **Suspenso (2026-12-07):** memória e handles crescem sob carga. O Horse (ADR-0015) continua.
> A implementação está no branch `spike/dext-transport`.

Status: aceito (proprietário, 2026-12-07); implementado na Fase 2. Substitui o ADR-0015.

- Dext v1.0.1, HTTP.sys, sem fachada de compatibilidade.
- HTTP e HTTPS: um `IWebHost` próprio com dois `TDextNativeWebServer` sobre o mesmo pipeline e DI
  (prova em `C:\Work\dext-dual-listener-poc`; HTTPS testado na Fase 1).
- Encerramento **sem drenagem** de requisições (decisão do proprietário).
- Atenção: prefixo já registrado é tolerado, e falta de URL ACL cai para loopback sem erro.
- `IoThreadCount = 64` como valor inicial configurável (o padrão, 4 por processador, dobrou a
  latência com 100 clientes).
- O roteador guarda um nome de parâmetro por posição e escreve 404/405 em texto puro:
  `RhemAliceFood.Api.Core.Routes` registra por posição e responde 404/405 antes dele.
- A query chega decodificada byte a byte; `Api.Common` relê como UTF-8.
- Corpo acima de 16 MiB é descartado pelo motor sem resposta (não há 413 sem alterar o Dext).
- O fallback SPA é middleware próprio; o `UseStaticFiles` do Dext não tem.
