unit RhemAliceFood.Bootstrap.DependencyInjection;

// Composition Root do servidor (ADR-0012), equivalente ao ConfigureServices + Configure do
// ASP.NET Core, sem container: tudo é montado aqui, por construtor.
//
// Lifetimes:
// - Processo (singleton): configuração, log, libsodium, relógio, política de sessão,
//   factories, pipeline, controllers e servidor.
// Cada feature compõe os próprios serviços em Api.<Feature>.Module.
// - Requisição (scoped): serviço de aplicação com seu contexto de persistência (TAppDbContext
//   ou TDbUnitOfWork: conexão própria, transações curtas) e repositórios. As factories
//   são registradas no escopo do Horse (Req.Services.AddFactory) pelo middleware Scope; o
//   serviço só é criado se a rota o resolver e é liberado pelo Horse ao fim da requisição,
//   inclusive quando há exceção. Nada de conexão, sessão ORM ou usuário compartilhado.

interface

uses
  RhemAliceFood.Application.Interfaces.ServerLog, RhemAliceFood.Bootstrap.Settings,
  RhemAliceFood.Api.Server;

type
  TCompositionRoot = class
  public
    // Cria o servidor com pipeline e controllers. O chamador é dono do servidor.
    class function CreateApiServer(const ASettings: TServerSettings; const ALog: IServerLog;
      const ASodiumLibraryPath: string): TRhemAliceFoodApiServer; static;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Identity.AuthenticateSession,
  RhemAliceFood.Application.Identity.SignIn,
  RhemAliceFood.Application.Identity.SignOut,
  RhemAliceFood.Application.Identity.BootstrapAdministrator, RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Security.PinKey, RhemAliceFood.Infrastructure.Backup.LocalBackup,
  RhemAliceFood.Infrastructure.Notification.Mail, RhemAliceFood.Bootstrap.Security,
  RhemAliceFood.Api.Modules, RhemAliceFood.Api.Middlewares, RhemAliceFood.Api.Organization.Module,
  RhemAliceFood.Api.Users.Module, RhemAliceFood.Api.Roles.Module, RhemAliceFood.Api.Catalog.Module, RhemAliceFood.Api.Fiscal.Module,
  RhemAliceFood.Api.Orders.Module, RhemAliceFood.Api.Cash.Module, RhemAliceFood.Api.Customers.Module,
  RhemAliceFood.Api.Printing.Module, RhemAliceFood.Api.Production.Module, RhemAliceFood.Api.Stock.Module,
  RhemAliceFood.Api.Reports.Module, RhemAliceFood.Api.PublicPanel.Module, RhemAliceFood.Api.SelfService.Module,
  RhemAliceFood.Api.Floor.Module, RhemAliceFood.Api.Floor.RoomsController, RhemAliceFood.Api.Floor.DiningTablesController,
  RhemAliceFood.Api.Stock.RegistryModule,
  RhemAliceFood.Api.Stock.SuppliersController,
  RhemAliceFood.Api.Stock.StockWarehousesController,
  RhemAliceFood.Api.Stock.StockPoliciesController,
  RhemAliceFood.Api.Stock.StockConversionsController,
  RhemAliceFood.Api.Stock.StockRecipesController,
  RhemAliceFood.Api.Stock.StockRecipeLinesController,
  RhemAliceFood.Api.Production.RegistryModule,
  RhemAliceFood.Api.Production.ProductionSectorsController,
  RhemAliceFood.Api.Production.SectorCategoriesController,
  RhemAliceFood.Api.Cash.RegistryModule,
  RhemAliceFood.Api.Cash.PaymentMethodsController,
  RhemAliceFood.Api.Orders.RegistryModule,
  RhemAliceFood.Api.Orders.DeliveryZonesController,
  RhemAliceFood.Api.Identity.Controller, RhemAliceFood.Api.Identity.SetupController,
  RhemAliceFood.Api.Organization.Controller, RhemAliceFood.Api.Organization.CompaniesController,
  RhemAliceFood.Api.Organization.EconomicGroupsController,
  RhemAliceFood.Api.Organization.EstablishmentsController, RhemAliceFood.Api.Users.Controller, RhemAliceFood.Api.Roles.Controller,
  RhemAliceFood.Api.Catalog.ViewsController,
  RhemAliceFood.Api.Catalog.CategoriesController,
  RhemAliceFood.Api.Catalog.UnitsOfMeasureController,
  RhemAliceFood.Api.Catalog.ProductsController,
  RhemAliceFood.Api.Catalog.ProductAvailabilitiesController,
  RhemAliceFood.Api.Catalog.MenusController,
  RhemAliceFood.Api.Catalog.MenuEntriesController,
  RhemAliceFood.Api.Catalog.PricesController,
  RhemAliceFood.Api.Catalog.TaxProfilesController,
  RhemAliceFood.Api.Catalog.ProductFiscalsController,
  RhemAliceFood.Api.Catalog.OptionGroupsController,
  RhemAliceFood.Api.Catalog.OptionGroupItemsController,
  RhemAliceFood.Api.Catalog.ProductOptionGroupsController,
  RhemAliceFood.Api.Fiscal.DocumentsController,
  RhemAliceFood.Api.Fiscal.Controller, RhemAliceFood.Api.Orders.Controller, RhemAliceFood.Api.Cash.Controller,
  RhemAliceFood.Api.Customers.Controller, RhemAliceFood.Api.Customers.RegistryController, RhemAliceFood.Api.Printing.Controller,
  RhemAliceFood.Api.Production.Controller, RhemAliceFood.Api.Stock.Controller,
  RhemAliceFood.Api.Reports.Controller, RhemAliceFood.Api.PublicPanel.Controller,
  RhemAliceFood.Api.SelfService.Controller, RhemAliceFood.Api.Operations.DeploymentController,
  RhemAliceFood.Api.Operations.BackupController, RhemAliceFood.Api.Operations.NotificationsController, Horse;

