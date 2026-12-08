unit RhemAliceFood.Api.Production.Module;

// Composição da feature Production: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TProductionModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Infrastructure.Context.Database, RhemAliceFood.Application.Services.Production,
  RhemAliceFood.Api.Production.Controller, RhemAliceFood.Infrastructure.Repositories.Production,
  RhemAliceFood.Infrastructure.Organization.Authorizer, RhemAliceFood.Infrastructure.Organization.ScopeDirectory;

type
  TProductionServiceFactory = class(TInterfacedObject, IProductionServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: IIdentityFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
      const AIdleSeconds: Integer);
    function CreateProductionService: TProductionService;
  end;

constructor TProductionServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: IIdentityFactory; const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

function TProductionServiceFactory.CreateProductionService: TProductionService;
var
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  Work := Database;
  Result := TProductionService.Create(Work, TProductionRepository.Create(Database.Connection),
    TScopeDirectory.Create(Database.Connection), TScopedAuthorizer.Create(Database.Connection, FIdleSeconds),
    FSecurity.CreateAuthenticator);
end;

class function TProductionModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: IProductionServiceFactory;
begin
  Factory := TProductionServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TProductionService,
        function: TObject
        begin
          Result := Factory.CreateProductionService;
        end);
    end;
end;

end.
