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
  RhemAliceFood.Application.Core.ServerLog, RhemAliceFood.Bootstrap.Settings,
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
  RhemAliceFood.Application.Identity.SignOut, RhemAliceFood.Application.Identity.SessionHandoff,
  RhemAliceFood.Application.Identity.BootstrapAdministrator, RhemAliceFood.Infrastructure.Core.Database,
  RhemAliceFood.Infrastructure.Security.PinKey, RhemAliceFood.Infrastructure.Backup.LocalBackup,
  RhemAliceFood.Infrastructure.Notification.Mail, RhemAliceFood.Bootstrap.Security,
  RhemAliceFood.Api.Modules, RhemAliceFood.Api.Middlewares,
  RhemAliceFood.Api.Operations.SupportController, RhemAliceFood.Infrastructure.Operations.Support,
 
  RhemAliceFood.Bootstrap.Services,
  RhemAliceFood.Api.Floor.Controller, RhemAliceFood.Api.Catalog.Controller,
  RhemAliceFood.Api.Identity.Controller, RhemAliceFood.Api.Identity.SetupController,
  RhemAliceFood.Api.Organization.Controller, RhemAliceFood.Api.Users.Controller, RhemAliceFood.Api.Roles.Controller,
  RhemAliceFood.Api.Fiscal.Controller, RhemAliceFood.Api.Orders.Controller, RhemAliceFood.Api.Financial.Controller,
  RhemAliceFood.Api.Financial.PayablesController,
  RhemAliceFood.Api.Financial.ReceivablesController,
  RhemAliceFood.Api.Financial.ReportsController,
  RhemAliceFood.Api.Orders.CardPaymentsController,
  RhemAliceFood.Api.People.Controller, RhemAliceFood.Api.Printing.Controller,
  RhemAliceFood.Api.Production.Controller, RhemAliceFood.Api.Stock.Controller,
  RhemAliceFood.Api.Dashboard.Controller, RhemAliceFood.Api.Organization.DemoDataController, RhemAliceFood.Api.PublicPanel.Controller,
  RhemAliceFood.Api.SelfService.Controller, RhemAliceFood.Api.Operations.DeploymentController,
  RhemAliceFood.Api.Operations.Module, RhemAliceFood.Api.Operations.BackupController, RhemAliceFood.Api.Operations.NotificationsController, Horse;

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
    TOperationsModule.Compose(Context),
    TServiceRegistry.Compose(Context)];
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
  SupportContext.DataDirectory := ASettings.DataDirectory;
  SupportContext.LogDirectory := ASettings.LogDirectory;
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
      ARequest.Services.AddFactory(TSessionHandoff,
        function: TObject
        begin
          Result := Identity.CreateSessionHandoff;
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
    TCatalogController.Create,
    TFloorController.Create,
    TFiscalController.Create,
    TOrdersController.Create,
    TFinancialController.Create,
    TPayablesController.Create,
    TReceivablesController.Create,
    TFinancialReportsController.Create,
    TCardPaymentsController.Create,
    TPeopleController.Create,
    TPrintingController.Create,
    TProductionController.Create,
    TStockController.Create,
    TDashboardController.Create,
    TDemoDataController.Create,
    TPublicPanelController.Create,
    TTableTerminalsController.Create,
    TDeploymentController.Create,
    TSupportController.Create,
    TBackupController.Create,
    TNotificationsController.Create]);
end;

end.