{ TCompositionRoot }

class function TCompositionRoot.CreateApiServer(const ASettings: TServerSettings; const ALog: IServerLog;
  const ASodiumLibraryPath: string): TRhemAliceFoodApiServer;
var
  Identity: TIdentityServiceFactory;
  Context: TModuleContext;
  Modules: TArray<TProc<THorseRequest>>;
  Policy: TApiPolicy;
  Pipeline: TApiPipeline;
begin
  Context.Config := ASettings.Database;
  Context.DataDirectory := ASettings.DataDirectory;
  Context.Log := ALog;
  // Fase 9.9: segredo local (DPAPI) preservado junto ao diretório de dados.
  Context.PinKey := TPinLookupKey.Create(ExtractFileDir(Context.Config.DatabasePath));
  Identity := TIdentityServiceFactory.Create(Context.Config, ASodiumLibraryPath);
  Context.Security := Identity;
  Context.Clock := Identity.Clock;
  Context.Tokens := Identity.Tokens;
  Context.IdleSeconds := Identity.Policy.IdleSeconds;
  Modules := [
    TOrganizationModule.Compose(Context),
    TUsersModule.Compose(Context),
    TRolesModule.Compose(Context),
    TCatalogModule.Compose(Context),
    TStockRegistryModule.Compose(Context),
    TProductionRegistryModule.Compose(Context),
    TCashRegistryModule.Compose(Context),
    TOrdersRegistryModule.Compose(Context),
    TFloorModule.Compose(Context),
    TFiscalModule.Compose(Context),
    TOrdersModule.Compose(Context),
    TCashModule.Compose(Context),
    TCustomersModule.Compose(Context),
    TPrintingModule.Compose(Context),
    TProductionModule.Compose(Context),
    TStockModule.Compose(Context),
    TReportsModule.Compose(Context),
    TPublicPanelModule.Compose(Context),
    TSelfServiceModule.Compose(Context)];
  TabletTransport.AllowHttp := ASettings.TabletAllowHttp;
  // Fase 9.6: diagnóstico de implantação (assistente "Rede e tablets" do Desktop).
  DeploymentSettings.ServiceName := 'RhemAliceFoodServer';
  if ASettings.ServiceMode and (ParamStr(2) <> '') then
    DeploymentSettings.ServiceName := ParamStr(2);
  DeploymentSettings.BindAddress := ASettings.BindAddress;
  DeploymentSettings.Port := ASettings.Port;
  DeploymentSettings.HttpsPort := ASettings.HttpsPort;
  DeploymentSettings.PublicHost := ASettings.PublicHost;
  DeploymentSettings.WebRoot := ASettings.WebRoot;
  DeploymentSettings.DataDirectory := ASettings.DataDirectory;
  DeploymentSettings.ConfigFile := ASettings.ConfigFile;
  DeploymentSettings.CaCertificateFile := ASettings.CaCertificateFile;
  DeploymentSettings.LoopbackOnly := ASettings.IsLoopbackOnly;
  DeploymentSettings.TabletAllowHttp := ASettings.TabletAllowHttp;
  // Backup local: configuração/histórico no diretório de dados e gbak do runtime.
  BackupContext.DataDirectory := ASettings.DataDirectory;
  BackupContext.DatabasePath := Context.Config.DatabasePath;
  BackupContext.ConfigFile := ASettings.ConfigFile;
  BackupContext.FirebirdDirectory := ExtractFileDir(FirebirdClientLibrary);
  TLocalBackup.StartScheduler;
  MailDataDirectory := ASettings.DataDirectory;
  // SMTP interno (oculto): semeia a configuração padrão do .ini/ambiente na primeira execução,
  // para que recuperação de senha e primeiro acesso por e-mail funcionem sem ajuste manual.
  TMailQueue.SeedDefault(ASettings.SmtpHost, ASettings.SmtpPort, ASettings.SmtpSecurity,
    ASettings.SmtpUsername, ASettings.SmtpPassword, ASettings.SmtpFromName,
    ASettings.SmtpFromEmail, ASettings.SmtpNotifyEmail);
  TMailQueue.StartWorker;

  Policy.Port := ASettings.Port;
  Policy.HttpsPort := ASettings.HttpsPort;
  Policy.CaCertificateFile := ASettings.CaCertificateFile;
  Policy.AllowedHosts := ASettings.AllowedHosts;
  Policy.AllowedOrigins := ASettings.AllowedOrigins;
  Policy.WebRoot := ASettings.WebRoot;
  Policy.TrustProxy := ASettings.TrustProxy;
  Policy.EstablishmentName := ASettings.EstablishmentName;
  Policy.InstallationId := ASettings.InstallationId;
  Policy.ServerIp := ASettings.ServerIp;
  Policy.PublicHost := ASettings.PublicHost;
  Pipeline := TApiPipeline.Create(Policy, ALog,
    procedure(const ARequest: THorseRequest)
    var
      Register: TProc<THorseRequest>;
    begin
      // Serviços do escopo da requisição (criados sob demanda, liberados pelo Horse).
      ARequest.Services.AddFactory(TAuthenticateSession,
        function: TObject
        begin
          Result := Identity.CreateAuthenticateSession;
        end);
      ARequest.Services.AddFactory(TSignIn,
        function: TObject
        begin
          Result := Identity.CreateSignIn;
        end);
      ARequest.Services.AddFactory(TSignOut,
        function: TObject
        begin
          Result := Identity.CreateSignOut;
        end);
      ARequest.Services.AddFactory(TBootstrapAdministrator,
        function: TObject
        begin
          Result := Identity.CreateBootstrapAdministrator;
        end);
      for Register in Modules do
        Register(ARequest);
    end);

  Result := TRhemAliceFoodApiServer.Create(ASettings.BindAddress, ASettings.Port, ASettings.HttpsPort, Pipeline, [
    TSessionsController.Create,
    TSetupController.Create,
    TEconomicGroupsController.Create,
    TCompaniesController.Create,
    TEstablishmentsController.Create,
    TUsersController.Create,
    TRolesController.Create,
    TCatalogViewsController.Create,
    TSuppliersController.Create,
    TStockWarehousesController.Create,
    TStockPoliciesController.Create,
    TStockConversionsController.Create,
    TStockRecipesController.Create,
    TStockRecipeLinesController.Create,
    TProductionSectorsController.Create,
    TSectorCategoriesController.Create,
    TPaymentMethodsController.Create,
    TDeliveryZonesController.Create,
    TCategoriesController.Create,
    TUnitsOfMeasureController.Create,
    TProductsController.Create,
    TProductAvailabilitiesController.Create,
    TMenusController.Create,
    TMenuEntriesController.Create,
    TPricesController.Create,
    TTaxProfilesController.Create,
    TProductFiscalsController.Create,
    TOptionGroupsController.Create,
    TOptionGroupItemsController.Create,
    TProductOptionGroupsController.Create,
    TRoomsController.Create,
    TDiningTablesController.Create,
    TCustomerRegistryController.Create,
    TFiscalController.Create,
    TOrdersController.Create,
    TCashController.Create,
    TCustomersController.Create,
    TPrintingController.Create,
    TProductionController.Create,
    TStockController.Create,
    TReportsController.Create,
    TPublicPanelController.Create,
    TFiscalDocumentsController.Create,
    TTableTerminalsController.Create,
    TDeploymentController.Create,
    TBackupController.Create,
    TNotificationsController.Create]);
end;

end.
