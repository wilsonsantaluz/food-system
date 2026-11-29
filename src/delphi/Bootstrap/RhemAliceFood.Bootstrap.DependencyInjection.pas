unit RhemAliceFood.Bootstrap.DependencyInjection;

// Composition Root do servidor (ADR-0012), equivalente ao ConfigureServices do ASP.NET,
// sem container: tudo é montado aqui, por construtor.
//
// Lifetimes:
// - Processo: configuração, libsodium, relógio, política de sessão, controllers, servidor.
// - Requisição: contexto de persistência (conexão + transação), repositórios e serviço,
//   criados pelas factories abaixo e liberados pelo controller ao fim da requisição.

interface

uses
  RhemAliceFood.Infrastructure.Context.Database, RhemAliceFood.Api.Server;

type
  TCompositionRoot = class
  public
    // Cria o servidor com todos os controllers. O chamador é dono do servidor.
    class function CreateApiServer(const APort: Word; const AConfig: TDatabaseConfig;
      const ASodiumLibraryPath: string): TRhemAliceFoodApiServer; static;
  end;

implementation

uses
  RhemAliceFood.Application.Interfaces.UnitOfWork,
  RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Application.Services.Organization,
  RhemAliceFood.Application.Services.Access,
  RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Infrastructure.Context.AppDbContext,
  RhemAliceFood.Infrastructure.Repositories.EconomicGroup,
  RhemAliceFood.Infrastructure.Repositories.Company,
  RhemAliceFood.Infrastructure.Repositories.Establishment,
  RhemAliceFood.Infrastructure.Repositories.Audit,
  RhemAliceFood.Infrastructure.Repositories.Access,
  RhemAliceFood.Infrastructure.Repositories.Records,
  RhemAliceFood.Infrastructure.Security.OrganizationAccess,
  RhemAliceFood.Api.Controllers.Base,
  RhemAliceFood.Api.Controllers.EconomicGroups,
  RhemAliceFood.Api.Controllers.Companies,
  RhemAliceFood.Api.Controllers.Establishments,
  RhemAliceFood.Api.Controllers.Access,
  RhemAliceFood.Api.Controllers.Records,
  RhemAliceFood.Api.Controllers.Sessions,
  RhemAliceFood.Bootstrap.Security;

type
  // Grupos, empresas e estabelecimentos: Trysil (TAppDbContext) + repositórios por entidade.
  TOrganizationServiceFactory = class(TInterfacedObject, IOrganizationServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FClock: IClock;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AClock: IClock; const AIdleSeconds: Integer);
    function CreateOrganizationService: TOrganizationService;
  end;

  // Usuários, perfis e vínculos (ainda em repositório SQL próprio; migra depois para entidades).
  TAccessServiceFactory = class(TInterfacedObject, IAccessServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FClock: IClock;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AClock: IClock; const AIdleSeconds: Integer);
    function CreateAccessService: TAccessService;
  end;

  // Cadastros declarativos (ADR-0008/0011; migram para entidades na próxima etapa).
  TRecordServiceFactory = class(TInterfacedObject, IRecordServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AIdleSeconds: Integer);
    function CreateRecordService: TRecordService;
  end;

{ TOrganizationServiceFactory }

constructor TOrganizationServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: ISecurityServiceFactory; const AClock: IClock; const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FClock := AClock;
  FIdleSeconds := AIdleSeconds;
  TAppDbContext.RegisterDatabase(FConfig);
end;

function TOrganizationServiceFactory.CreateOrganizationService: TOrganizationService;
var
  Security: TSecurityService;
  Db: TAppDbContext;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Db := TAppDbContext.Create(FConfig);
    Work := Db;
    Result := TOrganizationService.Create(Work,
      TEconomicGroupRepository.Create(Db),
      TCompanyRepository.Create(Db),
      TEstablishmentRepository.Create(Db),
      TOrganizationAccessService.Create(Db, FClock, FIdleSeconds),
      TAuditRepository.Create(Db),
      Security);
  except
    Security.Free;
    raise;
  end;
end;

{ TAccessServiceFactory }

constructor TAccessServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: ISecurityServiceFactory; const AClock: IClock; const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FClock := AClock;
  FIdleSeconds := AIdleSeconds;
end;

function TAccessServiceFactory.CreateAccessService: TAccessService;
var
  Security: TSecurityService;
  Database: TSqliteUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TSqliteUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TAccessService.Create(Work, TAccessRepository.Create(Database.Connection),
      TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), Security,
      FSecurity.PasswordHasher, FClock);
  except
    Security.Free;
    raise;
  end;
end;

{ TRecordServiceFactory }

constructor TRecordServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: ISecurityServiceFactory; const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

function TRecordServiceFactory.CreateRecordService: TRecordService;
var
  Security: TSecurityService;
  Database: TSqliteUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TSqliteUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TRecordService.Create(Work, TRecordRepository.Create(Database.Connection),
      TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), Security,
      TFileImageStore.ForDatabase(FConfig));
  except
    Security.Free;
    raise;
  end;
end;

{ TCompositionRoot }

class function TCompositionRoot.CreateApiServer(const APort: Word; const AConfig: TDatabaseConfig;
  const ASodiumLibraryPath: string): TRhemAliceFoodApiServer;
var
  Identity: TIdentityServiceFactory;
  Security: ISecurityServiceFactory;
  Organization: IOrganizationServiceFactory;
  Access: IAccessServiceFactory;
  Records: IRecordServiceFactory;
begin
  Identity := TIdentityServiceFactory.Create(AConfig, ASodiumLibraryPath);
  Security := Identity;
  Organization := TOrganizationServiceFactory.Create(AConfig, Security, Identity.Clock,
    Identity.Policy.IdleSeconds);
  Access := TAccessServiceFactory.Create(AConfig, Security, Identity.Clock, Identity.Policy.IdleSeconds);
  Records := TRecordServiceFactory.Create(AConfig, Security, Identity.Policy.IdleSeconds);
  // Ordem = prioridade de rota (organização antes dos cadastros aninhados em /v1/companies/{id}/...).
  Result := TRhemAliceFoodApiServer.Create(APort, [
    TEconomicGroupsController.Create(Organization, Security, APort),
    TCompaniesController.Create(Organization, Security, APort),
    TEstablishmentsController.Create(Organization, Security, APort),
    TAccessController.Create(Access, APort),
    TRecordsController.Create(Records, APort),
    TSessionsController.Create(Security, APort)]);
end;

end.
