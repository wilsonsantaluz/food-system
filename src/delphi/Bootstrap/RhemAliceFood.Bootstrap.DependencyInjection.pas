unit RhemAliceFood.Bootstrap.DependencyInjection;

// Composition Root do servidor (ADR-0012), equivalente ao ConfigureServices + Configure do
// ASP.NET Core, sem container: tudo é montado aqui, por construtor.
//
// Lifetimes:
// - Processo (singleton): configuração, log, libsodium, relógio, política de sessão,
//   factories, pipeline, controllers e servidor.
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
  System.SysUtils,
  RhemAliceFood.Application.Interfaces.UnitOfWork,
  RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Application.Services.Organization,
  RhemAliceFood.Application.Services.Access,
  RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Application.Services.Printing,
  RhemAliceFood.Application.Services.FiscalDocuments,
  RhemAliceFood.Infrastructure.Repositories.FiscalDocuments,
  RhemAliceFood.Infrastructure.Fiscal.Simulated,
  RhemAliceFood.Api.Controllers.FiscalDocuments,
  RhemAliceFood.Api.RequestContext,
  RhemAliceFood.Api.Common,
  RhemAliceFood.Infrastructure.Repositories.Printing,
  RhemAliceFood.Api.Controllers.Printing,
  RhemAliceFood.Infrastructure.Context.AppDbContext,
  RhemAliceFood.Infrastructure.Repositories.EconomicGroup,
  RhemAliceFood.Infrastructure.Repositories.Company,
  RhemAliceFood.Infrastructure.Repositories.Establishment,
  RhemAliceFood.Infrastructure.Repositories.Audit,
  RhemAliceFood.Infrastructure.Repositories.Access,
  RhemAliceFood.Infrastructure.Repositories.Records,
  RhemAliceFood.Infrastructure.Security.OrganizationAccess,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Api.Middlewares,
  RhemAliceFood.Api.Controllers.EconomicGroups,
  RhemAliceFood.Api.Controllers.Companies,
  RhemAliceFood.Api.Controllers.Establishments,
  RhemAliceFood.Api.Controllers.Access,
  RhemAliceFood.Api.Controllers.Records,
  RhemAliceFood.Api.Controllers.Sessions, RhemAliceFood.Api.Controllers.Setup,
  RhemAliceFood.Api.Controllers.Fiscal,
  RhemAliceFood.Application.Services.FiscalSettings,
  RhemAliceFood.Infrastructure.Repositories.FiscalSettings,
  RhemAliceFood.Infrastructure.Security.Dpapi, RhemAliceFood.Infrastructure.Security.PinKey,
  RhemAliceFood.Infrastructure.Security.AccountRecovery,
  RhemAliceFood.Infrastructure.Fiscal.Certificate,
  RhemAliceFood.Infrastructure.Fiscal.Acbr,
  RhemAliceFood.Application.Services.Orders,
  RhemAliceFood.Infrastructure.Repositories.Orders,
  RhemAliceFood.Api.Controllers.Orders,
  RhemAliceFood.Application.Services.Production,
  RhemAliceFood.Infrastructure.Repositories.Production,
  RhemAliceFood.Api.Controllers.Production,
  RhemAliceFood.Application.Services.Stock,
  RhemAliceFood.Infrastructure.Repositories.Stock,
  RhemAliceFood.Api.Controllers.Stock,
  RhemAliceFood.Application.Services.Reports,
  RhemAliceFood.Infrastructure.Repositories.Reports,
  RhemAliceFood.Api.Controllers.Reports,
  RhemAliceFood.Application.Services.PublicPanel,
  RhemAliceFood.Infrastructure.Repositories.PublicPanel,
  RhemAliceFood.Api.Controllers.PublicPanel,
  RhemAliceFood.Application.Services.Cash,
  RhemAliceFood.Infrastructure.Repositories.Cash,
  RhemAliceFood.Api.Controllers.Cash,
  RhemAliceFood.Application.Services.Customers,
  RhemAliceFood.Infrastructure.Repositories.Customers,
  RhemAliceFood.Api.Controllers.Customers,
  RhemAliceFood.Application.Services.TableTerminals,
  RhemAliceFood.Infrastructure.Repositories.TableTerminals,
  RhemAliceFood.Api.Controllers.TableTerminals, RhemAliceFood.Api.Controllers.Deployment,
  RhemAliceFood.Api.Controllers.Backup, RhemAliceFood.Infrastructure.Backup.LocalBackup,
  RhemAliceFood.Api.Controllers.Notifications, RhemAliceFood.Infrastructure.Notification.Mail,
  RhemAliceFood.Bootstrap.Security,
  Horse;

