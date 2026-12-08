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
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Infrastructure.Core.Database,
  RhemAliceFood.Application.Stock.Ports,
  RhemAliceFood.Api.Stock.Controller,
  RhemAliceFood.Infrastructure.Repositories.Stock,
  RhemAliceFood.Infrastructure.Organization.Authorizer,
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory,
  RhemAliceFood.Application.Stock.SupplierPorts,
  RhemAliceFood.Infrastructure.Stock.SupplierRepository,
  RhemAliceFood.Application.Stock.ListSuppliers,
  RhemAliceFood.Application.Stock.GetSupplier,
  RhemAliceFood.Application.Stock.CreateSupplier,
  RhemAliceFood.Application.Stock.UpdateSupplier,
  RhemAliceFood.Application.Stock.DeleteSupplier,
  RhemAliceFood.Application.Stock.StockWarehousePorts,
  RhemAliceFood.Infrastructure.Stock.StockWarehouseRepository,
  RhemAliceFood.Application.Stock.ListStockWarehouses,
  RhemAliceFood.Application.Stock.GetStockWarehouse,
  RhemAliceFood.Application.Stock.CreateStockWarehouse,
  RhemAliceFood.Application.Stock.UpdateStockWarehouse,
  RhemAliceFood.Application.Stock.DeleteStockWarehouse,
  RhemAliceFood.Application.Stock.StockPolicyPorts,
  RhemAliceFood.Infrastructure.Stock.StockPolicyRepository,
  RhemAliceFood.Application.Stock.ListStockPolicies,
  RhemAliceFood.Application.Stock.GetStockPolicy,
  RhemAliceFood.Application.Stock.CreateStockPolicy,
  RhemAliceFood.Application.Stock.UpdateStockPolicy,
  RhemAliceFood.Application.Stock.DeleteStockPolicy,
  RhemAliceFood.Application.Stock.StockConversionPorts,
  RhemAliceFood.Infrastructure.Stock.StockConversionRepository,
  RhemAliceFood.Application.Stock.ListStockConversions,
  RhemAliceFood.Application.Stock.GetStockConversion,
  RhemAliceFood.Application.Stock.CreateStockConversion,
  RhemAliceFood.Application.Stock.UpdateStockConversion,
  RhemAliceFood.Application.Stock.DeleteStockConversion,
  RhemAliceFood.Application.Stock.StockRecipePorts,
  RhemAliceFood.Infrastructure.Stock.StockRecipeRepository,
  RhemAliceFood.Application.Stock.ListStockRecipes,
  RhemAliceFood.Application.Stock.GetStockRecipe,
  RhemAliceFood.Application.Stock.CreateStockRecipe,
  RhemAliceFood.Application.Stock.UpdateStockRecipe,
  RhemAliceFood.Application.Stock.DeleteStockRecipe,
  RhemAliceFood.Application.Stock.StockRecipeLinePorts,
  RhemAliceFood.Infrastructure.Stock.StockRecipeLineRepository,
  RhemAliceFood.Application.Stock.ListStockRecipeLines,
  RhemAliceFood.Application.Stock.GetStockRecipeLine,
  RhemAliceFood.Application.Stock.CreateStockRecipeLine,
  RhemAliceFood.Application.Stock.UpdateStockRecipeLine,
  RhemAliceFood.Application.Stock.DeleteStockRecipeLine;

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

procedure AddSupplierCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TSupplierUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TSupplierRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddStockWarehouseCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TStockWarehouseUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TStockWarehouseRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddStockPolicyCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TStockPolicyUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TStockPolicyRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddStockConversionCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TStockConversionUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TStockConversionRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddStockRecipeCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TStockRecipeUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TStockRecipeRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddStockRecipeLineCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TStockRecipeLineUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TStockRecipeLineRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

class function TStockModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
  Factory: IStockServiceFactory;
begin
  Context := AContext;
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
      AddSupplierCase(ARequest, Context, TListSuppliers);
      AddSupplierCase(ARequest, Context, TGetSupplier);
      AddSupplierCase(ARequest, Context, TCreateSupplier);
      AddSupplierCase(ARequest, Context, TUpdateSupplier);
      AddSupplierCase(ARequest, Context, TDeleteSupplier);
      AddStockWarehouseCase(ARequest, Context, TListStockWarehouses);
      AddStockWarehouseCase(ARequest, Context, TGetStockWarehouse);
      AddStockWarehouseCase(ARequest, Context, TCreateStockWarehouse);
      AddStockWarehouseCase(ARequest, Context, TUpdateStockWarehouse);
      AddStockWarehouseCase(ARequest, Context, TDeleteStockWarehouse);
      AddStockPolicyCase(ARequest, Context, TListStockPolicies);
      AddStockPolicyCase(ARequest, Context, TGetStockPolicy);
      AddStockPolicyCase(ARequest, Context, TCreateStockPolicy);
      AddStockPolicyCase(ARequest, Context, TUpdateStockPolicy);
      AddStockPolicyCase(ARequest, Context, TDeleteStockPolicy);
      AddStockConversionCase(ARequest, Context, TListStockConversions);
      AddStockConversionCase(ARequest, Context, TGetStockConversion);
      AddStockConversionCase(ARequest, Context, TCreateStockConversion);
      AddStockConversionCase(ARequest, Context, TUpdateStockConversion);
      AddStockConversionCase(ARequest, Context, TDeleteStockConversion);
      AddStockRecipeCase(ARequest, Context, TListStockRecipes);
      AddStockRecipeCase(ARequest, Context, TGetStockRecipe);
      AddStockRecipeCase(ARequest, Context, TCreateStockRecipe);
      AddStockRecipeCase(ARequest, Context, TUpdateStockRecipe);
      AddStockRecipeCase(ARequest, Context, TDeleteStockRecipe);
      AddStockRecipeLineCase(ARequest, Context, TListStockRecipeLines);
      AddStockRecipeLineCase(ARequest, Context, TGetStockRecipeLine);
      AddStockRecipeLineCase(ARequest, Context, TCreateStockRecipeLine);
      AddStockRecipeLineCase(ARequest, Context, TUpdateStockRecipeLine);
      AddStockRecipeLineCase(ARequest, Context, TDeleteStockRecipeLine);
    end;
end;

end.
