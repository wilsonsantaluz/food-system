# Matriz de riscos e testes de regressão (Fases 3–5)

- **Data:** 2026-11-29
- **Escala:** Probabilidade (P) e Impacto (I) em Baixa/Média/Alta.
- Testes "RT-xx" são novos (a criar); "E-xx" são existentes e devem continuar verdes.
- Todo teste usa banco em `%TEMP%` (ou diretório temporário Python) e porta livre.
  Nenhum teste toca `%LOCALAPPDATA%\RhemAliceFood` nem os dados de demonstração.

## 1. Riscos

| ID | Risco | P | I | Mitigação | Detecção |
|---|---|---|---|---|---|
| R-01 | A nova política concede ou nega diferente do SQL atual (vínculo de instalação sem checar alvo ativo, `branch_read`, perfil inativo) | M | **A** | formalização em target-architecture § 5.2; teste diferencial antes de qualquer troca | RT-20, RT-21, E-13, E-14, E-22 |
| R-02 | Auditoria de negação muda de formato (ação, `actor_id`, `resource_id`) | M | M | formatos `dafOrganization`/`dafScoped` reproduzidos; DA-2 só com aprovação | RT-22, E-15, E-23 |
| R-03 | Remover predicados de autorização embutidos (DA-3) abre janela entre autorização e escrita | B | **A** | autorização e escrita na mesma transação `IMMEDIATE`; gate com confirmação | RT-12, RT-23 |
| R-04 | Precedência de erros muda (401 × 400, 403 × 422) ao reorganizar adaptador/serviço | M | M | caracterização de C-02/C-03 antes de mexer | RT-10, RT-11 |
| R-05 | Códigos de erro "uniformizados" sem querer (`json_required` 400 × 415; `invalid_field` × `invalid_field:<campo>`) | M | M | tabela de mapeamento em target-architecture § 3.2; testes por módulo | RT-13, E-08, E-20 |
| R-06 | Commit em negação passa a gravar escrita de negócio parcial | B | **A** | `TOperationRunner` autoriza antes de operar; invariante testada | RT-25 |
| R-07 | Ciclo de vida: conexão liberada antes de repositório, vazamento de conexão, `Free` em objeto contado por interface | M | M | ordem explícita no destrutor do escopo (ADR-0012 § 4) | RT-28, RT-44 |
| R-08 | Alteração acidental de migração publicada (constantes compartilhadas) | B | **A** | checksums congelados; migrações novas com SQL literal | RT-30 |
| R-09 | Mudança de esquema quebra `AdminTool sample` | M | M | política aditiva (target-architecture § 6.3) | E-30 |
| R-10 | Dependência proibida entra no domínio | M | M | verificador automático no `test-delphi.cmd` | RT-31 |
| R-11 | Regressão de capacidade ao introduzir escopo/contexto | B | M | linha de base P0 e comparação em P5 | RT-40…RT-44 |
| R-12 | Sessões válidas revogadas sob concorrência (regressão conhecida da Etapa 3) | B | **A** | política de sessão inalterada (D4); teste de rajada | RT-42, E-24 |
| R-13 | `TEntityId` unifica semânticas de ID e muda URLs aceitas (chaves/maiúsculas) | M | M | `Parse` (Organization) e `TryParseCanonical` (Records) separados | RT-01, RT-14 |
| R-14 | Reconstituição sem validação passa a devolver dado corrompido em vez de 422 | B | B | mapeador de leitura usa os VOs | RT-16 |
| R-15 | Build falha por executável em uso (app do usuário aberto) | **A** | B | diretório de saída configurável | execução de P0 |
| R-16 | Colisão de nome `TCompany` (unit `RhemAliceFood.Domain` morta × novo agregado) | M | B | DA-4 (remover código morto) ou nome alternativo | compilação |
| R-17 | Ganho de complexidade sem benefício (padrões por formalidade) | M | M | units só com consumidor real; sem container; sem command bus | revisão de cada fatia |
| R-18 | Migração de Catalog (Fase 5) altera busca, ordenação, filtros ou códigos do motor | M | **A** | caracterização do motor antes de cada recurso migrado; um escritor por tabela (ADR-0011) | E-20…E-28 + caracterização por recurso |

