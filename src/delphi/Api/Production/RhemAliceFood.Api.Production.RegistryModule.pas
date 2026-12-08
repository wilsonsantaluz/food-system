unit RhemAliceFood.Api.Production.RegistryModule;

// Composição da feature Production: cada caso de uso nasce por requisição, com conexão própria.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TProductionRegistryModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory, RhemAliceFood.Infrastructure.Organization.Authorizer,
  RhemAliceFood.Application.Production.ProductionSectorPorts,
  RhemAliceFood.Infrastructure.Production.ProductionSectorRepository,
  RhemAliceFood.Application.Production.ListProductionSectors,
  RhemAliceFood.Application.Production.GetProductionSector,
  RhemAliceFood.Application.Production.CreateProductionSector,
  RhemAliceFood.Application.Production.UpdateProductionSector,
  RhemAliceFood.Application.Production.DeleteProductionSector,
  RhemAliceFood.Application.Production.SectorCategoryPorts,
  RhemAliceFood.Infrastructure.Production.SectorCategoryRepository,
  RhemAliceFood.Application.Production.ListSectorCategories,
  RhemAliceFood.Application.Production.GetSectorCategory,
  RhemAliceFood.Application.Production.CreateSectorCategory,
  RhemAliceFood.Application.Production.UpdateSectorCategory,
  RhemAliceFood.Application.Production.DeleteSectorCategory;

procedure AddProductionSectorCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TProductionSectorUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TProductionSectorRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddSectorCategoryCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TSectorCategoryUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TSectorCategoryRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

class function TProductionRegistryModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
begin
  Context := AContext;
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      AddProductionSectorCase(ARequest, Context, TListProductionSectors);
      AddProductionSectorCase(ARequest, Context, TGetProductionSector);
      AddProductionSectorCase(ARequest, Context, TCreateProductionSector);
      AddProductionSectorCase(ARequest, Context, TUpdateProductionSector);
      AddProductionSectorCase(ARequest, Context, TDeleteProductionSector);
      AddSectorCategoryCase(ARequest, Context, TListSectorCategories);
      AddSectorCategoryCase(ARequest, Context, TGetSectorCategory);
      AddSectorCategoryCase(ARequest, Context, TCreateSectorCategory);
      AddSectorCategoryCase(ARequest, Context, TUpdateSectorCategory);
      AddSectorCategoryCase(ARequest, Context, TDeleteSectorCategory);
    end;
end;

end.