type
  // Grupos, empresas e estabelecimentos: Trysil (TAppDbContext) + repositórios por entidade.
  TOrganizationServiceFactory = class(TInterfacedObject, IOrganizationServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FClock: IClock;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AClock: IClock; const AIdleSeconds: Integer);
    function CreateOrganizationService: TOrganizationService;
  end;

  // Usuários, perfis e vínculos (ainda em repositório SQL próprio; migra depois para entidades).
  TAccessServiceFactory = class(TInterfacedObject, IAccessServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FClock: IClock;
    FIdleSeconds: Integer;
    FPinKey: IPinLookupKey;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AClock: IClock; const AIdleSeconds: Integer; const APinKey: IPinLookupKey = nil);
    function CreateAccessService: TAccessService;
  end;

  // Cadastros declarativos (ADR-0008/0011; migram para entidades na próxima etapa).
  TRecordServiceFactory = class(TInterfacedObject, IRecordServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AIdleSeconds: Integer);
    function CreateRecordService: TRecordService;
  end;

  // Parâmetros fiscais (SQL próprio: segredos cifrados em BLOB).
  TFiscalServiceFactory = class(TInterfacedObject, IFiscalServiceFactory, IFiscalDocumentServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FIdleSeconds: Integer;
    FVault: ISecretVault;
    FInspector: ICertificateInspector;
    FProvider: IFiscalProvider;
  public
    // Fase 8: RHEMALICE_FOOD_FISCAL_SIMULATOR=1 troca a SEFAZ pelo simulador (cenários em
    // <dados>\fiscal-simulator.txt); a montagem e a assinatura continuam reais.
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AIdleSeconds: Integer; const ADataDirectory: string);
    function CreateFiscalSettingsService: TFiscalSettingsService;
    function CreateFiscalDocumentService: TFiscalDocumentService;
  end;

  TOrderServiceFactory = class(TInterfacedObject, IOrderServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FIdleSeconds: Integer;
    FClock: IClock;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AIdleSeconds: Integer; const AClock: IClock);
    function CreateOrderService: TOrderService;
  end;

  TCashServiceFactory = class(TInterfacedObject, ICashServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AIdleSeconds: Integer);
    function CreateCashService: TCashService;
  end;

  TProductionServiceFactory = class(TInterfacedObject, IProductionServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AIdleSeconds: Integer);
    function CreateProductionService: TProductionService;
  end;

  TStockServiceFactory = class(TInterfacedObject, IStockServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AIdleSeconds: Integer);
    function CreateStockService: TStockService;
  end;

  // Relatório de vendas: somente leitura, mesma unidade de trabalho curta dos demais serviços.
  TReportsServiceFactory = class(TInterfacedObject, IReportsServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AIdleSeconds: Integer);
    function CreateReportsService: TReportsService;
  end;

  TPublicPanelServiceFactory = class(TInterfacedObject, IPublicPanelServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FIdleSeconds: Integer;
    FTokens: ITokenGenerator;
    FClock: IClock;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AIdleSeconds: Integer; const ATokens: ITokenGenerator; const AClock: IClock);
    function CreateService: TPublicPanelService;
  end;

  TTableTerminalServiceFactory = class(TInterfacedObject, ITableTerminalServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FIdleSeconds: Integer;
    FTokens: ITokenGenerator;
    FClock: IClock;
    FPinKey: IPinLookupKey;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AIdleSeconds: Integer; const ATokens: ITokenGenerator; const AClock: IClock;
      const APinKey: IPinLookupKey = nil);
    function CreateTableTerminalService: TTableTerminalService;
  end;

  TPrintServiceFactory = class(TInterfacedObject, IPrintServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AIdleSeconds: Integer);
    function CreatePrintService: TPrintService;
  end;

  TCustomerServiceFactory = class(TInterfacedObject, ICustomerServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AIdleSeconds: Integer);
    function CreateCustomerService: TCustomerService;
  end;

