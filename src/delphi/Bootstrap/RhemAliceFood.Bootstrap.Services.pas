unit RhemAliceFood.Bootstrap.Services;

// Composição dos serviços de aplicação dos contextos migrados (ADR-0028). Uma factory por
// serviço, não por operação. Cada serviço nasce por requisição com o próprio TAppDbContext
// (conexão, transação e entidades), e o Horse o libera ao fim da requisição.
// Contextos ainda não migrados continuam em Api.<Feature>.Module.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TServiceRegistry = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.People.CustomerService, RhemAliceFood.Application.People.SupplierService,
  RhemAliceFood.Application.People.ReceiveCustomerPayment, RhemAliceFood.Application.Financial.Services,
  RhemAliceFood.Application.Dashboard.Services, RhemAliceFood.Application.Floor.Services,
  RhemAliceFood.Infrastructure.Core.AppDbContext, RhemAliceFood.Infrastructure.Organization.ScopeDirectory,
  RhemAliceFood.Infrastructure.Organization.Authorizer, RhemAliceFood.Infrastructure.Orders.Repository,
  RhemAliceFood.Infrastructure.People.Repositories, RhemAliceFood.Infrastructure.People.CustomerLedger,
  RhemAliceFood.Infrastructure.Financial.Repositories, RhemAliceFood.Infrastructure.Financial.CashRepository,
  RhemAliceFood.Infrastructure.Dashboard.SalesReportRepository, RhemAliceFood.Infrastructure.Floor.Repositories,
  RhemAliceFood.Application.Catalog.Services, RhemAliceFood.Infrastructure.Catalog.Repositories,
  RhemAliceFood.Infrastructure.Catalog.Views, RhemAliceFood.Infrastructure.Catalog.ImageStore,
  RhemAliceFood.Application.Stock.Services, RhemAliceFood.Infrastructure.Stock.Repositories,
  RhemAliceFood.Infrastructure.Stock.Repository, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Application.Core.ServerLog, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Application.Fiscal.DocumentPorts, RhemAliceFood.Application.Fiscal.Services,
  RhemAliceFood.Infrastructure.Fiscal.DocumentRepository, RhemAliceFood.Infrastructure.Fiscal.SettingsRepository,
  RhemAliceFood.Infrastructure.Fiscal.Certificate, RhemAliceFood.Infrastructure.Fiscal.Acbr,
  RhemAliceFood.Infrastructure.Fiscal.Simulated, RhemAliceFood.Infrastructure.Security.Dpapi,
  RhemAliceFood.Infrastructure.Printing.Repository, RhemAliceFood.Api.Orders.Controller,
  RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Application.SelfService.Services,
  RhemAliceFood.Infrastructure.SelfService.TerminalRepository, RhemAliceFood.Application.Production.Services,
  RhemAliceFood.Infrastructure.Production.Repositories, RhemAliceFood.Infrastructure.Production.Repository,
  RhemAliceFood.Application.Orders.Services, RhemAliceFood.Infrastructure.Orders.Repositories,
  RhemAliceFood.Application.Printing.PrintQueue, RhemAliceFood.Application.Production.KitchenQueue,
  RhemAliceFood.Application.SelfService.TabletAuthentication, RhemAliceFood.Application.Printing.Services,
  RhemAliceFood.Application.PublicPanel.Services, RhemAliceFood.Infrastructure.PublicPanel.Repository,
  RhemAliceFood.Application.Users.Services, RhemAliceFood.Application.Roles.Services,
  RhemAliceFood.Application.Organization.Services, RhemAliceFood.Infrastructure.Users.Repository,
  RhemAliceFood.Infrastructure.Roles.Repository, RhemAliceFood.Infrastructure.Security.AccountRecovery,
  RhemAliceFood.Infrastructure.Security.Random,
  RhemAliceFood.Infrastructure.Organization.CompanyRepository,
  RhemAliceFood.Infrastructure.Organization.EconomicGroupRepository,
  RhemAliceFood.Infrastructure.Organization.EstablishmentRepository,
  RhemAliceFood.Infrastructure.Organization.Access, RhemAliceFood.Infrastructure.Audit.Log;

