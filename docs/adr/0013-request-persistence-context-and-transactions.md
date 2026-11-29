# ADR-0013: contexto de persistência por requisição e estratégia transacional

- **Status:** aceito como **objetivo arquitetural** (D3). A implementação muda a
  topologia de conexões apenas no estágio S2, depois de cumpridos os pré-requisitos
  da seção 4. Políticas de sessão, autenticação, auditoria e concorrência ficam
  inalteradas (D4).
- **Data:** 2026-11-29
- **Revisa:** ADR-0002 (posse da conexão). **Preserva integralmente:** ADR-0006.
- **Origem:** `docs/architecture/assessment.md` (achados A-02, I-04)

## Contexto: topologia atual medida no código

| Rotas | Conexões | Transações `BEGIN IMMEDIATE` | Sequência |
|---|---|---|---|
| `POST /v1/sessions` | 1 | 1 | `SignIn` (Argon2 dentro do bloqueio, ADR-0006) |
| `GET /v1/sessions/current` | 1 | 1 | `Authenticate` |
| `DELETE /v1/sessions/current` | 1 | 2 | `Authenticate` → revogar (já reutiliza a conexão entre duas transações) |
| `/v1/economic-groups`, `/v1/companies`, `/v1/establishments` | **3** | **3** | adaptador `Authenticate` → serviço `Authenticate` → operação |
| catálogo, cardápios, preços, salão, usuários, perfis, `/v1/me/contexts` | 2 | 2 | serviço `Authenticate` → operação |

Toda transação usa `xiSnapshot`, que o driver SQLite emite como `BEGIN IMMEDIATE`
(ADR-0006). A transação de operação **revalida a sessão** em SQL antes da concessão.
Em negação de acesso ou sessão inválida, o serviço faz **commit** da transação de
operação, para persistir a auditoria da negação.

## Decisão

### 1. Responsabilidades

| Elemento | Camada | Responsabilidade |
|---|---|---|
| `IUnitOfWork` (existente) | Application | iniciar, confirmar, desfazer, `IsActive`; rejeita transação aninhada (já faz) |
| `TPersistenceContext` (novo) | Infrastructure | dono de **uma** `TFDConnection`; aberta sob demanda e fechada no fim do escopo; expõe `IUnitOfWork`; cria os repositórios ligados à sua conexão; nunca compartilhado entre threads |
| Repositórios | Infrastructure | usam a conexão do contexto que os criou; exigem transação ativa (guarda já existente); não abrem, confirmam nem desfazem transações |
| Serviços de aplicação | Application | definem os limites de cada transação de operação |
| Escopo de requisição | Bootstrap | cria e libera o(s) contexto(s) (ADR-0012) |

Uma conexão compartilhada **não** implica uma transação única. O contexto executa
transações curtas e sequenciais, como `SignOut` já faz.

### 2. Transações permanecem separadas e curtas

- A transação de autenticação (`Authenticate`, que grava `last_used_at`) e a de
  operação continuam **separadas e na mesma ordem**. Fundi-las faria um rollback da
  operação desfazer o *touch* da sessão e a auditoria de negação de sessão, e
  aumentaria o tempo de posse do escritor. Fica **rejeitado**.
- Nenhuma transação pode abranger:
  - leitura do corpo HTTP ou escrita da resposta;
  - chamadas de rede (por exemplo, o futuro NFEServer: usar Outbox, ver § 6);
  - espera por usuário;
  - composição de dependências.
- Exceções existentes, mantidas por decisão anterior:
  - verificação Argon2 dentro do bloqueio no `SignIn` (ADR-0006);
  - gravação local do arquivo de imagem (≤ 512 KiB) dentro da transação de
    `AddImage`, com remoção em caso de falha (ADR-0008).
- Hash Argon2 de senha nova continua **antes** da transação (`CreateUser`,
  `ResetPassword`, `Bootstrap`), como hoje.

### 3. Padrão único de execução e invariante da auditoria de negação

O padrão "iniciar → autorizar → operar → confirmar; em `EAccessForbidden`/`ESessionDenied`
confirmar; nas demais exceções desfazer" está copiado em cada serviço (`Fail`).
Ele será centralizado num executor de operação da Application, com a mesma
semântica. Isso só é seguro sob esta **invariante**: a autorização (incluindo a
revalidação da sessão) é executada antes de qualquer escrita de negócio na
transação. Assim, confirmar após uma negação grava apenas a auditoria. O executor
impõe a ordem por construção, e um teste de regressão verifica que nenhuma escrita
de negócio sobrevive a uma negação.

