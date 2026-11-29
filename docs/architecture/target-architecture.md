# Arquitetura alvo — contratos e serviços compartilhados (Fase 1)

- **Data:** 2026-11-29
- **Decisões aplicadas:** D1–D11 (aprovadas pelo responsável); ADR-0011, ADR-0012, ADR-0013.
- **Natureza:** desenho. Nenhum destes tipos existe ainda. Eles serão criados
  **quando o primeiro consumidor precisar** (piloto Organization ou Fase 5), nunca
  como estrutura vazia. As assinaturas Pascal são indicativas e podem mudar na
  implementação, desde que as regras se mantenham.

## 1. Camadas e módulos

```
Desktop/Web ──HTTP──▶ API ──▶ Application ──▶ Domain
                       │           ▲              ▲
                       │      Infrastructure ─────┘
                       └────▶ Bootstrap (compõe tudo; único que conhece todas as camadas)
```

Matriz de dependências: ADR-0012 § 2. Módulos existentes: Shared, Identity (sessões,
usuários, perfis, vínculos), Organization, Catalog, Menus/Prices, Floor. Não serão
criados Orders, Payments, Inventory nem Fiscal (D9/D10).

### Convenção de nomes (somente para units novas — D7)

`RhemAliceFood.<Camada>.<Módulo>[.<Conceito>]`, identificadores em inglês (D11),
comentários e mensagens ao usuário em português. Units existentes mantêm o nome até
serem refatoradas. Uma unit é dividida quando passa a ter mais de uma
responsabilidade, e não para reproduzir uma árvore de pastas.

| Unit nova | Conteúdo | Primeiro consumidor |
|---|---|---|
| `RhemAliceFood.Domain.Shared` | `TEntityId`, `TAggregateVersion`, `EDomainError` e derivadas, utilitário de texto limpo | piloto Organization |
| `RhemAliceFood.Domain.Shared.Money` | `TMoney` | Fase 5 (Price) |
| `RhemAliceFood.Domain.Shared.Time` | `TInstant`, `TValidityPeriod` | Fase 5 (Price) |
| `RhemAliceFood.Domain.Identity.Authorization` | regra pura de concessão (§ 5) | piloto Organization |
| `RhemAliceFood.Application.Abstractions` | `TRequestContext`, `IAuditLog`, `IGrantReader`, `IAccessPolicy`, `TAccessContext`, exceções de aplicação, `TPageRequest`/`TPage<T>`, executor de operação | piloto Organization |
| `RhemAliceFood.Infrastructure.Persistence.Context` | `TPersistenceContext` (ADR-0013) | piloto Organization (estágio S1) |
| `RhemAliceFood.Infrastructure.Persistence.Errors` | tradutor único de `EFDDBEngineException` | piloto Organization |
| `RhemAliceFood.Infrastructure.Access.Grants` | `TSqliteGrantReader`, `TSqliteAuditLog` | piloto Organization |
| `RhemAliceFood.Bootstrap.Configuration`, `.CompositionRoot` | ADR-0012 | piloto Organization |

`Application.Persistence` (`IUnitOfWork`) e `Application.Security` (`IClock`,
`IPasswordHasher`) permanecem onde estão. Se `IClock` passar para Abstractions, o
nome antigo continua como alias de tipo (`IClock = RhemAliceFood.Application.Abstractions.IClock`).

## 2. Domain.Shared

### 2.1 `TEntityId`

```pascal
TEntityId = record
private
  FValue: string; // UUID canônico: 36 caracteres, minúsculo, sem chaves
public
  class function New: TEntityId; static;
  // Semântica de TOrganizationEntity.NormalizeId: aceita maiúsculas e chaves; rejeita GUID nulo.
  class function Parse(const AText: string): TEntityId; static;          // raise EDomainValidation('invalid_id')
  // Semântica de IsCanonicalId: somente a forma canônica minúscula.
  class function TryParseCanonical(const AText: string; out AId: TEntityId): Boolean; static;
  function IsEmpty: Boolean;
  function ToString: string;
  class operator Equal(const A, B: TEntityId): Boolean;
  class operator NotEqual(const A, B: TEntityId): Boolean;
end;
```

Hoje há duas validações de ID com semânticas diferentes: Organization aceita
`{...}` e maiúsculas; Records só aceita a forma canônica depois de `LowerCase`.
**Ambas são preservadas**, cada uma no módulo que já a usa. Unificá-las mudaria o
contrato de URLs e exige decisão própria. Os 5 geradores
`LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36))` passam a usar `TEntityId.New`,
que produz o mesmo formato. Um record não impede `Default(TEntityId)`; `IsEmpty`
deve ser verificado onde um ID é obrigatório.

