unit RhemAliceFood.Api.Catalog.Module;

// Composição da feature Catalog: cada caso de uso nasce por requisição, com conexão própria.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TCatalogModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory, RhemAliceFood.Infrastructure.Repositories.Records,
  RhemAliceFood.Application.Catalog.CategoryPorts,
  RhemAliceFood.Infrastructure.Catalog.CategoryRepository,
  RhemAliceFood.Application.Catalog.ListCategories,
  RhemAliceFood.Application.Catalog.GetCategory,
  RhemAliceFood.Application.Catalog.CreateCategory,
  RhemAliceFood.Application.Catalog.UpdateCategory,
  RhemAliceFood.Application.Catalog.DeleteCategory,
  RhemAliceFood.Application.Catalog.UnitOfMeasurePorts,
  RhemAliceFood.Infrastructure.Catalog.UnitOfMeasureRepository,
  RhemAliceFood.Application.Catalog.ListUnitsOfMeasure,
  RhemAliceFood.Application.Catalog.GetUnitOfMeasure,
  RhemAliceFood.Application.Catalog.CreateUnitOfMeasure,
  RhemAliceFood.Application.Catalog.UpdateUnitOfMeasure,
  RhemAliceFood.Application.Catalog.DeleteUnitOfMeasure,
  RhemAliceFood.Application.Catalog.ProductPorts,
  RhemAliceFood.Infrastructure.Catalog.ProductRepository,
  RhemAliceFood.Application.Catalog.ListProducts,
  RhemAliceFood.Application.Catalog.GetProduct,
  RhemAliceFood.Application.Catalog.CreateProduct,
  RhemAliceFood.Application.Catalog.UpdateProduct,
  RhemAliceFood.Application.Catalog.DeleteProduct,
  RhemAliceFood.Application.Catalog.ProductAvailabilityPorts,
  RhemAliceFood.Infrastructure.Catalog.ProductAvailabilityRepository,
  RhemAliceFood.Application.Catalog.ListProductAvailabilities,
  RhemAliceFood.Application.Catalog.GetProductAvailability,
  RhemAliceFood.Application.Catalog.CreateProductAvailability,
  RhemAliceFood.Application.Catalog.UpdateProductAvailability,
  RhemAliceFood.Application.Catalog.DeleteProductAvailability,
  RhemAliceFood.Application.Catalog.MenuPorts,
  RhemAliceFood.Infrastructure.Catalog.MenuRepository,
  RhemAliceFood.Application.Catalog.ListMenus,
  RhemAliceFood.Application.Catalog.GetMenu,
  RhemAliceFood.Application.Catalog.CreateMenu,
  RhemAliceFood.Application.Catalog.UpdateMenu,
  RhemAliceFood.Application.Catalog.DeleteMenu,
  RhemAliceFood.Application.Catalog.MenuEntryPorts,
  RhemAliceFood.Infrastructure.Catalog.MenuEntryRepository,
  RhemAliceFood.Application.Catalog.ListMenuEntries,
  RhemAliceFood.Application.Catalog.GetMenuEntry,
  RhemAliceFood.Application.Catalog.CreateMenuEntry,
  RhemAliceFood.Application.Catalog.UpdateMenuEntry,
  RhemAliceFood.Application.Catalog.DeleteMenuEntry,
  RhemAliceFood.Application.Catalog.PricePorts,
  RhemAliceFood.Infrastructure.Catalog.PriceRepository,
  RhemAliceFood.Application.Catalog.ListPrices,
  RhemAliceFood.Application.Catalog.GetPrice,
  RhemAliceFood.Application.Catalog.CreatePrice,
  RhemAliceFood.Application.Catalog.UpdatePrice,
  RhemAliceFood.Application.Catalog.DeletePrice,
  RhemAliceFood.Application.Catalog.TaxProfilePorts,
  RhemAliceFood.Infrastructure.Catalog.TaxProfileRepository,
  RhemAliceFood.Application.Catalog.ListTaxProfiles,
  RhemAliceFood.Application.Catalog.GetTaxProfile,
  RhemAliceFood.Application.Catalog.CreateTaxProfile,
  RhemAliceFood.Application.Catalog.UpdateTaxProfile,
  RhemAliceFood.Application.Catalog.DeleteTaxProfile,
  RhemAliceFood.Application.Catalog.ProductFiscalPorts,
  RhemAliceFood.Infrastructure.Catalog.ProductFiscalRepository,
  RhemAliceFood.Application.Catalog.ListProductFiscals,
  RhemAliceFood.Application.Catalog.GetProductFiscal,
  RhemAliceFood.Application.Catalog.CreateProductFiscal,
  RhemAliceFood.Application.Catalog.UpdateProductFiscal,
  RhemAliceFood.Application.Catalog.DeleteProductFiscal,
  RhemAliceFood.Application.Catalog.OptionGroupPorts,
  RhemAliceFood.Infrastructure.Catalog.OptionGroupRepository,
  RhemAliceFood.Application.Catalog.ListOptionGroups,
  RhemAliceFood.Application.Catalog.GetOptionGroup,
  RhemAliceFood.Application.Catalog.CreateOptionGroup,
  RhemAliceFood.Application.Catalog.UpdateOptionGroup,
  RhemAliceFood.Application.Catalog.DeleteOptionGroup,
  RhemAliceFood.Application.Catalog.OptionGroupItemPorts,
  RhemAliceFood.Infrastructure.Catalog.OptionGroupItemRepository,
  RhemAliceFood.Application.Catalog.ListOptionGroupItems,
  RhemAliceFood.Application.Catalog.GetOptionGroupItem,
  RhemAliceFood.Application.Catalog.CreateOptionGroupItem,
  RhemAliceFood.Application.Catalog.UpdateOptionGroupItem,
  RhemAliceFood.Application.Catalog.DeleteOptionGroupItem,
  RhemAliceFood.Application.Catalog.ProductOptionGroupPorts,
  RhemAliceFood.Infrastructure.Catalog.ProductOptionGroupRepository,
  RhemAliceFood.Application.Catalog.ListProductOptionGroups,
  RhemAliceFood.Application.Catalog.GetProductOptionGroup,
  RhemAliceFood.Application.Catalog.CreateProductOptionGroup,
  RhemAliceFood.Application.Catalog.UpdateProductOptionGroup,
  RhemAliceFood.Application.Catalog.DeleteProductOptionGroup,
  RhemAliceFood.Application.Catalog.ViewPorts,
  RhemAliceFood.Infrastructure.Catalog.Views,
  RhemAliceFood.Infrastructure.Catalog.ImageStore,
  RhemAliceFood.Application.Catalog.GetCatalogSummary,
  RhemAliceFood.Application.Catalog.GetMenuView,
  RhemAliceFood.Application.Catalog.ListProductImages,
  RhemAliceFood.Application.Catalog.AddProductImage,
  RhemAliceFood.Application.Catalog.GetProductImageContent,
  RhemAliceFood.Application.Catalog.DeleteProductImage;

