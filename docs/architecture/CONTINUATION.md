# Continuação da refatoração por feature

Retrato em 2026-12-07. Histórico e decisões: [refactoring-roadmap.md](refactoring-roadmap.md).

## Onde está

A migração do servidor para a estrutura por feature está concluída: um caso de uso por unit,
sem motor genérico de cadastros, sem agregados de serviços, domínio sem ORM, API sem acesso
direto à infraestrutura fora dos módulos. Desktop em view + controller + gateway; web já
organizada por feature. Horse mantido; Dext suspenso. Trysil só na infraestrutura.

## Como criar uma feature

`python scripts/new_feature.py --name Brand --plural Brands` gera a parte do servidor de um
cadastro por filial (modelo: `Floor.Room`) e registra nos projetos e no Bootstrap. Migração,
permissões, testes e tela são manuais.

Contrato HTTP: rotas, campos, códigos de erro, `ETag`/`If-Match`, `Location`, paginação, `?q=`,
`?sort=` e filtros são consumidos pelo Desktop e pela web.

Exceção nova de uma feature: tratá-la em `Api.<Feature>.Errors` (não em `Api.Middlewares`).

## Dívida que o verificador ainda aponta

R1, R5, R6, R11, R12 e agregados estão zerados e bloqueiam. Restam, sem poder crescer:

- R3/R4: dependências entre features (ex.: pedidos usa catálogo, clientes e estoque;
  autoatendimento usa pedidos). Remover exige portas próprias em cada consumidor.
- R2 (2): o Shell do Desktop usa o autoatendimento.
- R7 (4) e R8 (2): referências de projeto do Desktop/Android e duas telas sem controller.
- R10: units acima de 400 linhas, principalmente controllers de autoatendimento e pedidos.

## Decisões em aberto

- Consolidar as migrações num esquema único descarta bancos existentes: não foi feito.
- Instalador, atualização e desempenho (Fase 6 do roteiro) não foram tratados.
- `GetSalesReport` perde a auditoria de acesso negado por causa do rollback.
- Corpo inválido enviado por usuário sem permissão pode responder 422 em vez de 403.
- Aprovação visual das telas; substituir ou não o DPAPI; artefatos versionados em
  `src/delphi/android/Android64/`.

## Armadilhas

- `FireDAC.ExecSQLScalar` sem linhas devolve `Empty`, não `Null`.
- `scripts\build-delphi.cmd` atualiza a instalação local. Para só compilar:
  `RHEMALICE_FOOD_NO_DEPLOY=1`.
- Vários arquivos têm BOM e CRLF; `build-delphi.cmd` não é UTF-8.

## Validar

```text
scripts\build-delphi.cmd
build\delphi\RhemAliceFood.Tests.exe -exit:Continue
python scripts\check_architecture.py
python scripts\test-<area>-api.py
```

Referência: servidor 161/161 e as 20 suítes de API citadas pelo nome das áreas.
