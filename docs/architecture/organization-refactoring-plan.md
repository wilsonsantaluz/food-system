# Plano de refatoração do módulo Organization (piloto — Fase 3)

- **Data:** 2026-11-29
- **Decisões:** D2 (piloto), D3/D4 (ADR-0013: estágio S1 apenas), D6 (ADR-0012),
  D7 (gradual), D8 (migrações imutáveis), D11 (inglês).
- **Pré-leitura:** `target-architecture.md`, `risk-and-regression-matrix.md`.

## 1. Objetivo e não-objetivos

**Objetivo:** levar Organization ao modelo alvo:

- três agregados tipados, com Value Objects;
- repositórios sem autorização;
- política de acesso única em Application;
- contexto de persistência por requisição (S1);
- Composition Root;
- verificação automática de dependências.

Tudo isso **sem mudar nenhum comportamento observável**.

**Não-objetivos:**

- mudar o esquema (001/003 intactos);
- mudar rotas, JSON ou códigos de erro;
- remover a autenticação duplicada do adaptador (S3);
- compartilhar a conexão entre autenticação e operação (S2);
- migrar Records/Access para a nova política (Fase 5);
- adotar ORM (Fase 2).

## 2. Contratos observados que devem permanecer idênticos

Fonte: `Api.Organization.pas`, `Application.Organization.pas`,
`Infrastructure.Organization.pas`, `test-organization-api.py`.

| # | Comportamento |
|---|---|
| C-01 | Rotas `/v1/economic-groups`, `/v1/companies`, `/v1/establishments` e `/{id}`; métodos GET, POST (coleção) e PUT (item). Outros métodos: 405 com `Allow: GET, POST, PUT`. |
| C-02 | Ordem das verificações: segmento de ID vazio → 400 `invalid_path`; `Origin` → 403 `browser_integration_not_enabled`; `Host` → 400 `invalid_host`; **autenticação (401) antes** de paginação, corpo e If-Match. |
| C-03 | No serviço: autenticação → autorização (401/403, auditada) → normalização de ID (`invalid_id` 422) → validação → escrita. |
| C-04 | IDs aceitos em maiúsculas e com chaves (`TOrganizationEntity.NormalizeId`); GUID nulo rejeitado. |
| C-05 | Corpo: só `application/json` (senão 400 `json_required`); ≤ 16384 bytes (`invalid_body`); JSON objeto (`invalid_json`); campos permitidos por tipo e operação, sem repetição (`invalid_fields`); `name` string (`invalid_field`); `active` booleano no PUT (`invalid_active`); `cnpj` opcional/null só em filial; pai só no POST. |
| C-06 | Validação 422: `invalid_name` (trim, 1–160, sem controle), `invalid_cnpj_*` (formato, tamanho, caractere, DV, repetidos), `invalid_id`, `group_has_no_parent` (filtro), `invalid_filter`. |
| C-07 | Pai inexistente → 422 `invalid_parent` (FK). CNPJ duplicado, inclusive entre empresas e inativos → 409 `duplicate_record`. |
| C-08 | PUT: sem If-Match → 428 `if_match_required`; malformado → 400 `invalid_if_match`; obsoleto → 412 `version_conflict`; limite → 412 `version_limit`. O pai é imutável (campo não aceito no PUT). |
| C-09 | POST 201 com `Location` e `ETag: "<v>"`; GET/PUT 200 com `ETag`. JSON: `id`, `name`, `active`, `version`, `created_at`, `updated_at`, mais `economic_group_id` (empresa) ou `company_id` e `cnpj` (filial; `null` se vazio). |
| C-10 | Listagem: `data` + `meta{page,page_size,total}`; ordem por `id`; `q` por `instr` **sensível a maiúsculas**; `active=true/false`; filtro de pai (`economic_group_id`/`company_id`) normalizado; `page_size` 1–100; `q` ≤ 120; parâmetros inválidos 400 `invalid_page`/`invalid_page_size`/`invalid_active_filter`. Validação do filtro **depois** da autorização. |
| C-11 | Autorização: só vínculo de **instalação** com perfil ativo de instalação e permissão `groups|companies|establishments.read|write`, que tem escopo `installation`. Nome de perfil não concede poder; revogação vale na próxima requisição. |
| C-12 | Auditoria de sucesso: `action = '<groups|companies|establishments>.write.<create|update>'`; `company_id` = ID da empresa (empresa) ou do pai (filial); `establishment_id` = ID da filial; `resource_id` = ID. Auditoria de negação no formato `dafOrganization` (target-architecture § 5.5). |
| C-13 | Falha ao gravar a auditoria desfaz a alteração inteira (`test_audit_failure_rolls_back_entity`). |
| C-14 | Dado inválido já gravado no banco (por exemplo, nome com caractere de controle) faz a leitura falhar com 422, porque a reconstituição valida (`Restore`). |

