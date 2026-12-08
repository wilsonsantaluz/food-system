# ADR-0028: organização por contextos de negócio

Status: aceito (proprietário, 2026-12-08). Substitui, no servidor, a granularidade do ADR-0026.

## Decisão

O RhemAliceFood é um monólito modular com Clean Architecture, organizado por **contextos de
negócio**: Dashboard, Sales, Catalog, Floor, Stock, People, Financial, Fiscal, Administration.
Printing (serviço transversal) e PublicPanel são contextos próprios, fora de Sales. A coesão
funcional define a divisão, não a quantidade de tabelas, entidades ou operações CRUD.

Ficam **revogadas** as regras de um controller, service, factory ou use case obrigatório por
entidade ou por operação, e de uma unit por método CRUD. Também não existe obrigação de exatamente
um controller ou service por contexto.

## Estrutura (servidor)

```
src/delphi/
  Domain/Core/                          base de entidade (TScopedEntity), listagem, IScopedRepository<T>
  Domain/Entities/<Contexto>/           entidades e regras (RhemAliceFood.Domain.<Contexto>.<Entidade>)
  Domain/Repositories/<Contexto>/       contratos (RhemAliceFood.Domain.<Contexto>.Repositories)
  Application/Core/                     TScopedService, TCaller, transação, autorização
  Application/Services/<Contexto>/      serviços coesos, DTOs, mappers
  Application/UseCases/<Contexto>/      fluxos com identidade própria (pagamento, fiscal, mensageria)
  Infrastructure/Core/                  TAppDbContext, TRepository<TRow,TEntity>, TEntityRepository
  Infrastructure/Repositories/<Contexto>/  linhas Trysil e repositórios especializados
  Api/Core/                             Http, Resources, Json (serialização central)
  Api/Controllers/                      um controller por contexto (dividir só com motivo real)
  Bootstrap/RhemAliceFood.Bootstrap.Services.pas   uma factory por serviço, por requisição
```

## Regras

- Infraestrutura compartilhada: um `TAppDbContext` por requisição, o repositório genérico Trysil,
  um mecanismo transacional e uma serialização. Nada disso é duplicado por contexto.
- CRUD convencional usa o Trysil (`TEntityRepository` + `ListSpec`); SQL escrito à mão só para o
  que não é CRUD (trava de linha, saldos, relatórios).
- Um serviço pode usar vários repositórios na mesma transação; repositórios não fazem commit.
- Entidades são do contexto de persistência; serviços devolvem DTOs por valor.
- Controllers leem e escrevem DTOs por `RhemAliceFood.Api.Core.Json`; não montam JSON campo a
  campo. Rotas, códigos de erro, `ETag`/`If-Match`, `Location` e paginação não mudam.
- CQRS continua permitido, sem fragmentação física obrigatória.

## Migração

Contexto por contexto, num lote compilável que consolida e adota o Trysil ao mesmo tempo, e
apaga a implementação antiga. Tabelas recebem `rowid` + `seq_<tabela>` por migração aditiva.
Referência: People (clientes, endereços, conta-corrente, fornecedores; migração 033).
Ordem e estado: [CONTINUATION](../architecture/CONTINUATION.md).

## Consequências

- Menos units, factories e chamadas de delegação; um lugar por contexto para ler o fluxo.
- Enquanto houver contextos legados, convivem `TScopedUseCase<T>` (derivado de `TScopedService`),
  `Infrastructure.Core.ScopedTable` e `Api.<Feature>.Module`; saem com o último contexto migrado.
- `scripts/check_architecture.py` aceita `<anel>/<tipo>/<Contexto>` (R5) e `Api/Controllers`.