{ TProductionServiceFactory }

constructor TProductionServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: ISecurityServiceFactory; const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

constructor TPublicPanelServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: ISecurityServiceFactory; const AIdleSeconds: Integer; const ATokens: ITokenGenerator;
  const AClock: IClock);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
  FTokens := ATokens;
  FClock := AClock;
end;

function TPublicPanelServiceFactory.CreateService: TPublicPanelService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TPublicPanelService.Create(Work, TPublicPanelRepository.Create(Database.Connection),
      TRecordRepository.Create(Database.Connection),
      TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), Security, FTokens, FClock);
  except
    Security.Free;
    raise;
  end;
end;

function TProductionServiceFactory.CreateProductionService: TProductionService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TProductionService.Create(Work, TProductionRepository.Create(Database.Connection),
      TRecordRepository.Create(Database.Connection), TScopedAuthorizer.Create(Database.Connection, FIdleSeconds),
      Security);
  except
    Security.Free;
    raise;
  end;
end;

{ TStockServiceFactory }

constructor TStockServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: ISecurityServiceFactory; const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

function TStockServiceFactory.CreateStockService: TStockService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TStockService.Create(Work, TStockRepository.Create(Database.Connection),
      TRecordRepository.Create(Database.Connection),
      TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), Security);
  except
    Security.Free;
    raise;
  end;
end;

{ TReportsServiceFactory }

constructor TReportsServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: ISecurityServiceFactory; const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

function TReportsServiceFactory.CreateReportsService: TReportsService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TReportsService.Create(Work, TSalesReportRepository.Create(Database.Connection),
      TRecordRepository.Create(Database.Connection),
      TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), Security);
  except
    Security.Free;
    raise;
  end;
end;

{ TTableTerminalServiceFactory }

constructor TTableTerminalServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: ISecurityServiceFactory; const AIdleSeconds: Integer; const ATokens: ITokenGenerator;
  const AClock: IClock; const APinKey: IPinLookupKey);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
  FTokens := ATokens;
  FClock := AClock;
  FPinKey := APinKey;
end;

function TTableTerminalServiceFactory.CreateTableTerminalService: TTableTerminalService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TTableTerminalService.Create(Work, TTableTerminalRepository.Create(Database.Connection),
      TRecordRepository.Create(Database.Connection), TScopedAuthorizer.Create(Database.Connection, FIdleSeconds),
      Security, FTokens, FClock, TOrderRepository.Create(Database.Connection),
      TFileImageStore.ForDatabase(FConfig), FSecurity.PasswordHasher, FPinKey);
  except
    Security.Free;
    raise;
  end;
end;

{ TPrintServiceFactory }

constructor TPrintServiceFactory.Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
  const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

function TPrintServiceFactory.CreatePrintService: TPrintService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TPrintService.Create(Work, TPrintRepository.Create(Database.Connection),
      TOrderRepository.Create(Database.Connection), TRecordRepository.Create(Database.Connection),
      TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), Security);
  except
    Security.Free;
    raise;
  end;
end;

{ TCustomerServiceFactory }

constructor TCustomerServiceFactory.Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
  const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

function TCustomerServiceFactory.CreateCustomerService: TCustomerService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TCustomerService.Create(Work, TCustomerRepository.Create(Database.Connection),
      TRecordRepository.Create(Database.Connection), TScopedAuthorizer.Create(Database.Connection, FIdleSeconds),
      Security);
  except
    Security.Free;
    raise;
  end;