## 3. Estado alvo

| Camada | Unit | Conteúdo |
|---|---|---|
| Domain | `RhemAliceFood.Domain.Shared` (nova) | `TEntityId`, `TAggregateVersion`, `EDomainError`/`EDomainValidation`/`EDomainConflict` |
| Domain | `RhemAliceFood.Domain.Organization` (existente) | `TCnpj` (+ igualdade), `TOrganizationName`, `TEconomicGroup`, `TCompany`, `TEstablishment`; `TOrganizationKind` permanece para roteamento |
| Domain | `RhemAliceFood.Domain.Identity.Authorization` (nova) | `TAccessTarget`, `TGrant`, `TTargetState`, `TAccessDecision` |
| Application | `RhemAliceFood.Application.Abstractions` (nova) | `TRequestContext`, `IAuditLog`, `IGrantReader`, `IAccessPolicy`, `TAccessPolicy`, `TOperationRunner`, exceções de aplicação |
| Application | `RhemAliceFood.Application.Organization` (existente) | `IEconomicGroupRepository`, `ICompanyRepository`, `IEstablishmentRepository`, `IOrganizationQueries`, `TOrganizationView` (DTO plano), `TOrganizationService` (mesmas operações públicas), `IOrganizationScope`, `IOrganizationServiceFactory` |
| Infrastructure | `RhemAliceFood.Infrastructure.Organization` (existente) | três repositórios + `TOrganizationQueries`; **sem** `LiveSession`/`Grant` |
| Infrastructure | `RhemAliceFood.Infrastructure.Persistence.Context` (nova) | `TPersistenceContext` |
| Infrastructure | `RhemAliceFood.Infrastructure.Persistence.Errors` (nova) | tradutor de `EFDDBEngineException` |
| Infrastructure | `RhemAliceFood.Infrastructure.Access.Grants` (nova) | `TSqliteGrantReader`, `TSqliteAuditLog` |
| API | `RhemAliceFood.Api.Organization` (existente) | igual, exceto: usa `IOrganizationScope` e o DTO plano |
| Bootstrap | `RhemAliceFood.Bootstrap.Configuration`, `RhemAliceFood.Bootstrap.CompositionRoot` (novas) | configuração única; `TOrganizationServiceFactory` movida para cá |

Agregados (advanced records, imutáveis por operação):

```pascal
TEconomicGroup = record
  class function New(const AName: string): TEconomicGroup; static;
  class function Restore(const AId, AName: string; const AActive: Boolean; const AVersion: Integer): TEconomicGroup; static;
  function Change(const AName: string; const AActive: Boolean; const AExpectedVersion: Integer): TEconomicGroup;
  property Id: TEntityId; Name: TOrganizationName; Active: Boolean; Version: TAggregateVersion;
end;
TCompany = record      // + EconomicGroupId: TEntityId (imutável)
TEstablishment = record // + CompanyId: TEntityId (imutável), Cnpj: TCnpj
```

Com os tipos separados, "CNPJ só em filial" e "grupo sem pai" passam a ser garantidos pelo
compilador. Os códigos `cnpj_belongs_to_establishment` e `group_has_no_parent`,
necessários onde a entrada ainda é genérica (filtro de listagem), continuam sendo
levantados pelo serviço.

## 4. Passos

Cada passo é uma fatia que compila e passa em **toda** a bateria do gate G (§ 5)
antes do seguinte. Commits só por pedido do responsável.

### P0 — Rede de segurança (sem mudar código de produção)

| Entrega | Arquivos |
|---|---|
| Diretório de saída configurável no build (`RHEMALICE_FOOD_BUILD_DIR`, padrão `build\delphi`), para testar com o app aberto (T-03) | `scripts/build-delphi.cmd`, `scripts/test-delphi.cmd` |
| Teste que congela o SHA-256 de 001–006 e `sample 001` (RT-30) | `tests/delphi/RhemAliceFood.Migrations.Tests.pas` (novo), `RhemAliceFood.Tests.dpr` |
| Verificador de dependências (RT-31), com a exceção temporária H-02 | `scripts/check-architecture.py` (novo), `scripts/test-delphi.cmd` |
| Testes de caracterização C-01…C-14 que ainda não existem (RT-10…RT-16) | `scripts/test-organization-api.py` |
| Linha de base de carga/concorrência (ADR-0013 § 7), só medição (RT-40…RT-44) | `scripts/test-load-api.py` (novo) |