type
  // Dependências comuns de um serviço no escopo empresa/filial, todas sobre o mesmo contexto.
  TScopedDeps = record
    Db: TAppDbContext;
    Work: IUnitOfWork;
    Directory: IScopeDirectory;
    Authorizer: IAuthorizer;
    Sessions: ISessionAuthenticator;
    class function Create(const AContext: TModuleContext): TScopedDeps; static;
  end;

  // Caixa e formas de pagamento vistos pelo recebimento do fiado (repositório de pedidos).
  TCustomerCashDeskAdapter = class(TInterfacedObject, ICustomerCashDesk)
  private
    FOrders: IOrderRepository;
  public
    constructor Create(const AOrders: IOrderRepository);
    function LockOpenSession(const AEstablishmentId, AUserId: string): string;
    function FindMethod(const ACompanyId, AId: string; out AMethod: TReceiptMethod): Boolean;
  end;

class function TScopedDeps.Create(const AContext: TModuleContext): TScopedDeps;
begin
  Result.Db := TAppDbContext.Create(AContext.Config);
  Result.Work := Result.Db;
  Result.Directory := TScopeDirectory.Create(Result.Db.Connection);
  Result.Authorizer := TScopedAuthorizer.Create(Result.Db.Connection, AContext.IdleSeconds);
  Result.Sessions := AContext.Security.CreateAuthenticator;
end;

constructor TCustomerCashDeskAdapter.Create(const AOrders: IOrderRepository);
begin
  inherited Create;
  FOrders := AOrders;
end;

function TCustomerCashDeskAdapter.LockOpenSession(const AEstablishmentId, AUserId: string): string;
begin
  Result := FOrders.LockOpenCashSession(AEstablishmentId, AUserId);
end;

function TCustomerCashDeskAdapter.FindMethod(const ACompanyId, AId: string; out AMethod: TReceiptMethod): Boolean;
var
  Info: TPaymentMethodInfo;
begin
  Result := FOrders.FindPaymentMethod(ACompanyId, AId, Info);
  AMethod := Default(TReceiptMethod);
  if not Result then
    Exit;
  AMethod.Id := Info.Id;
  AMethod.Active := Info.Active;
  AMethod.RequiresReference := Info.RequiresReference;
  AMethod.OnAccount := Info.OnAccount;
end;

type
  TServiceBuilder = reference to function(const ADeps: TScopedDeps): TObject;

// Factory no escopo da requisição: cada serviço recebe o próprio contexto de persistência.
procedure AddService(const ARequest: THorseRequest; const AContext: TModuleContext; const AClass: TClass;
  const ABuild: TServiceBuilder);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    begin
      Result := ABuild(TScopedDeps.Create(AContext));
    end);
end;

// Catálogo: cadastros e leituras/imagens.
procedure AddCatalog(const ARequest: THorseRequest; const AContext: TModuleContext);
begin
  AddService(ARequest, AContext, TCategoryService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TCategoryService.Create(D.Work, TCategoryRepository.Create(D.Db), D.Directory, D.Authorizer,
        D.Sessions);
    end);
  AddService(ARequest, AContext, TUnitOfMeasureService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TUnitOfMeasureService.Create(D.Work, TUnitOfMeasureRepository.Create(D.Db), D.Directory,
        D.Authorizer, D.Sessions);
    end);
  AddService(ARequest, AContext, TProductService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TProductService.Create(D.Work, TProductRepository.Create(D.Db), D.Directory, D.Authorizer,
        D.Sessions);
    end);
  AddService(ARequest, AContext, TMenuService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TMenuService.Create(D.Work, TMenuRepository.Create(D.Db), D.Directory, D.Authorizer, D.Sessions);
    end);
  AddService(ARequest, AContext, TMenuEntryService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TMenuEntryService.Create(D.Work, TMenuEntryRepository.Create(D.Db), D.Directory, D.Authorizer,
        D.Sessions);
    end);
  AddService(ARequest, AContext, TOptionGroupService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TOptionGroupService.Create(D.Work, TOptionGroupRepository.Create(D.Db), D.Directory, D.Authorizer,
        D.Sessions);
    end);
  AddService(ARequest, AContext, TOptionGroupItemService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TOptionGroupItemService.Create(D.Work, TOptionGroupItemRepository.Create(D.Db), D.Directory,
        D.Authorizer, D.Sessions);
    end);
  AddService(ARequest, AContext, TPriceService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TPriceService.Create(D.Work, TPriceRepository.Create(D.Db), D.Directory, D.Authorizer, D.Sessions);
    end);
  AddService(ARequest, AContext, TProductAvailabilityService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TProductAvailabilityService.Create(D.Work, TProductAvailabilityRepository.Create(D.Db), D.Directory,
        D.Authorizer, D.Sessions);
    end);
  AddService(ARequest, AContext, TProductFiscalService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TProductFiscalService.Create(D.Work, TProductFiscalRepository.Create(D.Db), D.Directory,
        D.Authorizer, D.Sessions);
    end);
  AddService(ARequest, AContext, TProductOptionGroupService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TProductOptionGroupService.Create(D.Work, TProductOptionGroupRepository.Create(D.Db), D.Directory,
        D.Authorizer, D.Sessions);
    end);
  AddService(ARequest, AContext, TTaxProfileService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TTaxProfileService.Create(D.Work, TTaxProfileRepository.Create(D.Db), D.Directory, D.Authorizer,
        D.Sessions);
    end);
  AddService(ARequest, AContext, TCatalogService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TCatalogService.Create(D.Work, TCatalogViews.Create(D.Db.Connection),
        TFileImageStore.ForDatabase(AContext.Config), D.Directory, D.Authorizer, D.Sessions);
    end);