end;

{ TCashServiceFactory }

constructor TCashServiceFactory.Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
  const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

function TCashServiceFactory.CreateCashService: TCashService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TCashService.Create(Work, TCashRepository.Create(Database.Connection),
      TRecordRepository.Create(Database.Connection), TScopedAuthorizer.Create(Database.Connection, FIdleSeconds),
      Security);
  except
    Security.Free;
    raise;
  end;
end;

{ TOrderServiceFactory }

constructor TOrderServiceFactory.Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
  const AIdleSeconds: Integer; const AClock: IClock);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
  FClock := AClock;
end;

function TOrderServiceFactory.CreateOrderService: TOrderService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    // Fase 9.4: o envio do tablet autentica o terminal na mesma conexão/transação do pedido.
    Result := TOrderService.Create(Work, TOrderRepository.Create(Database.Connection),
      TRecordRepository.Create(Database.Connection), TScopedAuthorizer.Create(Database.Connection, FIdleSeconds),
      Security, TProductionQueue.Create(TPrintRepository.Create(Database.Connection)),
      TTabletAuthenticator.Create(TTableTerminalRepository.Create(Database.Connection), FClock),
      TKitchenProductionQueue.Create(TProductionRepository.Create(Database.Connection)),
      // ST04: o consumidor de estoque compartilha a MESMA unidade de trabalho e conexão, então a
      // baixa da venda roda dentro da transação do pagamento (rollback do pedido desfaz a baixa).
      TOrderStockConsumer.Create(TStockService.Create(Work,
        TStockRepository.Create(Database.Connection),
        TRecordRepository.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), nil)));
  except
    Security.Free;
    raise;
  end;
end;

{ TFiscalServiceFactory }

constructor TFiscalServiceFactory.Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
  const AIdleSeconds: Integer; const ADataDirectory: string);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
  FVault := TDpapiVault.Create;
  FInspector := TWindowsCertificateInspector.Create;
  FProvider := TAcbrFiscalProvider.Create(ExtractFilePath(ParamStr(0)) + 'fiscal\schemas\NFe');
  if GetEnvironmentVariable('RHEMALICE_FOOD_FISCAL_SIMULATOR') = '1' then
    FProvider := TSimulatedFiscalProvider.Create(FProvider, ADataDirectory);
end;

function TFiscalServiceFactory.CreateFiscalDocumentService: TFiscalDocumentService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TFiscalDocumentService.Create(Work, TFiscalDocumentRepository.Create(Database.Connection),
      TFiscalSettingsRepository.Create(Database.Connection), TOrderRepository.Create(Database.Connection),
      TPrintRepository.Create(Database.Connection), TRecordRepository.Create(Database.Connection),
      TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), Security, FVault, FProvider);
  except
    Security.Free;
    raise;
  end;
end;

function TFiscalServiceFactory.CreateFiscalSettingsService: TFiscalSettingsService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TFiscalSettingsService.Create(Work, TFiscalSettingsRepository.Create(Database.Connection),
      TRecordRepository.Create(Database.Connection), TScopedAuthorizer.Create(Database.Connection, FIdleSeconds),
      Security, FVault, FInspector, FProvider);
  except
    Security.Free;
    raise;
  end;
end;

{ TOrganizationServiceFactory }

constructor TOrganizationServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: ISecurityServiceFactory; const AClock: IClock; const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FClock := AClock;
  FIdleSeconds := AIdleSeconds;
  TAppDbContext.RegisterDatabase(FConfig);
end;

function TOrganizationServiceFactory.CreateOrganizationService: TOrganizationService;
var
  Security: TSecurityService;
  Db: TAppDbContext;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Db := TAppDbContext.Create(FConfig);
    Work := Db;
    Result := TOrganizationService.Create(Work,
      TEconomicGroupRepository.Create(Db),
      TCompanyRepository.Create(Db),
      TEstablishmentRepository.Create(Db),
      TOrganizationAccessService.Create(Db, FClock, FIdleSeconds),
      TAuditRepository.Create(Db),
      Security);
  except
    Security.Free;
    raise;
  end;