Gate extra: os testes novos passam **contra o código atual**. Teste que falha
aqui descobriu um comportamento que não estava documentado. Esse comportamento é
registrado e o teste é corrigido, e não o código.

### P1 — Domain.Shared e Value Objects de Organization

- Criar `Domain.Shared` (`TEntityId`, `TAggregateVersion`, exceções base).
- Re-parentar `EOrganizationValidation`/`EOrganizationConflict`.
- Criar `TOrganizationName`; adicionar igualdade a `TCnpj`.
- `TOrganizationEntity` passa a usar esses VOs internamente; a API pública não muda.
- Testes unitários novos (RT-01…RT-03). Os 17 testes de `Organization.Tests` continuam inalterados.
- Arquivos: `domain/RhemAliceFood.Domain.Shared.pas` (novo),
  `domain/RhemAliceFood.Domain.Organization.pas`, `RhemAliceFood.Server.dpr` e `.dproj`,
  `RhemAliceFood.AdminTool.dpr`, `tests/delphi/RhemAliceFood.Tests.dpr`,
  `tests/delphi/RhemAliceFood.DomainShared.Tests.pas` (novo).
- **DA-4:** remover `RhemAliceFood.Domain.pas`/`Domain.Tests.pas` (código morto, D-05).
  O `TCompany` dele colide em nome com o novo agregado `TCompany` se as duas units
  forem usadas juntas. Remover só com confirmação; se não houver, o agregado se chamará
  `TCompanyAggregate`.

### P2 — Três agregados

- Criar `TEconomicGroup`, `TCompany`, `TEstablishment`.
- Portar os testes de domínio de `Organization.Tests` para os novos tipos, mantendo
  nomes e asserções. O teste `CnpjBelongsOnlyToEstablishment` passa a verificar a regra
  no ponto de entrada genérico, porque ela agora é garantida pelo tipo. A substituição
  fica documentada no próprio teste.
- `TOrganizationEntity` ainda existe; serviço e repositório ainda o usam.
- Arquivos: `Domain.Organization.pas`, `Organization.Tests.pas`.

### P3 — Política de acesso única (sem ainda trocar o uso)

- Criar `Domain.Identity.Authorization` (`TAccessDecision`, regra pura do
  target-architecture § 5.2/5.3), `Application.Abstractions` (`IGrantReader`,
  `IAuditLog`, `IAccessPolicy`, `TAccessPolicy` com formatos `dafOrganization`/`dafScoped`,
  `TOperationRunner`) e `Infrastructure.Access.Grants` (`TSqliteGrantReader`, `TSqliteAuditLog`).
- O relógio vem do `IClock` injetado.
- Testes: tabela de decisão pura (RT-20); **teste diferencial** contra
  `TScopedAuthorizer` e contra o predicado de Organization (RT-21); formatos de
  auditoria de negação (RT-22).
- Nenhum serviço usa a política ainda.

### P4 — Repositórios e serviço de Organization

- `IEconomicGroupRepository`, `ICompanyRepository`, `IEstablishmentRepository`
  (`Find`/`Add`/`Update`) e `IOrganizationQueries` (`Find`, `List` → `TOrganizationView`).
  O mapeamento de leitura reconstitui pelos VOs, preservando C-14.
- `TOrganizationService` mantém as mesmas assinaturas públicas (`Read`, `List`,
  `CreateRow`, `UpdateRow` por `TOrganizationKind`) e passa a usar `TAccessPolicy`
  (alvo `Installation`, formato `dafOrganization`), os repositórios, `IAuditLog`
  (ações de C-12) e `TOperationRunner`.
- `IOrganizationRepository.Authorize`, `LiveSession`, `Grant` e `TOrganizationAccess`
  são removidos; também a criação interna de `TIdentityRepository` e `TSystemClock`.
- `TOrganizationEntity` é removido. O adaptador passa a usar o DTO plano.
- **DA-3 (gate):** remover os predicados de sessão/concessão embutidos em cada
  `SELECT/INSERT/UPDATE`. Argumento de equivalência: a autorização roda na mesma
  transação `BEGIN IMMEDIATE`; nenhum outro escritor pode alterar `sessions`,
  `role_bindings` ou `role_permissions` entre a autorização e as instruções, então os
  predicados são sempre verdadeiros quando executados. Organization não tem escopo de
  tenant (é recurso de instalação), portanto nenhum filtro de tenant é removido.
  A defesa no banco (FK, `CHECK`, índice único de CNPJ, `WHERE version`) permanece.
  Requer RT-12 (revogação imediata) e RT-23 (escrita após revogação na mesma corrida)
  verdes, e confirmação do responsável.