end;

// Estoque: cadastros e razão.
procedure AddStock(const ARequest: THorseRequest; const AContext: TModuleContext);
begin
  AddService(ARequest, AContext, TStockWarehouseService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TStockWarehouseService.Create(D.Work, TStockWarehouseRepository.Create(D.Db), D.Directory,
        D.Authorizer, D.Sessions);
    end);
  AddService(ARequest, AContext, TStockPolicyService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TStockPolicyService.Create(D.Work, TStockPolicyRepository.Create(D.Db), D.Directory, D.Authorizer,
        D.Sessions);
    end);
  AddService(ARequest, AContext, TStockConversionService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TStockConversionService.Create(D.Work, TStockConversionRepository.Create(D.Db), D.Directory,
        D.Authorizer, D.Sessions);
    end);
  AddService(ARequest, AContext, TStockRecipeService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TStockRecipeService.Create(D.Work, TStockRecipeRepository.Create(D.Db), D.Directory, D.Authorizer,
        D.Sessions);
    end);
  AddService(ARequest, AContext, TStockRecipeLineService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TStockRecipeLineService.Create(D.Work, TStockRecipeLineRepository.Create(D.Db), D.Directory,
        D.Authorizer, D.Sessions);
    end);
  AddService(ARequest, AContext, TStockService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TStockService.Create(D.Work, TStockRepository.Create(D.Db.Connection), D.Directory, D.Authorizer,
        D.Sessions);
    end);
end;

// Fiscal: cofre, inspetor de certificado e provedor SEFAZ são do processo; o resto é por requisição.
type
  TFiscalShared = record
    Vault: ISecretVault;
    Inspector: ICertificateInspector;
    Provider: IFiscalProvider;
    // RHEMALICE_FOOD_FISCAL_SIMULATOR=1 troca a SEFAZ pelo simulador (cenários em
    // <dados>\fiscal-simulator.txt); a montagem e a assinatura continuam reais.
    class function Create(const AContext: TModuleContext): TFiscalShared; static;
  end;

class function TFiscalShared.Create(const AContext: TModuleContext): TFiscalShared;
begin
  Result.Vault := TDpapiVault.Create;
  Result.Inspector := TWindowsCertificateInspector.Create;
  Result.Provider := TAcbrFiscalProvider.Create(ExtractFilePath(ParamStr(0)) + 'fiscal\schemas\NFe');
  if GetEnvironmentVariable('RHEMALICE_FOOD_FISCAL_SIMULATOR') = '1' then
    Result.Provider := TSimulatedFiscalProvider.Create(Result.Provider, AContext.DataDirectory);
end;

procedure AddFiscal(const ARequest: THorseRequest; const AContext: TModuleContext; const AShared: TFiscalShared);
begin
  AddService(ARequest, AContext, TFiscalSettingsService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TFiscalSettingsService.Create(D.Work, TFiscalSettingsRepository.Create(D.Db.Connection), D.Directory,
        D.Authorizer, D.Sessions, AShared.Vault, AShared.Inspector, AShared.Provider);
    end);
  AddService(ARequest, AContext, TFiscalDocumentService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TFiscalDocumentService.Create(D.Work, TFiscalDocumentRepository.Create(D.Db.Connection),
        TFiscalSettingsRepository.Create(D.Db.Connection), TOrderRepository.Create(D.Db.Connection),
        TPrintRepository.Create(D.Db.Connection), D.Directory, D.Authorizer, D.Sessions, AShared.Vault,
        AShared.Provider);
    end);
end;

