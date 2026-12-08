unit RhemAliceFood.Api.Stock.RegistryModule;

// Composição da feature Stock: cada caso de uso nasce por requisição, com conexão própria.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TStockRegistryModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory, RhemAliceFood.Infrastructure.Organization.Authorizer,
  RhemAliceFood.Application.Stock.SupplierPorts, RhemAliceFood.Infrastructure.Stock.SupplierRepository,
  RhemAliceFood.Application.Stock.ListSuppliers, RhemAliceFood.Application.Stock.GetSupplier,
  RhemAliceFood.Application.Stock.CreateSupplier, RhemAliceFood.Application.Stock.UpdateSupplier,
  RhemAliceFood.Application.Stock.DeleteSupplier, RhemAliceFood.Application.Stock.StockWarehousePorts,
  RhemAliceFood.Infrastructure.Stock.StockWarehouseRepository,
  RhemAliceFood.Application.Stock.ListStockWarehouses, RhemAliceFood.Application.Stock.GetStockWarehouse,
  RhemAliceFood.Application.Stock.CreateStockWarehouse, RhemAliceFood.Application.Stock.UpdateStockWarehouse,
  RhemAliceFood.Application.Stock.DeleteStockWarehouse, RhemAliceFood.Application.Stock.StockPolicyPorts,
  RhemAliceFood.Infrastructure.Stock.StockPolicyRepository, RhemAliceFood.Application.Stock.ListStockPolicies,
  RhemAliceFood.Application.Stock.GetStockPolicy, RhemAliceFood.Application.Stock.CreateStockPolicy,
  RhemAliceFood.Application.Stock.UpdateStockPolicy, RhemAliceFood.Application.Stock.DeleteStockPolicy,
  RhemAliceFood.Application.Stock.StockConversionPorts,
  RhemAliceFood.Infrastructure.Stock.StockConversionRepository,
  RhemAliceFood.Application.Stock.ListStockConversions, RhemAliceFood.Application.Stock.GetStockConversion,
  RhemAliceFood.Application.Stock.CreateStockConversion, RhemAliceFood.Application.Stock.UpdateStockConversion,
  RhemAliceFood.Application.Stock.DeleteStockConversion, RhemAliceFood.Application.Stock.StockRecipePorts,
  RhemAliceFood.Infrastructure.Stock.StockRecipeRepository, RhemAliceFood.Application.Stock.ListStockRecipes,
  RhemAliceFood.Application.Stock.GetStockRecipe, RhemAliceFood.Application.Stock.CreateStockRecipe,
  RhemAliceFood.Application.Stock.UpdateStockRecipe, RhemAliceFood.Application.Stock.DeleteStockRecipe,
  RhemAliceFood.Application.Stock.StockRecipeLinePorts,
  RhemAliceFood.Infrastructure.Stock.StockRecipeLineRepository,
  RhemAliceFood.Application.Stock.ListStockRecipeLines, RhemAliceFood.Application.Stock.GetStockRecipeLine,
  RhemAliceFood.Application.Stock.CreateStockRecipeLine, RhemAliceFood.Application.Stock.UpdateStockRecipeLine,
  RhemAliceFood.Application.Stock.DeleteStockRecipeLine;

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

class function TStockRegistryModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
begin
  Context := AContext;
  Result :=
    procedure(ARequest: THorseRequest)
    begin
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