- Testes: serviço com repositórios em memória e política falsa (RT-24…RT-27);
  todos os de API.

### P5 — Contexto de persistência (S1) e Composition Root

- `TPersistenceContext` substitui o `TSqliteUnitOfWork` criado pela factory de
  Organization. A topologia é a mesma: o `TSecurityService` usado pelo serviço
  mantém seu próprio contexto.
- `Bootstrap.Configuration` (leitura única) e `Bootstrap.CompositionRoot`.
  `TOrganizationServiceFactory` sai de `Infrastructure.Organization` e vai para o Bootstrap,
  retornando `IOrganizationScope`, que é dono de contextos, repositórios e serviço
  (destrutor em ordem explícita, ADR-0012 § 4).
- `TOrganizationService` deixa de liberar `TSecurityService`.
- `RhemAliceFood.Server.dpr` compõe pelo root. As outras três factories são criadas
  pelo root e permanecem em suas units.
- `TApiServer`/adaptador de Organization: troca de `CreateOrganizationService` por
  `CreateScope` (`try … finally Scope := nil`).
- Arquivos: novos `Bootstrap.*`, `Infrastructure.Persistence.Context`;
  `Infrastructure.Organization.pas`, `Application.Organization.pas`,
  `Api.Organization.pas`, `ApiServer.pas` (construtor), `Server.dpr/.dproj`,
  `build-delphi.cmd` (`-U` se necessário).
- Testes: RT-28 (escopo libera tudo; nenhuma conexão sobrevive);
  carga/concorrência S1 comparada com P0 (RT-40…RT-44).

### P6 — Encerramento do piloto

- Tradutor único de erros FireDAC usado por Organization (`invalid_parent`,
  `duplicate_record`).
- Executar `check-architecture.py`, mantendo a exceção H-02 se o mapa de exceções
  ainda não tiver saído do `ApiServer`. Mover o mapa para `Api.ExceptionHandling` é
  opcional no piloto.
- Atualizar `database-model.md` (sem mudança de esquema; só referência aos tipos),
  `architecture.md` (camada Bootstrap) e `progress.md`.

## 5. Gate G (cada passo)

1. `scripts\test-delphi.cmd` (com o diretório de saída isolado de P0): Server,
   AdminTool, Tests e Desktop.TestRunner compilam com **0 avisos**; DUnitX 100%.
2. Python: `test-contracts`, `test-security-api`, `test-organization-api`,
   `test-catalog-api`, `test-sample-data` 100%.
3. `scripts/check-architecture.py` sem violações novas.
4. Nenhum arquivo de `docs/openapi.json` alterado (o contrato não muda).
5. Em P0, P5 e P6: carga/concorrência sem 5xx novos, sem sessões revogadas
   indevidamente e com latência p95 dentro da faixa medida em P0.

Rollback: cada passo é independente e revertível pelo controle de versão. Nenhum
passo altera esquema ou dados, então não há migração reversa.

## 6. Critérios de aceitação do piloto (Fase 4)

- Domínio de Organization e `Domain.Identity.Authorization` testados sem banco.
- `TOrganizationService` depende só de abstrações e é testado com repositórios em memória.
- Nenhum SQL de autorização em `Infrastructure.Organization`.
- C-01…C-14 verificados por testes automatizados.
- Equivalência da política comprovada pela matriz diferencial (RT-21).
- Esquema, checksums e dados de demonstração intactos (RT-30, `test-sample-data`).
- Compila no Delphi 13 instalado (Win32), sem avisos.

## 7. Estimativa de impacto

| Passo | Units novas | Units alteradas | Risco |
|---|---|---|---|
| P0 | 1 Delphi + 2 scripts | 3 scripts/testes | baixo |
| P1 | 1 | 2 + projetos | baixo |
| P2 | — | 2 | baixo |
| P3 | 3 | projetos | médio (equivalência de autorização) |
| P4 | — | 4 | **alto** (caminho de autorização das rotas de instalação) |
| P5 | 3 | 5 + projetos | médio (posse e ciclo de vida) |
| P6 | 1 | docs | baixo |