// Fase 8: o pagamento que quita o pedido emite a NFC-e (fora da transação do pagamento). Falha
// fiscal não desfaz o pagamento: a nota fica pendente/contingência e o erro vai para o log.
procedure HookFiscalEmission(const ALog: IServerLog);
begin
  OrderPaidHook :=
    procedure(const ARequest: THorseRequest; const AEstablishmentId, AOrderId: string)
    var
      Found: Boolean;
      Caller: TCaller;
    begin
      Caller := RequestCaller(ARequest);
      try
        TApiScope.Resolve<TFiscalDocumentService>(ARequest).Emit(Caller, AEstablishmentId, AOrderId, True, Found);
      except
        on E: Exception do
          ALog.Error(Format('%s nfce_auto_emit_failed: %s: %s', [Caller.RequestId, E.ClassName, E.Message]));
      end;
    end;
end;

// Autoatendimento: terminais, tablets da mesa, painéis e chamados.
procedure AddSelfService(const ARequest: THorseRequest; const AContext: TModuleContext);
begin
  AddService(ARequest, AContext, TSelfServiceService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TSelfServiceService.Create(D.Work, TTableTerminalRepository.Create(D.Db.Connection), D.Directory,
        TCatalogViews.Create(D.Db.Connection), D.Authorizer, D.Sessions, AContext.Tokens, AContext.Clock,
        TOrderRepository.Create(D.Db.Connection), TFileImageStore.ForDatabase(AContext.Config),
        AContext.Security.PasswordHasher, AContext.PinKey);
    end);
end;

// Produção: cadastros e o KDS.
procedure AddProduction(const ARequest: THorseRequest; const AContext: TModuleContext);
begin
  AddService(ARequest, AContext, TProductionSectorService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TProductionSectorService.Create(D.Work, TProductionSectorRepository.Create(D.Db), D.Directory,
        D.Authorizer, D.Sessions);
    end);
  AddService(ARequest, AContext, TSectorCategoryService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TSectorCategoryService.Create(D.Work, TSectorCategoryRepository.Create(D.Db), D.Directory,
        D.Authorizer, D.Sessions);
    end);
  AddService(ARequest, AContext, TProductionService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TProductionService.Create(D.Work, TProductionRepository.Create(D.Db.Connection), D.Directory,
        D.Authorizer, D.Sessions);
    end);
end;

// Vendas: comanda e zonas de entrega. A fila de impressão, a cozinha, o tablet e a baixa de
// estoque compartilham o MESMO contexto: a baixa da venda roda na transação do pagamento.
procedure AddOrders(const ARequest: THorseRequest; const AContext: TModuleContext);
begin
  AddService(ARequest, AContext, TDeliveryZoneService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TDeliveryZoneService.Create(D.Work, TDeliveryZoneRepository.Create(D.Db), D.Directory,
        D.Authorizer, D.Sessions);
    end);
  AddService(ARequest, AContext, TOrderService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TOrderService.Create(D.Work, TOrderRepository.Create(D.Db.Connection), D.Directory,
        TCatalogViews.Create(D.Db.Connection), D.Authorizer, D.Sessions,
        TProductionQueue.Create(TPrintRepository.Create(D.Db.Connection)),
        TTabletAuthenticator.Create(TTableTerminalRepository.Create(D.Db.Connection), AContext.Clock),
        TKitchenProductionQueue.Create(TProductionRepository.Create(D.Db.Connection)),
        TOrderStockConsumer.Create(TStockService.Create(D.Work, TStockRepository.Create(D.Db.Connection),
          D.Directory, D.Authorizer, nil)));
    end);
end;

// Transversais: impressão e painel público.
procedure AddPrintingAndPanel(const ARequest: THorseRequest; const AContext: TModuleContext);
begin
  AddService(ARequest, AContext, TPrintService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TPrintService.Create(D.Work, TPrintRepository.Create(D.Db.Connection),
        TOrderRepository.Create(D.Db.Connection), D.Directory, D.Authorizer, D.Sessions);
    end);
  AddService(ARequest, AContext, TPublicPanelService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TPublicPanelService.Create(D.Work, TPublicPanelRepository.Create(D.Db.Connection), D.Directory,
        D.Authorizer, D.Sessions, AContext.Tokens, AContext.Clock);
    end);
end;