## 2. Testes existentes que protegem os riscos (devem permanecer verdes)

| ID | Teste | Cobre |
|---|---|---|
| E-01 | `Organization.Tests` — 17 testes (CNPJ, hierarquia, nomes, IDs, versão, FK, migração repetida, escrita obsoleta, rollback, CNPJ único) | domínio e persistência de Organization |
| E-02 | `Persistence.Tests` — 11 | migrações, transação, rollback |
| E-03 | `Identity.Tests` — 13 | bootstrap, login, sessão, auditoria de bootstrap |
| E-04 | `Crypto.Tests` — 7 | Argon2id, tokens |
| E-05 | `Resources.Tests` — 13 | validador declarativo, imagens |
| E-06 | `Domain.Tests` — 3 | código morto (removido só com DA-4) |
| E-07 | Desktop TestRunner — 38 | cliente VCL, tema, sessão |
| E-08 | `test-organization-api.py::test_hierarchy_and_normalized_optional_cnpj` | C-05, C-06, C-09 |
| E-09 | `::test_version_preconditions_and_immutable_parent` | C-08 |
| E-10 | `::test_pagination_parent_filter_and_literal_query` | C-10 |
| E-11 | `::test_duplicate_document_across_company_and_inactive` | C-07 |
| E-12 | `::test_invalid_parent_and_invalid_document_are_not_persisted` | C-07 |
| E-13 | `::test_role_name_and_company_binding_do_not_grant_installation_access` | C-11, R-01 |
| E-14 | `::test_permission_revocation_is_immediate_and_name_is_not_power` | C-11, R-01, R-03 |
| E-15 | `::test_audit_failure_rolls_back_entity` | C-13 |
| E-20 | `test-catalog-api.py` — 12 (RBAC, isolamento, IDs adulterados, preços, mesas, imagens, concorrência) | motor declarativo e `TScopedAuthorizer` |
| E-22 | `test-catalog-api.py:139` (negações `authorization.%`) | R-01, R-02 |
| E-23 | `test-organization-api.py:125` (negação com `actor_id`) | R-02 |
| E-24 | `test-security-api.py` — 8 (login, limite, origem, bootstrap/recuperação, corrida de bootstrap) | ADR-0006 |
| E-30 | `test-sample-data.py` — 1 | dados de demonstração |
| E-31 | `test-contracts.py` — 6 | OpenAPI |

## 3. Testes novos

### Domínio (DUnitX, sem banco)

| ID | Teste | Passo |
|---|---|---|
| RT-01 | `TEntityId`: `Parse` aceita maiúsculas e chaves e rejeita nulo/inválido com `invalid_id`; `TryParseCanonical` aceita só minúsculo de 36 posições; `New` gera o formato canônico; igualdade | P1 |
| RT-02 | `TAggregateVersion`: `Initial`; `Restore(<1)` → `invalid_version`; `Advance` com versão errada → `version_conflict`; em `High(Integer)` → `version_limit` | P1 |
| RT-03 | `TOrganizationName`: trim, 1–160, caracteres de controle → `invalid_name` | P1 |
| RT-04 | Agregados: `New`/`Restore`/`Change` dos três tipos; pai e CNPJ preservados; CNPJ só em `TEstablishment` | P2 |

### API (Python, caracterização em `test-organization-api.py`)

