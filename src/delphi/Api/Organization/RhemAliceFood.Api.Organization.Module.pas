unit RhemAliceFood.Api.Organization.Module;

// Composição da feature Organization: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TOrganizationModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Interfaces.UnitOfWork, RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Infrastructure.Context.Database, RhemAliceFood.Infrastructure.Security.OrganizationAccess,
  RhemAliceFood.Application.Services.Organization, RhemAliceFood.Api.Organization.Controller,
  RhemAliceFood.Infrastructure.Context.AppDbContext, RhemAliceFood.Infrastructure.Repositories.EconomicGroup,
  RhemAliceFood.Infrastructure.Repositories.Company, RhemAliceFood.Infrastructure.Repositories.Establishment,
  RhemAliceFood.Infrastructure.Repositories.Audit;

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

class function TOrganizationModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: IOrganizationServiceFactory;
begin
  Factory := TOrganizationServiceFactory.Create(AContext.Config, AContext.Security, AContext.Clock,
    AContext.IdleSeconds);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TOrganizationService,
        function: TObject
        begin
          Result := Factory.CreateOrganizationService;
        end);
    end;
end;

end.