// Administração: organização, usuários e perfis (gestão de acesso).
procedure AddAdministration(const ARequest: THorseRequest; const AContext: TModuleContext);
begin
  AddService(ARequest, AContext, TOrganizationService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TOrganizationService.Create(D.Work, TEconomicGroupRepository.Create(D.Db),
        TCompanyRepository.Create(D.Db), TEstablishmentRepository.Create(D.Db),
        TOrganizationAccessService.Create(D.Db, AContext.Clock, AContext.IdleSeconds), TAuditRepository.Create(D.Db),
        D.Sessions);
    end);
  AddService(ARequest, AContext, TUserService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TUserService.Create(D.Work, TUserRepository.Create(D.Db.Connection), D.Authorizer, D.Sessions,
        AContext.Security.PasswordHasher, AContext.Clock, TSystemSecureRandom.Create, TAccountRecovery.Create,
        AContext.PinKey);
    end);
  AddService(ARequest, AContext, TRoleService,
    function(const D: TScopedDeps): TObject
    begin
      Result := TRoleService.Create(D.Work, TRoleRepository.Create(D.Db.Connection), D.Authorizer, D.Sessions);
    end);
end;

class function TServiceRegistry.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
  Fiscal: TFiscalShared;
begin
  Context := AContext;
  TAppDbContext.RegisterDatabase(Context.Config);
  Fiscal := TFiscalShared.Create(Context);
  HookFiscalEmission(Context.Log);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      // Pessoas
      ARequest.Services.AddFactory(TCustomerService,
        function: TObject
        var
          Deps: TScopedDeps;
        begin
          Deps := TScopedDeps.Create(Context);
          Result := TCustomerService.Create(Deps.Work, TCustomerRepository.Create(Deps.Db),
            TCustomerAddressRepository.Create(Deps.Db), TCustomerLedger.Create(Deps.Db), Deps.Directory,
            Deps.Authorizer, Deps.Sessions);
        end);
      ARequest.Services.AddFactory(TSupplierService,
        function: TObject
        var
          Deps: TScopedDeps;
        begin
          Deps := TScopedDeps.Create(Context);
          Result := TSupplierService.Create(Deps.Work, TSupplierRepository.Create(Deps.Db), Deps.Directory,
            Deps.Authorizer, Deps.Sessions);
        end);
      ARequest.Services.AddFactory(TReceiveCustomerPayment,
        function: TObject
        var
          Deps: TScopedDeps;
        begin
          Deps := TScopedDeps.Create(Context);
          Result := TReceiveCustomerPayment.Create(Deps.Work, TCustomerLedger.Create(Deps.Db),
            TCustomerCashDeskAdapter.Create(TOrderRepository.Create(Deps.Db.Connection)), Deps.Directory,
            Deps.Authorizer, Deps.Sessions);
        end);
      // Financeiro
      ARequest.Services.AddFactory(TPaymentMethodService,
        function: TObject
        var
          Deps: TScopedDeps;
        begin
          Deps := TScopedDeps.Create(Context);
          Result := TPaymentMethodService.Create(Deps.Work, TPaymentMethodRepository.Create(Deps.Db), Deps.Directory,
            Deps.Authorizer, Deps.Sessions);
        end);
      ARequest.Services.AddFactory(TCashService,
        function: TObject
        var
          Deps: TScopedDeps;
        begin
          Deps := TScopedDeps.Create(Context);
          Result := TCashService.Create(Deps.Work, TCashRepository.Create(Deps.Db), Deps.Directory, Deps.Authorizer,
            Deps.Sessions);
        end);
      // Painel
      ARequest.Services.AddFactory(TDashboardService,
        function: TObject
        var
          Deps: TScopedDeps;
        begin
          Deps := TScopedDeps.Create(Context);
          Result := TDashboardService.Create(Deps.Work, TSalesReportRepository.Create(Deps.Db), Deps.Directory,
            Deps.Authorizer, Deps.Sessions);
        end);
      AddCatalog(ARequest, Context);
      AddStock(ARequest, Context);
      AddFiscal(ARequest, Context, Fiscal);
      AddSelfService(ARequest, Context);
      AddProduction(ARequest, Context);
      AddOrders(ARequest, Context);
      AddPrintingAndPanel(ARequest, Context);
      AddAdministration(ARequest, Context);
      // Salão
      ARequest.Services.AddFactory(TRoomService,
        function: TObject
        var
          Deps: TScopedDeps;
        begin
          Deps := TScopedDeps.Create(Context);
          Result := TRoomService.Create(Deps.Work, TRoomRepository.Create(Deps.Db), Deps.Directory, Deps.Authorizer,
            Deps.Sessions);
        end);
      ARequest.Services.AddFactory(TDiningTableService,
        function: TObject
        var
          Deps: TScopedDeps;
        begin
          Deps := TScopedDeps.Create(Context);
          Result := TDiningTableService.Create(Deps.Work, TDiningTableRepository.Create(Deps.Db), Deps.Directory,
            Deps.Authorizer, Deps.Sessions);
        end);
    end;
end;

end.