### 2.2 `TAggregateVersion`

```pascal
TAggregateVersion = record
  class function Initial: TAggregateVersion; static;                    // 1
  class function Restore(const AValue: Integer): TAggregateVersion; static; // < 1 → EDomainValidation('invalid_version')
  function Advance(const AExpected: Integer): TAggregateVersion;        // ≠ atual → EDomainConflict('version_conflict');
                                                                         // = High(Integer) → EDomainConflict('version_limit')
  property Value: Integer;
end;
```

Reproduz `TOrganizationEntity.Change`. O controle otimista continua **no SQL**
(`WHERE version = :expected`); a verificação no domínio é antecipada, não substituta.

### 2.3 `TMoney` (Fase 5)

```pascal
TMoney = record
private
  FCents: Int64;     // representação persistida inalterada: amount_cents INTEGER
  FCurrency: string; // somente 'BRL' enquanto o CHECK do banco exigir
public
  class function FromCents(const ACents: Int64; const ACurrency: string = 'BRL'): TMoney; static;
  function Add(const AOther: TMoney): TMoney; // mesma moeda; overflow → EDomainValidation
  class operator Equal(...); class operator LessThan(...); // comparações
  property Cents: Int64;
  property Currency: string;
end;
```

Limites de valor (0..99.999.999.999 para preço) pertencem ao agregado `Price`, não a
`TMoney`. Não haverá multiplicação, percentual nem arredondamento antes de regras
aprovadas (D9). JSON continua `amount_cents` inteiro.

### 2.4 `TInstant` e `TValidityPeriod` (Fase 5)

- `TInstant`: segundos Unix UTC em `Int64`. `FromIso8601`/`ToIso8601` reproduzem
  `TResourceValidator.NormalizeInstant`: anos 2000–2999, precisão de segundos,
  sufixo `Z`.
- As duas representações persistidas atuais são preservadas: texto ISO nas tabelas
  de catálogo e `Int64` nas de identidade. `created_at`/`updated_at` (texto com
  milissegundos gerado por `strftime`) continuam `string` nos DTOs de leitura,
  para não alterar a saída JSON.
- `TValidityPeriod`: `[início, fim)`, com fim opcional; `Overlaps` e `Contains`,
  com a mesma regra do gatilho `prices_no_overlap_*`.

### 2.5 Exceções de domínio

```pascal
EDomainError = class(Exception);          // Message = código estável exposto pela API
EDomainValidation = class(EDomainError);  // 422
EDomainConflict = class(EDomainError);    // 412 (versão)
```

As classes existentes são **re-parentadas**, sem renomeação, para preservar os
`on E:` atuais: `EOrganizationValidation = class(EDomainValidation)`,
`EOrganizationConflict = class(EDomainConflict)`,
`EResourceValidation = class(EDomainValidation)`.

## 3. Application.Abstractions

### 3.1 Contexto de requisição

```pascal
TRequestContext = record
  RequestId: string; // X-Request-ID gerado pelo servidor
  Origin: string;    // IP do socket (nunca X-Forwarded-For — ADR-0006)
end;
```

O token Bearer não faz parte do contexto: é credencial e vai só para a autenticação.

### 3.2 Exceções de aplicação e mapeamento HTTP

```pascal
EApplicationError = class(Exception);
ENotFound = class(EApplicationError);   // 404
EForbidden = class(EApplicationError);  // 403
EDuplicate = class(EApplicationError);  // 409
EUnauthenticated = class(EApplicationError); // 401
EPersistenceFailure = class(Exception); // 500 internal_error, registrado só com classe e código do driver
```

Re-parentar `EOrganizationNotFound`/`ERecordNotFound` (`ENotFound`),
`EOrganizationForbidden`/`EAccessForbidden` (`EForbidden`),
`EOrganizationDuplicate`/`ERecordDuplicate` (`EDuplicate`) e `ESessionDenied`
(`EUnauthenticated`).

O mapa HTTP sai de `TRhemAliceFoodApiServer.HandleGet` para uma unit
`RhemAliceFood.Api.ExceptionHandling`. Ele **mantém exatamente** os status e códigos atuais:

| Exceção atual | Status | Corpo `error` | Cabeçalho |
|---|---|---|---|
| `ESignInDenied` | 401 | `invalid_credentials` | `WWW-Authenticate: Bearer` |
| `ESessionDenied` | 401 | `invalid_session` | `WWW-Authenticate: Bearer` |
| `ESignInThrottled` | 429 | `login_temporarily_limited` | `Retry-After: <s>` |
| `ESecurityBusy` | 503 | `security_busy` | `Retry-After: 1` |
| `ESecurityValidation`, `EOrganizationValidation`, `EResourceValidation` | 422 | mensagem | — |
| `EOrganizationForbidden`, `EApiForbidden` | 403 | mensagem | — |
| `EAccessForbidden` | 403 | `permission_denied` | — |
| `EOrganizationNotFound`, `ERecordNotFound` | 404 | `not_found` | — |
| `EOrganizationDuplicate`, `ERecordDuplicate` | 409 | mensagem | — |
| `EOrganizationConflict` | 412 | mensagem (`version_conflict`/`version_limit`) | — |
| `ERecordConflict` | 412 | `version_conflict` | — |
| `EOrganizationBadRequest`, `EApiBadRequest` | 400 | mensagem | — |
| `EOrganizationPreconditionRequired`, `EApiPreconditionRequired` | 428 | mensagem | — |
| `EApiUnsupportedMedia` | 415 | mensagem | — |
| `EApiMethodNotAllowed` | 405 | `method_not_allowed` | `Allow` definido antes |
| `EFDDBEngineException` → `EPersistenceFailure` | 500 | `internal_error` | log: request ID, classe, kind, código |
| demais | 500 | `internal_error` | log: request ID, classe |

Os *handlers* específicos vêm antes dos genéricos. Os códigos por módulo continuam
diferentes onde já são: Organization responde `json_required` com **400**, Records
com **415**; Organization responde `invalid_field` (400) e Records
`invalid_field:<campo>` (422). Unificar esses códigos é mudança de contrato e
depende de decisão explícita.

### 3.3 Paginação

```pascal
TPageRequest = record
  Page, PageSize: Integer; // 1.., 1..100, padrão 25 — ADR-0004
end;
TPage<T> = record
  Items: TArray<T>;
  Page, PageSize: Integer;
  Total: Int64;
end;
```

Os limites atuais por módulo são preservados. Por exemplo, Records também limita
`page ≤ 100000` e `q ≤ 120` caracteres, e Organization limita `q ≤ 120`.

### 3.4 Auditoria

```pascal
TAuditEvent = record
  ActorId, CompanyId, EstablishmentId: string; // '' = NULL
  Action, Outcome, ResourceId: string;         // Outcome: success | denied | limited
  RequestId, Origin: string;
  At: Int64;
end;
IAuditLog = interface
  procedure Append(const AEvent: TAuditEvent); // exige transação ativa; mesma transação da mudança
end;
```

Implementação única (`TSqliteAuditLog`) em substituição às cinco instruções SQL atuais, com
`NULLIF` para todos os campos opcionais. Hoje `TRecordRepository.Audit` grava
`company_id` sem `NULLIF`, mas sempre com escopo resolvido, nunca vazio: o resultado é
o mesmo. Auditoria nunca contém corpo, senha, token ou hash (ADR-0006).

### 3.5 Executor de operação

```pascal
TOperationRunner = record
  // BeginTransaction → AAuthorize → AWork → Commit.
  // EForbidden/EUnauthenticated: Commit (persiste a auditoria de negação); demais: Rollback.
  class function Run<T>(const AWork: IUnitOfWork; const AAuthorize: TFunc<TAccessContext>;
    const AOperation: TFunc<TAccessContext, T>): T; static;
end;
```

Substitui os quatro `Fail` duplicados e impõe por construção a invariante do
ADR-0013 § 3: autorização antes de qualquer escrita. Métodos anônimos em Delphi
capturam variáveis por referência. Os parâmetros capturados são records e
interfaces do escopo da requisição, sem dono adicional.

## 4. Autenticação, autorização e persistência

| Responsabilidade | Onde | Transação |
|---|---|---|
| **Autenticação**: token → sessão viva → identidade; *touch* de `last_used_at` | `TSecurityService.Authenticate` (inalterado — D4) | própria (T-auth) |
| **Autorização**: identidade + permissão + alvo → contexto de acesso ou negação auditada | `IAccessPolicy` (Application) + regra pura (Domain.Identity.Authorization) + `IGrantReader` (Infrastructure, só leitura) | primeira etapa da transação de operação (T-op) |
| **Persistência**: agregados por ID, sempre filtrados pelo escopo do tenant | repositórios de agregado | T-op |
| **Defesa em profundidade** | banco: FKs compostas, `CHECK`, índices únicos, gatilhos, `WHERE version`; repositórios: filtro `company_id`/`establishment_id` | — |

