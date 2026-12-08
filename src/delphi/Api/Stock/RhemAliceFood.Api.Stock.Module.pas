unit RhemAliceFood.Api.Stock.Module;

// Composição da feature Stock: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TStockModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Stock.UseCase,
  RhemAliceFood.Application.Stock.GetStockBalances,
  RhemAliceFood.Application.Stock.GetStockIndicators,
  RhemAliceFood.Application.Stock.ListStockMovements,
  RhemAliceFood.Application.Stock.ReceiveStock,
  RhemAliceFood.Application.Stock.ImportStockNfe,
  RhemAliceFood.Application.Stock.ImportStockNfeWithin,
  RhemAliceFood.Application.Stock.IssueStock,
  RhemAliceFood.Application.Stock.TransferStock,
  RhemAliceFood.Application.Stock.ReverseStockMovement,
  RhemAliceFood.Application.Stock.CreateStockCount,
  RhemAliceFood.Application.Stock.ListStockCounts,
  RhemAliceFood.Application.Stock.ListStockProductions,
  RhemAliceFood.Application.Stock.ProduceStock,
  RhemAliceFood.Application.Stock.GetRecipeExplosion,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Infrastructure.Context.Database, RhemAliceFood.Application.Stock.Ports,
  RhemAliceFood.Api.Stock.Controller, RhemAliceFood.Infrastructure.Repositories.Stock,
  RhemAliceFood.Infrastructure.Organization.Authorizer, RhemAliceFood.Infrastructure.Organization.ScopeDirectory;

type
  IStockServiceFactory = interface
    ['{626C4BCE-8FFE-55F2-B423-90BC7DB3F205}']
    function CreateStock(const AClass: TStockUseCaseClass): TStockUseCase;
  end;

  TStockServiceFactory = class(TInterfacedObject, IStockServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: IIdentityFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
      const AIdleSeconds: Integer);
    function CreateStock(const AClass: TStockUseCaseClass): TStockUseCase;
  end;

constructor TStockServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: IIdentityFactory; const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

function TStockServiceFactory.CreateStock(const AClass: TStockUseCaseClass): TStockUseCase;
var
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  Work := Database;
  Result := AClass.Create(Work, TStockRepository.Create(Database.Connection),
    TScopeDirectory.Create(Database.Connection),
    TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), FSecurity.CreateAuthenticator);
end;

procedure AddStockCase(const ARequest: THorseRequest; const AFactory: IStockServiceFactory;
  const AClass: TStockUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    begin
      Result := AFactory.CreateStock(AClass);
    end);
end;

class function TStockModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: IStockServiceFactory;
begin
  Factory := TStockServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      AddStockCase(ARequest, Factory, TGetStockBalances);
      AddStockCase(ARequest, Factory, TGetStockIndicators);
      AddStockCase(ARequest, Factory, TListStockMovements);
      AddStockCase(ARequest, Factory, TReceiveStock);
      AddStockCase(ARequest, Factory, TImportStockNfe);
      AddStockCase(ARequest, Factory, TImportStockNfeWithin);
      AddStockCase(ARequest, Factory, TIssueStock);
      AddStockCase(ARequest, Factory, TTransferStock);
      AddStockCase(ARequest, Factory, TReverseStockMovement);
      AddStockCase(ARequest, Factory, TCreateStockCount);
      AddStockCase(ARequest, Factory, TListStockCounts);
      AddStockCase(ARequest, Factory, TListStockProductions);
      AddStockCase(ARequest, Factory, TProduceStock);
      AddStockCase(ARequest, Factory, TGetRecipeExplosion);
    end;
end;

end.