### 4. Estágios de adoção

| Estágio | Mudança | Comportamento | Pré-requisito |
|---|---|---|---|
| **S0** (hoje) | — | topologia da tabela acima | — |
| **S1** | `TPersistenceContext` e escopo de requisição introduzidos; cada `TSqliteUnitOfWork` criado hoje passa a ser um contexto | **idêntico**: mesmas conexões, transações, ordem e SQL | testes atuais verdes |
| **S2** | autenticação e operação de uma requisição usam o **mesmo contexto** (mesma conexão), com transações ainda separadas e na mesma ordem | número de conexões cai para 1 por requisição; transações, bloqueios, `last_used_at`, auditoria e códigos HTTP inalterados | (a) linha de base de carga/concorrência registrada em S1; (b) mesma bateria em S2 sem novos erros nem regressão de latência fora do ruído medido; (c) aprovação explícita do responsável |
| **S3** | candidatos **não propostos**: leitura `DEFERRED` em GET, granularidade de `last_used_at`, Argon2 fora do bloqueio, eliminar a autenticação duplicada do adaptador de Organization | alteram políticas do ADR-0006 | medições de S2 + novo ADR revisando o ADR-0006 + aprovação (D4) |

A autenticação dupla nas rotas de Organization é preservada até S3. Ela também define
a precedência atual de erro nessas rotas: um token inválido com corpo inválido
devolve 401 antes de 400. Essa precedência é contrato observado.

### 5. Falhas e concorrência

- Conflito de versão: `UPDATE ... WHERE version = :expected`, zero linhas = 412
  (inalterado). Ausência de `If-Match` = 428.
- Violação de unicidade/FK/gatilho: traduzida na Infrastructure para exceções
  tipadas por um tradutor único (achado I-03). Os mesmos códigos de hoje são
  preservados. O reconhecimento de `price_overlap` continua pela mensagem do
  `RAISE`, que é controlada pelo próprio esquema.
- `SQLITE_BUSY` após 5 s de espera continua resultando em 500 `internal_error`. Mudar
  para 503 com `Retry-After` é candidato a decisão futura, não incluído.
- O destrutor do contexto desfaz transação pendente (garantia atual do
  `TSqliteUnitOfWork`).

### 6. Restrições para integrações futuras

Uma solicitação ao NFEServer (D10) será gravada numa tabela Outbox na **mesma**
transação da mudança de negócio e enviada fora de transação por um despachante
idempotente. Desenho detalhado só depois do contrato REST do NFEServer.

### 7. Testes de carga e concorrência (pré-requisito de S2)

`scripts/test-load-api.py` (novo, Fase 3 passo 0), com servidor em diretório e porta
temporários, como os demais testes:

- clientes simultâneos 1, 4, 8 e 16, cada um com sessão própria;
- mistura de GET de listagem, PUT com versão e logins concorrentes;
- registros: vazão, latência p50/p95/máx, contagem de 5xx, `SQLITE_BUSY`, sessões
  revogadas indevidamente e conflitos 412 esperados × inesperados;
- resultados gravados em `build/evidence/load/` (não versionado) e resumidos em
  `progress.md`.

Testes de concorrência com critério de aprovação:

- dois PUT com a mesma versão resultam em exatamente um 200 e um 412;
- N requisições paralelas com a mesma sessão não revogam a sessão (regressão do
  relatório da Etapa 3);
- login concorrente com leituras não gera 5xx;
- bootstrap concorrente gera um único administrador (já existe).

## Impacto sobre ADRs anteriores

- **ADR-0002:** "a implementação Infrastructure possui uma conexão FireDAC por
  instância [de `IUnitOfWork`]" passa a ser "o `TPersistenceContext` possui a conexão;
  `IUnitOfWork` é a interface de controle transacional desse contexto". Continuam
  valendo: conexões não compartilhadas entre threads, rollback ao destruir,
  `foreign_keys=ON` por conexão, espera de 5 s e migrações.
- **ADR-0006:** nenhuma alteração. Isolamento, `LockWait`, `BusyTimeout`, journal,
  synchronous, Argon2 no bloqueio, *touch* de sessão, prazos e auditoria permanecem.

## Consequências

- A posse da conexão fica explícita e testável.
- Até S2 não há ganho de desempenho: S1 é só estrutural.
- Qualquer redução de serialização exige números e um ADR próprio.