Os repositórios de agregado **não** recebem identidade nem permissão.

## 5. Política única de autorização

### 5.1 Modelo

```pascal
TAccessScopeKind = (askInstallation, askCompany, askEstablishment);

TAccessTarget = record
  Kind: TAccessScopeKind;
  CompanyId, EstablishmentId: string;
  class function Installation: TAccessTarget; static;
  class function Company(const ACompanyId: string): TAccessTarget; static;
  class function Establishment(const ACompanyId, AEstablishmentId: string): TAccessTarget; static;
end;

TGrant = record                       // um vínculo ativo cujo perfil ativo contém a permissão
  BindingKind: TAccessScopeKind;
  CompanyId, EstablishmentId: string;
  BindingEstablishmentActive: Boolean;
  PermissionScope: TAccessScopeKind;  // permissions.scope_kind
end;

TTargetState = record
  CompanyActive, EstablishmentActive: Boolean; // EstablishmentActive exige pertencer à empresa
end;

TAccessDecision = record              // Domain.Identity.Authorization — sem banco
  class function IsGranted(const AGrants: TArray<TGrant>; const ATarget: TAccessTarget;
    const AState: TTargetState; const ABranchRead: Boolean): Boolean; static;
end;
```

O `IGrantReader` lê, na transação de operação, três coisas:

- se a sessão está viva, com o mesmo predicado de hoje (usuário ativo, token não
  revogado, `expires_at > now`, `last_used_at ≤ now`, ociosidade `< idle`, com `now`
  vindo do `IClock` injetado);
- os vínculos de perfil ativo que contêm a permissão;
- o estado ativo do alvo.

Isso substitui as subconsultas `LiveSessionSql`/`GrantSql`
(`Infrastructure.Records.pas:80-97`) e `LiveSession`/`Grant`
(`Infrastructure.Organization.pas:50-56`).

### 5.2 Regra de concessão (formalização das duas implementações atuais)

Há concessão se existir um `TGrant` que satisfaça uma das linhas abaixo **e** a
compatibilidade da § 5.3:

| Vínculo | Alvo instalação | Alvo empresa *C* | Alvo filial *E* de *C* |
|---|---|---|---|
| instalação | sim | sim, **sem** exigir *C* ativa | sim, **sem** exigir *C*/*E* ativas |
| empresa *C* | não | sim, se *C* ativa | sim, se *C* e *E* ativas |
| filial *E′* de *C* | não | só se `ABranchRead` e *C* ativa e *E′* ativa | só se *E′* = *E*, *C* e *E* ativas e *E′* ativa |

O vínculo de instalação não verifica o estado do alvo. Isso é o comportamento atual
de `GrantSql` (`b.scope_kind='installation' OR (...)`) e é preservado.

### 5.3 Compatibilidade permissão × vínculo

Uma permissão de escopo `installation` só é concedida por vínculo de instalação. Uma
de escopo `company`, por vínculo de instalação ou de empresa. Uma de escopo
`establishment`, por qualquer vínculo.

- O `Grant` de Organization já exige isso (`p.scope_kind='installation'`).
- O `GrantSql` de Records não verifica a compatibilidade, mas `TAccessService.ValidateRole`
  impede que um perfil a viole, e essa é a única forma de gravar `role_permissions`
  pela API.
- Resultado: o comportamento é **idêntico** para todo dado gravado pela aplicação. Só
  difere para dados inseridos diretamente no banco, fora do limite de confiança do
  ADR-0006.
- **Decisão DA-1** (confirmar ao aplicar a política a Records/Access na Fase 5):
  manter a verificação também para Records, como defesa adicional. No piloto ela já é
  a regra vigente de Organization.

### 5.4 Uso por módulo

| Módulo | Alvo | `ABranchRead` |
|---|---|---|
| Organization (`groups.*`, `companies.*`, `establishments.*`) | `Installation` | não |
| Users/Roles (`users.*`, `roles.*`) | `Installation` (hoje `Default(TRecordScope)`) | não |
| Catálogo de empresa (`catalog.*`) | `Company(C)` | só leitura |
| Filial (`availability.*`, `menus.*`, `prices.*`, `floor.*`) | `Establishment(C, E)` | não |

### 5.5 Auditoria de negação — formatos preservados

Os testes de API verificam a auditoria (`test-catalog-api.py:139`,
`test-organization-api.py:125`) e os dois formatos atuais diferem. A política recebe
o formato do chamador e o reproduz byte a byte:

| Formato | Usado por | `action` | `actor_id` | `resource_id` |
|---|---|---|---|---|
| `dafOrganization` | Organization | `organization.access` | usuário se a sessão está viva; NULL se não | NULL |
| `dafScoped` | Records, Access | `authorization.<permissão>` | usuário (mesmo com sessão morta) | `EstablishmentId + CompanyId` concatenados (NULL se vazio) |

- **Decisão DA-2** (futura): unificar o formato. A concatenação em `resource_id` é
  um artefato, não um contrato intencional. Isso exige revisão dos testes de API e
  aprovação.
- Em ambos os formatos: sessão morta → `ESessionDenied`; sem concessão → exceção 403
  do módulo. A auditoria é gravada antes de levantar a exceção, e o executor confirma
  a transação.

### 5.6 Estratégia de prova de equivalência

Um **teste diferencial** (Delphi, SQLite em `%TEMP%`) gera a matriz:

- vínculos: instalação, empresa e filial;
- estados: perfil ativo/inativo, empresa ativa/inativa, filial ativa/inativa;
- alvos: instalação, empresa e filial, com e sem `ABranchRead`.

Para cada combinação, ele compara o resultado de `TScopedAuthorizer.Demand` (SQL
atual) e do predicado de Organization com o da nova política. A política nova só
substitui a antiga quando a matriz inteira coincide.

## 6. Persistência

### 6.1 Contexto e repositórios

- `TPersistenceContext` (ADR-0013 § 1): dono da conexão; expõe `IUnitOfWork`;
  cria repositórios com a sua conexão.
- **Contrato de repositório de agregado:** `Find(Id, out Aggregate): Boolean`,
  `Add(Aggregate)`, `Update(Aggregate, ExpectedVersion)`, que levanta conflito se
  zero linhas forem afetadas. Não aceita nem retorna `TDataSet`, `TFDQuery`,
  `TFDConnection`, JSON ou SQL. Recebe e devolve records, sem posse.
- **Serviços de consulta** (`I<Módulo>Queries`): listagens, leituras compostas e
  leitura após escrita para montar a resposta (com `created_at`/`updated_at`).
  Retornam DTOs.
- Toda consulta e alteração filtra o escopo do tenant (`company_id` e, quando
  aplicável, `establishment_id`). Isso não é autorização; é defesa em profundidade.

### 6.2 Mapeamento e SQL

- Colunas explícitas em todo `SELECT` (os quatro `SELECT *` de
  `Infrastructure.Identity` são removidos quando aquele repositório for tocado).
- Mapeamento por agregado num só lugar (mapeador explícito ou ORM aprovado na Fase 2).
  Tradução de erros do driver num só lugar.
- Valores sempre parametrizados. Nomes de tabela/coluna só a partir de constantes.

### 6.3 Migrações (D8)

- Migrações publicadas (001–006 e `sample 001`) são imutáveis. Um teste congela o
  SHA-256 de cada uma (achado I-05).
- Migrações novas usam SQL literal autocontido, sem as constantes compartilhadas
  `IdConstraint`/`Fields`/`Common`, e são compatíveis com upgrade de instalações
  existentes.
- Mudanças em tabelas alimentadas pela migração de exemplo (`economic_groups`,
  `companies`, `establishments`, `categories`, `units`, `products`, `menus`,
  `menu_items`, `prices`, `rooms`, `dining_tables`) são **aditivas**: colunas novas
  são anuláveis ou têm `DEFAULT`, e nada é renomeado ou removido. Caso contrário,
  uma nova migração de exemplo versionada acompanha a mudança. `test-sample-data.py`
  é obrigatório nessas fatias.

## 7. Verificação arquitetural automatizada

`scripts/check-architecture.py` (Python, sem dependências externas):

1. Lê as cláusulas `uses` (interface e implementation) de `src/delphi/**/*.pas`
   e dos `.dpr` do servidor.
2. Classifica cada unit pela camada do nome (`RhemAliceFood.Domain.*`, …).
3. Falha nas dependências proibidas pela matriz do ADR-0012. A primeira execução
   deve encontrar exatamente uma violação conhecida: `ApiServer` → `FireDAC.Stan.Error`
   (achado H-02). Ela fica registrada como exceção temporária com prazo (fim do piloto).
4. É executado por `scripts\test-delphi.cmd` antes da compilação.

O script verifica a direção das dependências, não a qualidade do modelo.
