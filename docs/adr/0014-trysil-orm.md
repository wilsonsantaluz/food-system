# ADR-0014: Trysil como ORM do CRUD, começando por Organization

- **Status:** aceito (decisão do responsável, 2026-11-29)
- **Data:** 2026-11-29
- **Dependência:** Trysil v2.1.0, commit `5db6fdbc37dc446a7bf4c364fd7dda2e9083e92a`,
  licença BSD-3-Clause (`dependencies/trysil.lock.json`, `scripts/prepare-trysil.ps1`).

## Decisão

Usar o Trysil para o CRUD dos módulos, a começar por grupos, empresas e
estabelecimentos (`RhemAliceFood.Infrastructure.Organization`). Os demais módulos
migram pelo mesmo padrão quando forem tocados (ADR-0011).

## Como o Trysil foi encaixado sem mudar esquema, contrato nem dados

| Restrição | Solução |
|---|---|
| Chave primária do Trysil é `Int32`; as tabelas usam UUID texto | a chave técnica do Trysil é o `rowid` implícito do SQLite (tabelas sem `WITHOUT ROWID`); o UUID `id` continua sendo a chave de negócio, buscada por filtro parametrizado. O `rowid` não sai da Infrastructure |
| O `INSERT` do Trysil grava a versão literal `0`; o esquema exige `version ≥ 1` (ETag inicial `"1"`) | `TRhemSQLiteConnection` substitui a sintaxe de INSERT (ponto de extensão virtual do Trysil) para gravar `1`. O UPDATE é o do próprio Trysil: `WHERE rowid AND version = :esperada`, com `version + 1` |
| Mesma transação para autorização, CRUD e auditoria | a subclasse de conexão expõe a `TFDConnection` nativa; autorização e auditoria continuam em SQL parametrizado próprio, na mesma transação |
| Configuração SQLite do ADR-0006 | a conexão aplica `BEGIN IMMEDIATE` (`xiSnapshot`), `LockWait`, BusyTimeout 5 s, sem shared cache, journal DELETE, synchronous FULL e `foreign_keys=ON` |
| Records no domínio (ADR-0011) | o Trysil mapeia classes com atributos; essas classes (`TEconomicGroupRow` etc.) ficam só na Infrastructure e são convertidas em `TOrganizationEntity` pelo `Restore` do domínio |
| CNPJ opcional precisa ser `NULL` (índice único parcial) | coluna `TTNullable<String>` |
| Sequência | `[TSequence]` → `MAX(rowid)+1`, calculado dentro da transação `IMMEDIATE` |

Contratos `IOrganizationRepository`, Application, API, esquema e checksums de
migração ficaram inalterados.

## Revisão 2026-11-29 — estrutura no estilo Entity Framework (decisão do responsável)

- As **entidades** ficam em `Domain/Entities` como classes mapeadas por atributos do
  Trysil, com as regras de negócio dentro delas (`Define`, `Change`, `Validate`). O mesmo
  vale para Data Annotations no EF. O Domain depende só de `Trysil.Attributes` e
  `Trysil.Types` (nenhum FireDAC, SQL ou HTTP). Isto revisa a regra "records sem atributos
  de persistência" do ADR-0011 para os módulos migrados ao Trysil.
- **Contratos de repositório** em `Domain/Interfaces`; **implementações** em
  `Infrastructure/Repositories` sobre um `TRepository<T>` genérico, sem SQL escrito à mão.
- **`TAppDbContext`** (`Infrastructure/Context`) é o DbContext: um por requisição, com
  identity map ligado. As entidades pertencem a ele e são liberadas com ele; ninguém
  chama `Free` em entidade.
- **Controllers** em `Api/Controllers`; a **Composition Root** em
  `Bootstrap/RhemAliceFood.Bootstrap.DependencyInjection` instancia controllers, serviços e
  repositórios (ADR-0012).
- Exceção documentada: `audit_events` (sem coluna de versão) e a regra de concessão
  com vários `EXISTS` (`Infrastructure/Security`) continuam em SQL parametrizado.

## Revisão 2026-11-29 — reconciliação e Firebird (ADR-0016)

A tabela "Como o Trysil foi encaixado" descreve o piloto original (classes de linha na
Infrastructure convertidas para records de domínio). **Ela está substituída** pela revisão
acima: o padrão vigente é **uma única classe por entidade**, em `Domain/Entities`, mapeada
diretamente com `Trysil.Attributes`/`Trysil.Types` e com o comportamento de negócio. Não se
cria uma segunda representação só para tirar atributos de ORM. No Firebird, a chave técnica
`rowid` é coluna real preenchida pelo gerador `seq_<tabela>` (`[TSequence]`), a conexão é
`TRhemFirebirdConnection` (mesma troca da sintaxe de INSERT para gravar `version = 1`) e as
transações seguem o ADR-0016. As linhas da tabela sobre configuração SQLite, `MAX(rowid)+1`
e `VACUUM` deixam de valer.

## Consequências

- Cada tabela migrada ganha uma classe de linha com atributos e uma conversão para o
  record de domínio.
- O `rowid` de tabela sem `INTEGER PRIMARY KEY` pode ser renumerado por `VACUUM`.
  Isso não afeta o produto: o `rowid` só é usado dentro da mesma transação em que
  foi lido, e as buscas usam o UUID. `VACUUM` continua proibido nas migrações (ADR-0002).
- `build-delphi.cmd` exige o fonte preparado em `build\deps\Trysil`. A licença é copiada
  para `build\delphi\Trysil-LICENSE.md` e deve acompanhar a distribuição.