end;

{ TAccessServiceFactory }

constructor TAccessServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: ISecurityServiceFactory; const AClock: IClock; const AIdleSeconds: Integer;
  const APinKey: IPinLookupKey = nil);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FClock := AClock;
  FIdleSeconds := AIdleSeconds;
  FPinKey := APinKey;
end;

function TAccessServiceFactory.CreateAccessService: TAccessService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TAccessService.Create(Work, TAccessRepository.Create(Database.Connection),
      TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), Security,
      FSecurity.PasswordHasher, FClock, FPinKey, TAccountRecovery.Create);
  except
    Security.Free;
    raise;
  end;
end;

{ TRecordServiceFactory }

constructor TRecordServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: ISecurityServiceFactory; const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

function TRecordServiceFactory.CreateRecordService: TRecordService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TRecordService.Create(Work, TRecordRepository.Create(Database.Connection),
      TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), Security,
      TFileImageStore.ForDatabase(FConfig));
  except
    Security.Free;
    raise;
  end;
end;

{ TCompositionRoot }

class function TCompositionRoot.CreateApiServer(const ASettings: TServerSettings; const ALog: IServerLog;
  const ASodiumLibraryPath: string): TRhemAliceFoodApiServer;
var
  Config: TDatabaseConfig;
  Identity: TIdentityServiceFactory;
  Security: ISecurityServiceFactory;
  Organization: IOrganizationServiceFactory;
  Access: IAccessServiceFactory;
  Records: IRecordServiceFactory;
  Fiscal: IFiscalServiceFactory;
  FiscalFactory: TFiscalServiceFactory;
  FiscalDocuments: IFiscalDocumentServiceFactory;
  Orders: IOrderServiceFactory;
  Cash: ICashServiceFactory;
  Production: IProductionServiceFactory;
  Stock: IStockServiceFactory;
  Reports: IReportsServiceFactory;
  PublicPanel: IPublicPanelServiceFactory;
  Customers: ICustomerServiceFactory;
  Printing: IPrintServiceFactory;
  Terminals: ITableTerminalServiceFactory;
  PinKey: IPinLookupKey;
  Policy: TApiPolicy;
  Pipeline: TApiPipeline;
