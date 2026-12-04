# Arquitetura

## Estilo

Monolito modular composto por um servidor API independente e clientes
Windows e web. Os limites entre modulos devem permanecer explicitos para
permitir substituicao e evolucao sem acesso direto a detalhes de persistencia.

## Componentes e responsabilidades

- **Domain:** entidades, objetos de valor, regras confirmadas e interfaces de
  repositorio; nao depende de VCL, HTTP ou FireDAC.
- **Application:** casos de uso, coordenacao de dominio e transacoes; recebe
  dependencias por injecao explicita.
- **Infrastructure:** adaptadores FireDAC, repositorios, SQLite, migracoes e
  integracoes externas.
- **API Server:** adaptadores HTTP; transforma requisicoes em operacoes da
  aplicacao. O Delphi fornece nesta etapa uma rota de integridade minima.
- **Desktop:** executavel administrativo VCL independente, com formulario shell,
  paginas TFrame desenhadas em .dfm (ADR-0007), ThemeManager e cliente HTTP de health.
  Formularios nao implementam regras de negocio nem acessam o banco diretamente.
  Nesta etapa as paginas exibem somente dados ficticios e nao persistem cadastros.
- **Web Clients:** interfaces React/TypeScript e futura PWA; comunicam-se pela
  API, nunca diretamente com SQLite.
- **Automated Tests:** testes DUnitX para codigo Delphi e Vitest para frontend.

## Estrutura do servidor (`src/delphi`)

Organizada como um projeto ASP.NET Core + Entity Framework (ADR-0012, ADR-0014, ADR-0015,
ADR-0016). A unit segue a pasta (`RhemAliceFood.<Camada>.<Pasta>.<Nome>`). Para criar um
módulo, siga [module-development-guide.md](architecture/module-development-guide.md).

```
Domain/
  Entities/        EconomicGroup, Company, Establishment (mapeadas pelo Trysil, com regras)
  ValueObjects/    EntityId, DisplayName, Cnpj
  Exceptions/      erros de regra de negócio (código estável da API)
  Interfaces/      contratos de repositório
  Rules/           motor declarativo de cadastros simples (ADR-0008/0011)
Application/
  Services/        casos de uso (Organization, Security, Access, Records)
  DTOs/ Interfaces/ UnitOfWork, OrganizationAccess, AuditLog, ServerLog
Infrastructure/
  Context/         Database (Firebird Embedded, TDbUnitOfWork) e AppDbContext (Trysil)
  Migrations/      Runner, Schema, SampleData, SqliteImport (migração única do SQLite)
  Repositories/    TRepository<T> + repositórios por entidade; Identity, Access, Records, Audit
  Security/        Sodium (Argon2id), OrganizationAccess
  Logging/         FileLog (log diário em <DataDir>\logs)
Api/
  Controllers/     Sessions, EconomicGroups, Companies, Establishments, Access, Records
  Middlewares      contexto, erros, limites, Host/Origin/CORS, React estático, escopo
  RequestContext   contexto por requisição e resolução de serviços (Req.Services)
  Server           host Horse (HTTP.sys), /health, start/stop gracioso
Bootstrap/         Settings (.ini + ambiente), DependencyInjection (Composition Root),
                   Host (ciclo de vida), WindowsService, Security
RhemAliceFood.Server.dpr   equivalente ao Program.cs (console ou --service)
```

Fluxo de uma requisição: HTTP.sys → Horse → middlewares → Controller → Service
(transação curta, autenticação, autorização, regras, auditoria) → Repository (Trysil ou SQL
parametrizado) → TAppDbContext/TDbUnitOfWork → Firebird Embedded. Serviços são criados por
requisição (factories registradas em `Req.Services`) e liberados pelo Horse ao final,
inclusive após exceções.

## Persistência

Firebird 5 Embedded (ADR-0016) em `<DataDir>hemalice-food.fdb`, acessado somente pelo
servidor (e pelo AdminTool local). Uma conexão por serviço da requisição, transações
READ COMMITTED com espera de lock, migrações versionadas com checksum
(`schema_migrations`) aplicadas antes de abrir a porta. Dinheiro em centavos `BIGINT`.

## Rede, clientes e operação

- Binding/porta/hosts/origens configuráveis; loopback por padrão, rede local com
  `Bind=0.0.0.0` + `AllowedHosts` ([deployment.md](deployment.md)).
- Desktop VCL (`RHEMALICE_FOOD_API_URL`), React (`VITE_API_BASE_URL` ou mesma origem) e
  futuros apps consomem só a API. O React pode ser publicado pelo próprio servidor
  (`WebRoot`, SPA com cache imutável de `assets/`), sem Node.js em produção.
- PDV, pedidos/salão, KDS, painel público e rastreio serão telas Web operacionais sobre a mesma
  API; diagnóstico, lacunas e fases estão em
  [operational-web-plan.md](architecture/operational-web-plan.md).
- O servidor tem ciclo de vida próprio: console para debug e serviço do Windows em produção;
  fechar o Desktop não afeta a API.
- `GET /health` indica processo ativo; não atesta banco nem módulos.
- Operação comercial não depende de internet. NFEServer segue como serviço fiscal à parte.

## Tecnologias

Delphi 13 Florence (Win32) e VCL; Horse 3.3.16 + HTTP.sys; Trysil 2.1.0 + FireDAC;
Firebird 5 Embedded; libsodium (Argon2id); React, TypeScript, Vite, Vitest; DUnitX.
ACBr futuramente para integrações fiscais e impressão, sujeito a validação.

## Cliente desktop

`RhemAliceFood.Desktop.dpr` depende somente das units Desktop e bibliotecas Delphi de
interface/HTTP (`System.Net.HttpClient`), sem FireDAC, banco ou infraestrutura do servidor.
Uma thread dedicada consulta a API; só a thread principal atualiza controles. A área central
hospeda frames reutilizáveis (ADR-0003, ADR-0007).
