# Contratos iniciais da API

Base path: `/`. API em preparacao; os contratos abaixo nao representam a
implementacao dos modulos de negocio.

## `GET /health`

Verifica se o processo HTTP local respondeu. A inicializacao agora prepara o
SQLite e valida migracoes antes de abrir a porta; a requisicao nao consulta o banco.

- Resposta `200 OK`, `Content-Type: application/json; charset=utf-8`:

  ```json
  { "status": "ok" }
  ```

- Qualquer outra rota GET responde `404 Not Found` com corpo JSON que identifica
  erro `not_found`.
- Metodos diferentes de GET em `/health` respondem `405`, `Allow: GET` e
  `error: method_not_allowed`. Outros caminhos respondem `404`.
- Respostas do adaptador incluem `X-Request-ID` gerado pelo servidor e
  `Cache-Control: no-store`. Erros possuem o formato
  `{"error":"not_found","request_id":"{GUID}"}`; o ID coincide com o header.
  Excecoes tratadas retornam `500` com `error: internal_error`, sem detalhes internos.
  Erros de protocolo rejeitados pelo proprio Indy antes do adaptador podem
  seguir seu formato nativo; o contrato cobre requisicoes encaminhadas ao handler.
- Esta rota nao consulta SQLite, nao autentica usuarios e nao indica que
  funcionalidades comerciais estejam prontas.
- O servidor desta etapa liga apenas em `127.0.0.1`. Exposicao remota requer
  decisao explicita de autenticacao, autorizacao e rede.

## Convencoes propostas para validacao

Rotas de negocio aguardam definicao de recursos, formatos de identificadores,
limites de paginacao, filtros, ordenacao, politica de versao, esquema de erro,
requisitos de idempotencia, autenticacao, papeis, permissoes e codigos HTTP.

Nenhuma rota `POST`, `PUT`, `PATCH` ou `DELETE` operacional esta implementada.

## Contrato inicial da Etapa 3

`openapi.json` versiona os contratos de organizacao e sessao, com indicacao por
operacao de `planned` ou `implemented`. Neste incremento apenas `/health` esta
implementado: nenhuma rota comercial foi exposta por documenta-la.
O futuro bootstrap sera uma ferramenta local de console, nao uma rota publica.

Atualizacao 3.1: POST `/v1/sessions` e GET/DELETE `/v1/sessions/current` estao
implementados para o desktop, com auditoria e sessao opaca. Somente consulta da
propria identidade e logout estao liberados apos login; organizacoes continuam
sem endpoints ate receberem RBAC/escopo. Bootstrap/recuperacao sao comandos locais.
O OpenAPI indica o estado por operacao. Nao ha autenticacao browser/CORS habilitada.

Organizacoes usam GUID canonico, pagina a partir de 1, tamanho padrao 25/maximo100,
ETag forte e If-Match nas alteracoes. CRUD depende de sessao e permissao atomica
no escopo resolvido pelo servidor. Browser cookie/CSRF permanece condicionado a
same-origin controlado e HTTPS; desktop guardara token opaco somente em memoria.
Ver ADR-0004 e `database-model.md`. Execute `python scripts/test-contracts.py`
para verificar referencias, seguranca declarada, precondicoes e IDs de operacao.
Esse verificador e de consistencia do projeto; nao substitui validador OpenAPI completo.