begin
  Config := ASettings.Database;
  // Fase 9.9: segredo local (DPAPI) preservado junto ao diretório de dados.
  PinKey := TPinLookupKey.Create(ExtractFileDir(Config.DatabasePath));
  Identity := TIdentityServiceFactory.Create(Config, ASodiumLibraryPath);
  Security := Identity;
  Organization := TOrganizationServiceFactory.Create(Config, Security, Identity.Clock,
    Identity.Policy.IdleSeconds);
  Access := TAccessServiceFactory.Create(Config, Security, Identity.Clock, Identity.Policy.IdleSeconds, PinKey);
  Records := TRecordServiceFactory.Create(Config, Security, Identity.Policy.IdleSeconds);
  FiscalFactory := TFiscalServiceFactory.Create(Config, Security, Identity.Policy.IdleSeconds,
    ASettings.DataDirectory);
  Fiscal := FiscalFactory;
  FiscalDocuments := FiscalFactory;
  // Fase 8: o pagamento que quita o pedido emite a NFC-e (fora da transação do pagamento). Falha
  // fiscal não desfaz o pagamento: a nota fica pendente/contingência e o erro vai para o log.
  OrderPaidHook :=
    procedure(const ARequest: THorseRequest; const AEstablishmentId, AOrderId: string)
    var
      Found: Boolean;
      Context: TApiRequestContext;
    begin
      Context := TApiRequestContext.Current(ARequest);
      try
        TApiScope.Resolve<TFiscalDocumentService>(ARequest).Emit(BearerToken(ARequest), AEstablishmentId, AOrderId,
          True, Context.RequestId, Context.RemoteIp, Found);
      except
        on E: Exception do
          ALog.Error(Format('%s nfce_auto_emit_failed: %s: %s', [Context.RequestId, E.ClassName, E.Message]));
      end;
    end;
  Orders := TOrderServiceFactory.Create(Config, Security, Identity.Policy.IdleSeconds, Identity.Clock);
  Cash := TCashServiceFactory.Create(Config, Security, Identity.Policy.IdleSeconds);
  Production := TProductionServiceFactory.Create(Config, Security, Identity.Policy.IdleSeconds);
  Stock := TStockServiceFactory.Create(Config, Security, Identity.Policy.IdleSeconds);
  Reports := TReportsServiceFactory.Create(Config, Security, Identity.Policy.IdleSeconds);
  PublicPanel := TPublicPanelServiceFactory.Create(Config, Security, Identity.Policy.IdleSeconds,
    Identity.Tokens, Identity.Clock);
  Customers := TCustomerServiceFactory.Create(Config, Security, Identity.Policy.IdleSeconds);
  Printing := TPrintServiceFactory.Create(Config, Security, Identity.Policy.IdleSeconds);
  Terminals := TTableTerminalServiceFactory.Create(Config, Security, Identity.Policy.IdleSeconds, Identity.Tokens,
    Identity.Clock, PinKey);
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
  BackupContext.DatabasePath := Config.DatabasePath;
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
    begin
      // Serviços do escopo da requisição (criados sob demanda, liberados pelo Horse).
      ARequest.Services.AddFactory(TSecurityService,
        function: TObject
        begin
          Result := Security.CreateService;
        end);
      ARequest.Services.AddFactory(TOrganizationService,
        function: TObject
        begin
          Result := Organization.CreateOrganizationService;
        end);
      ARequest.Services.AddFactory(TAccessService,
        function: TObject
        begin
          Result := Access.CreateAccessService;
        end);
      ARequest.Services.AddFactory(TRecordService,
        function: TObject
        begin
          Result := Records.CreateRecordService;
        end);
      ARequest.Services.AddFactory(TFiscalSettingsService,
        function: TObject
        begin
          Result := Fiscal.CreateFiscalSettingsService;
        end);
      ARequest.Services.AddFactory(TOrderService,
        function: TObject
        begin
          Result := Orders.CreateOrderService;
        end);
      ARequest.Services.AddFactory(TCashService,
        function: TObject
        begin
          Result := Cash.CreateCashService;
        end);
      ARequest.Services.AddFactory(TCustomerService,
        function: TObject
        begin
          Result := Customers.CreateCustomerService;
        end);
      ARequest.Services.AddFactory(TFiscalDocumentService,
        function: TObject
        begin
          Result := FiscalDocuments.CreateFiscalDocumentService;
        end);
      ARequest.Services.AddFactory(TPrintService,
        function: TObject
        begin
          Result := Printing.CreatePrintService;
        end);
      ARequest.Services.AddFactory(TTableTerminalService,
        function: TObject
        begin
          Result := Terminals.CreateTableTerminalService;
        end);
      ARequest.Services.AddFactory(TProductionService,
        function: TObject
        begin
          Result := Production.CreateProductionService;
        end);
      ARequest.Services.AddFactory(TStockService,
        function: TObject
        begin
          Result := Stock.CreateStockService;
        end);
      ARequest.Services.AddFactory(TReportsService,
        function: TObject
        begin
          Result := Reports.CreateReportsService;
        end);
      ARequest.Services.AddFactory(TPublicPanelService,
        function: TObject
        begin
          Result := PublicPanel.CreateService;
        end);
    end);

  Result := TRhemAliceFoodApiServer.Create(ASettings.BindAddress, ASettings.Port, ASettings.HttpsPort, Pipeline, [
    TSessionsController.Create,
    TSetupController.Create,
    TEconomicGroupsController.Create,
    TCompaniesController.Create,
    TEstablishmentsController.Create,
    TAccessController.Create,
    TRecordsController.Create,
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
