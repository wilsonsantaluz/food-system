# ADR-0012: Composition Root explícito e ciclo de vida das dependências

- **Status:** aceito (decisão D6 do responsável, 2026-11-29)
- **Data:** 2026-11-29
- **Origem:** `docs/architecture/assessment.md` (achados I-01, I-04, I-07)

## Contexto

As dependências são montadas por quatro *factories* na Infrastructure
(`TIdentityServiceFactory`, `TOrganizationServiceFactory`, `TAccessServiceFactory`,
`TRecordServiceFactory`). Elas instanciam serviços de aplicação, releem
`TSessionPolicy.FromEnvironment` a cada requisição e criam `TSystemClock`
internamente. `RhemAliceFood.Server.dpr` chama `TDatabaseConfig.FromEnvironment`
cinco vezes. A posse de objetos é implícita: os serviços liberam o
`TSecurityService` que recebem e os repositórios usam uma `TFDConnection` cuja
vida depende da contagem de referências de `IUnitOfWork`.

## Decisão

### 1. Bootstrap sem container

- Nova camada **Bootstrap**, com units criadas conforme a necessidade:
  - `RhemAliceFood.Bootstrap.Configuration`: `TServerConfiguration` (porta, `TDatabaseConfig`,
    `TSessionPolicy`, caminho da libsodium), lida **uma vez** na inicialização;
  - `RhemAliceFood.Bootstrap.CompositionRoot`: `TCompositionRoot`, que cria os
    objetos de processo e implementa as factories de escopo de requisição.
- Injeção apenas por construtor. Sem Spring4D ou outro container nesta etapa: são
  ~4 serviços e ~8 repositórios, e um container não resolveria problema concreto.
  A decisão deve ser reavaliada se o número de módulos tornar a composição manual
  repetitiva a ponto de gerar erros.
- Sem Service Locator: domínio, serviços e repositórios nunca recebem o
  Composition Root nem um registro genérico. Só os adaptadores HTTP recebem
  *factories* tipadas, declaradas na Application (`IOrganizationServiceFactory` etc.).
- `RhemAliceFood.Server.dpr` e `RhemAliceFood.AdminTool.dpr` passam a ter apenas:
  ler configuração → aplicar migrações → criar o root → executar. Os testes podem
  ter um root próprio com *fakes*.

### 2. Regra de dependência

| Camada | Pode depender de |
|---|---|
| Domain | RTL (`System.SysUtils`, `System.DateUtils`, `System.Hash`, `System.StrUtils`, `System.Generics.*`) |
| Application | Domain, Application |
| Infrastructure | Domain, Application, FireDAC, Data.DB, IO, libsodium |
| API | Application, Domain (tipos e VOs), Indy, `System.JSON` |
| Bootstrap | todas as anteriores |
| Desktop/Web | nenhuma unit do servidor (somente HTTP) |

Proibido no Domain: FireDAC, Data.DB, Indy/HTTP, `System.JSON`, VCL, FMX, ACBr,
NFEServer e qualquer unit `Application.*`, `Infrastructure.*`, `Api.*`, `Bootstrap.*`.
A verificação é automatizada por `scripts/check-architecture.py` (Fase 3, passo 0).

### 3. Ciclos de vida

| Lifetime | Objetos | Regra |
|---|---|---|
| **Processo** | `TServerConfiguration`, `TSodiumCrypto` (`IPasswordHasher`/`ITokenGenerator`, semáforo de 2 cálculos), `IClock` do sistema, hash *dummy* de login, `TCompositionRoot`, servidor e adaptadores HTTP | imutáveis ou sincronizados internamente; seguros entre threads Indy |
| **Requisição** | contexto(s) de persistência (conexão), repositórios, política de acesso, log de auditoria, serviços de aplicação | criados pelo adaptador no início da requisição, usados por uma única thread Indy, liberados em `try/finally` no fim |
| **Operação** | transação | começa e termina dentro de um método de serviço; nunca sobrevive ao escopo da requisição (ADR-0013) |

A troca de "reler a política de sessão a cada requisição" por "ler uma vez" não altera
o comportamento. As variáveis de ambiente de um processo só mudam pelo próprio
processo, que não as altera. `TIdentityServiceFactory` já lê a política uma vez, na
inicialização, e aborta o servidor se ela for inválida, de modo que as releituras
por requisição sempre retornam o mesmo valor.

### 4. Regras de posse de memória

1. Cada objeto tem exatamente um dono, documentado no ponto de criação.
2. Um objeto derivado de `TInterfacedObject` é manipulado só por interface depois de
   atribuído a uma. Nunca recebe `Free` manual. O `Database.Free` atual em
   `Server.dpr` funciona só porque nenhuma interface é obtida, e deixa de existir.
3. Entidades, Value Objects e DTOs são records: não há posse.
4. O **escopo de requisição** é dono dos contextos de persistência, repositórios e
   serviços. O destrutor libera na ordem serviços → repositórios → contexto, de modo
   que a conexão sobrevive a quem a usa. Essa ordem é explícita no destrutor e não
   depende da ordem de finalização de campos.
5. Serviços **não** liberam colaboradores. Hoje `TRecordService`, `TOrganizationService`
   e `TAccessService` liberam o `TSecurityService` recebido; essa posse passa ao escopo.
6. Sem variáveis globais mutáveis. O relógio é sempre injetado (`IClock`); a
   infraestrutura deixa de instanciar `TSystemClock` internamente.

### 5. Transição gradual (D7)

As factories existentes continuam funcionando até que cada módulo seja refatorado.
O piloto Organization move apenas `TOrganizationServiceFactory` para o Bootstrap.
As demais são criadas pelo root, mas permanecem em suas units até a Fase 5. Nenhuma
unit é movida em massa.

## Impacto sobre ADRs anteriores

- **ADR-0002**: "futuros repositórios recebem a conexão por injeção" continua
  verdadeiro, mas quem injeta passa a ser o contexto de persistência criado pelo
  Bootstrap, e não o serviço (ver ADR-0013).
- **ADR-0005/0006**: o binding libsodium continua singleton de processo com o mesmo
  limite de concorrência; nenhuma política muda.

## Consequências

- Um único lugar descreve o grafo de objetos e seus lifetimes.
- Os adaptadores HTTP passam a depender de factories implementadas no Bootstrap.
  Os testes podem compor serviços com repositórios em memória.
- O custo é uma camada a mais nos `.dpr`/`.dproj` e no `build-delphi.cmd`
  (caminhos `-U`).