| ID | Teste | Contrato |
|---|---|---|
| RT-10 | token inválido + corpo inválido → 401 (não 400); token inválido + `page=x` → 401 | C-02 |
| RT-11 | usuário sem permissão + ID inválido → 403 (não 422); sem permissão + filtro inválido → 403 | C-03, C-10 |
| RT-12 | permissão revogada entre duas requisições → segunda negada e auditada | C-11 |
| RT-13 | `Content-Type: text/plain` → 400 `json_required`; corpo de 16 KiB + 1 → 400 `invalid_body`; campo repetido → 400 `invalid_fields`; `active` não booleano → 400 `invalid_active` | C-05 |
| RT-14 | GET com ID entre chaves e em maiúsculas → 200 com o mesmo `id` canônico | C-04 |
| RT-15 | método `DELETE` → 405, `Allow: GET, POST, PUT`, corpo `method_not_allowed` com `request_id`; segmento vazio → 400 `invalid_path` | C-01, C-02 |
| RT-16 | nome com caractere de controle inserido direto no banco do teste → GET 422 `invalid_name` | C-14 |
| RT-17 | auditoria de sucesso: ações `groups.write.create`, `companies.write.update`, `establishments.write.create` com `company_id`/`establishment_id` esperados | C-12 |

### Aplicação e infraestrutura (DUnitX)

| ID | Teste | Passo |
|---|---|---|
| RT-20 | `TAccessDecision`: tabela completa (vínculo × alvo × estados × `branch_read` × escopo da permissão), sem banco | P3 |
| RT-21 | **Diferencial:** para cada combinação, `TScopedAuthorizer.Demand` e o predicado de Organization (SQL atual) = `TAccessPolicy` (SQLite em `%TEMP%`) | P3 |
| RT-22 | Auditoria de negação nos formatos `dafOrganization` e `dafScoped`, comparada linha a linha com a gerada pelo código atual | P3 |
| RT-23 | Revogação de vínculo concorrente com escrita: a escrita ocorre inteira antes ou é negada inteira; nunca parcial | P4 |
| RT-24 | `TOrganizationService` com repositórios em memória: criar, alterar, conflito de versão, `invalid_parent` | P4 |
| RT-25 | Invariante: negação após autorização nunca persiste escrita de negócio; a auditoria de negação é persistida | P4 |
| RT-26 | Falha do `IAuditLog` desfaz a operação inteira | P4 |
| RT-27 | Ordem de validação do serviço: autorização → ID → validação → escrita | P4 |
| RT-28 | Escopo de requisição: após `Scope := nil`, nenhuma conexão aberta; exceção no meio libera tudo e desfaz a transação | P5 |
| RT-30 | Checksums congelados: `TProductionMigrations.All[i].Checksum` e `TSampleMigrations.All[i].Checksum` iguais aos SHA-256 gravados no teste | P0 |

### Arquitetura

| ID | Teste | Passo |
|---|---|---|
| RT-31 | `scripts/check-architecture.py`: zero violações além da exceção H-02 registrada | P0 |

### Carga e concorrência (`scripts/test-load-api.py`, ADR-0013 § 7)

| ID | Teste | Critério |
|---|---|---|
| RT-40 | Vazão e latência p50/p95/máx com 1, 4, 8 e 16 clientes (GET de listagem de Organization e de catálogo) | registro em P0; em P5, p95 dentro da faixa de variação medida em P0 |
| RT-41 | Dois PUT simultâneos com a mesma versão | exatamente um 200 e um 412 |
| RT-42 | Rajada de N requisições paralelas com a mesma sessão | nenhuma revogação; nenhum 401 |
| RT-43 | Logins concorrentes com leituras | nenhum 5xx; logins podem receber 503 `security_busy` (limite de 2 Argon2, ADR-0006) |
| RT-44 | 500 requisições sequenciais | contagem de conexões/handles do processo estável (sem vazamento) |

## 4. Gate por fase

| Fase | Obrigatórios |
|---|---|
| 3 (piloto) — cada passo | E-01…E-07, E-08…E-15, E-20, E-24, E-30, E-31 + RT do passo + RT-30 + RT-31 |
| 3 — P0, P5, P6 | + RT-40…RT-44 |
| 4 (validação) | todos os anteriores + comparação documentada P0 × P6 em `progress.md` |
| 5 (cada recurso migrado do motor) | E-20, E-22, E-30 + caracterização do recurso (rotas, busca, ordenação, filtros, códigos) antes da migração |