procedure AddCategoryCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TCategoryUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TCategoryRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddUnitOfMeasureCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TUnitOfMeasureUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TUnitOfMeasureRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddProductCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TProductUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TProductRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddProductAvailabilityCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TProductAvailabilityUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TProductAvailabilityRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddMenuCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TMenuUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TMenuRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddMenuEntryCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TMenuEntryUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TMenuEntryRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddPriceCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TPriceUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TPriceRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddTaxProfileCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TTaxProfileUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TTaxProfileRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddProductFiscalCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TProductFiscalUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TProductFiscalRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddOptionGroupCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TOptionGroupUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TOptionGroupRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddOptionGroupItemCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TOptionGroupItemUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TOptionGroupItemRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddProductOptionGroupCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TProductOptionGroupUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TProductOptionGroupRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

procedure AddViewCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TCatalogViewUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TCatalogViews.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
      TCatalogViewUseCase(Result).UseImages(TFileImageStore.ForDatabase(AContext.Config));
    end);
end;

class function TCatalogModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
begin
  Context := AContext;
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      AddCategoryCase(ARequest, Context, TListCategories);
      AddCategoryCase(ARequest, Context, TGetCategory);
      AddCategoryCase(ARequest, Context, TCreateCategory);
      AddCategoryCase(ARequest, Context, TUpdateCategory);
      AddCategoryCase(ARequest, Context, TDeleteCategory);
      AddUnitOfMeasureCase(ARequest, Context, TListUnitsOfMeasure);
      AddUnitOfMeasureCase(ARequest, Context, TGetUnitOfMeasure);
      AddUnitOfMeasureCase(ARequest, Context, TCreateUnitOfMeasure);
      AddUnitOfMeasureCase(ARequest, Context, TUpdateUnitOfMeasure);
      AddUnitOfMeasureCase(ARequest, Context, TDeleteUnitOfMeasure);
      AddProductCase(ARequest, Context, TListProducts);
      AddProductCase(ARequest, Context, TGetProduct);
      AddProductCase(ARequest, Context, TCreateProduct);
      AddProductCase(ARequest, Context, TUpdateProduct);
      AddProductCase(ARequest, Context, TDeleteProduct);
      AddProductAvailabilityCase(ARequest, Context, TListProductAvailabilities);
      AddProductAvailabilityCase(ARequest, Context, TGetProductAvailability);
      AddProductAvailabilityCase(ARequest, Context, TCreateProductAvailability);
      AddProductAvailabilityCase(ARequest, Context, TUpdateProductAvailability);
      AddProductAvailabilityCase(ARequest, Context, TDeleteProductAvailability);
      AddMenuCase(ARequest, Context, TListMenus);
      AddMenuCase(ARequest, Context, TGetMenu);
      AddMenuCase(ARequest, Context, TCreateMenu);
      AddMenuCase(ARequest, Context, TUpdateMenu);
      AddMenuCase(ARequest, Context, TDeleteMenu);
      AddMenuEntryCase(ARequest, Context, TListMenuEntries);
      AddMenuEntryCase(ARequest, Context, TGetMenuEntry);
      AddMenuEntryCase(ARequest, Context, TCreateMenuEntry);
      AddMenuEntryCase(ARequest, Context, TUpdateMenuEntry);
      AddMenuEntryCase(ARequest, Context, TDeleteMenuEntry);
      AddPriceCase(ARequest, Context, TListPrices);
      AddPriceCase(ARequest, Context, TGetPrice);
      AddPriceCase(ARequest, Context, TCreatePrice);
      AddPriceCase(ARequest, Context, TUpdatePrice);
      AddPriceCase(ARequest, Context, TDeletePrice);
      AddTaxProfileCase(ARequest, Context, TListTaxProfiles);
      AddTaxProfileCase(ARequest, Context, TGetTaxProfile);
      AddTaxProfileCase(ARequest, Context, TCreateTaxProfile);
      AddTaxProfileCase(ARequest, Context, TUpdateTaxProfile);
      AddTaxProfileCase(ARequest, Context, TDeleteTaxProfile);
      AddProductFiscalCase(ARequest, Context, TListProductFiscals);
      AddProductFiscalCase(ARequest, Context, TGetProductFiscal);
      AddProductFiscalCase(ARequest, Context, TCreateProductFiscal);
      AddProductFiscalCase(ARequest, Context, TUpdateProductFiscal);
      AddProductFiscalCase(ARequest, Context, TDeleteProductFiscal);
      AddOptionGroupCase(ARequest, Context, TListOptionGroups);
      AddOptionGroupCase(ARequest, Context, TGetOptionGroup);
      AddOptionGroupCase(ARequest, Context, TCreateOptionGroup);
      AddOptionGroupCase(ARequest, Context, TUpdateOptionGroup);
      AddOptionGroupCase(ARequest, Context, TDeleteOptionGroup);
      AddOptionGroupItemCase(ARequest, Context, TListOptionGroupItems);
      AddOptionGroupItemCase(ARequest, Context, TGetOptionGroupItem);
      AddOptionGroupItemCase(ARequest, Context, TCreateOptionGroupItem);
      AddOptionGroupItemCase(ARequest, Context, TUpdateOptionGroupItem);
      AddOptionGroupItemCase(ARequest, Context, TDeleteOptionGroupItem);
      AddProductOptionGroupCase(ARequest, Context, TListProductOptionGroups);
      AddProductOptionGroupCase(ARequest, Context, TGetProductOptionGroup);
      AddProductOptionGroupCase(ARequest, Context, TCreateProductOptionGroup);
      AddProductOptionGroupCase(ARequest, Context, TUpdateProductOptionGroup);
      AddProductOptionGroupCase(ARequest, Context, TDeleteProductOptionGroup);
      AddViewCase(ARequest, Context, TGetCatalogSummary);
      AddViewCase(ARequest, Context, TGetMenuView);
      AddViewCase(ARequest, Context, TListProductImages);
      AddViewCase(ARequest, Context, TAddProductImage);
      AddViewCase(ARequest, Context, TGetProductImageContent);
      AddViewCase(ARequest, Context, TDeleteProductImage);
    end;
end;

end.
