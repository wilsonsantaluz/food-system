# Contratos iniciais da API

Base path: `/`. API em preparacao; os contratos abaixo nao representam a
implementacao dos modulos de negocio.

## `GET /health`

Verifica se o processo HTTP local respondeu. Disponivel sem banco de dados.

- Resposta `200 OK`, `Content-Type: application/json; charset=utf-8`:

  ```json
  { "status": "ok" }
  ```

- Qualquer outra rota GET responde `404 Not Found` com corpo JSON que identifica
  erro `not_found`.
- Esta rota nao consulta SQLite, nao autentica usuarios e nao indica que
  funcionalidades comerciais estejam prontas.
- O servidor desta etapa liga apenas em `127.0.0.1`. Exposicao remota requer
  decisao explicita de autenticacao, autorizacao e rede.

## Convencoes propostas para validacao

Rotas de negocio aguardam definicao de recursos, formatos de identificadores,
limites de paginacao, filtros, ordenacao, politica de versao, esquema de erro,
requisitos de idempotencia, autenticacao, papeis, permissoes e codigos HTTP.

Nenhuma rota `POST`, `PUT`, `PATCH` ou `DELETE` operacional esta implementada.
