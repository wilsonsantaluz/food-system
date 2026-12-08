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
  RhemAliceFood.Application.Production.UseCase,
  RhemAliceFood.Application.Production.GetProductionBoard,
  RhemAliceFood.Application.Production.GetProductionHistory,
  RhemAliceFood.Application.Production.StartProductionItem,
  RhemAliceFood.Application.Production.CompleteProductionItem,
  RhemAliceFood.Application.Production.DeliverProductionItem,
  RhemAliceFood.Application.Production.RequestProductionCancel,
  RhemAliceFood.Application.Production.AuthorizeProductionCancel,
  RhemAliceFood.Application.Production.DenyProductionCancel,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Infrastructure.Context.Database, RhemAliceFood.Application.Production.Ports,
  RhemAliceFood.Api.Production.Controller, RhemAliceFood.Infrastructure.Repositories.Production,
  RhemAliceFood.Infrastructure.Organization.Authorizer, RhemAliceFood.Infrastructure.Organization.ScopeDirectory;

type
  IProductionServiceFactory = interface
    ['{3BE52F90-74D9-5139-B8FC-44A58DE4E580}']
    function CreateProduction(const AClass: TProductionUseCaseClass): TProductionUseCase;
  end;

  TProductionServiceFactory = class(TInterfacedObject, IProductionServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: IIdentityFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
      const AIdleSeconds: Integer);
    function CreateProduction(const AClass: TProductionUseCaseClass): TProductionUseCase;
  end;

constructor TProductionServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: IIdentityFactory; const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

function TProductionServiceFactory.CreateProduction(const AClass: TProductionUseCaseClass): TProductionUseCase;
var
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  Work := Database;
  Result := AClass.Create(Work, TProductionRepository.Create(Database.Connection),
    TScopeDirectory.Create(Database.Connection), TScopedAuthorizer.Create(Database.Connection, FIdleSeconds),
    FSecurity.CreateAuthenticator);
end;

procedure AddProductionCase(const ARequest: THorseRequest; const AFactory: IProductionServiceFactory;
  const AClass: TProductionUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    begin
      Result := AFactory.CreateProduction(AClass);
    end);
end;

class function TProductionModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: IProductionServiceFactory;
begin
  Factory := TProductionServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      AddProductionCase(ARequest, Factory, TGetProductionBoard);
      AddProductionCase(ARequest, Factory, TGetProductionHistory);
      AddProductionCase(ARequest, Factory, TStartProductionItem);
      AddProductionCase(ARequest, Factory, TCompleteProductionItem);
      AddProductionCase(ARequest, Factory, TDeliverProductionItem);
      AddProductionCase(ARequest, Factory, TRequestProductionCancel);
      AddProductionCase(ARequest, Factory, TAuthorizeProductionCancel);
      AddProductionCase(ARequest, Factory, TDenyProductionCancel);
    end;
end;

end.
