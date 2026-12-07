unit RhemAliceFood.Api.Fiscal.Module;

// Composição da feature Fiscal: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TFiscalModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Interfaces.ServerLog,
  RhemAliceFood.Application.Interfaces.UnitOfWork, RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Application.Services.FiscalSettings, RhemAliceFood.Application.Services.FiscalDocuments,
  RhemAliceFood.Api.Fiscal.Controller, RhemAliceFood.Api.Fiscal.DocumentsController,
  RhemAliceFood.Api.Orders.Controller, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Common,
  RhemAliceFood.Infrastructure.Repositories.FiscalDocuments,
  RhemAliceFood.Infrastructure.Repositories.FiscalSettings, RhemAliceFood.Infrastructure.Repositories.Orders,
  RhemAliceFood.Infrastructure.Repositories.Printing, RhemAliceFood.Infrastructure.Repositories.Records,
  RhemAliceFood.Infrastructure.Security.Dpapi, RhemAliceFood.Infrastructure.Fiscal.Certificate,
  RhemAliceFood.Infrastructure.Fiscal.Acbr, RhemAliceFood.Infrastructure.Fiscal.Simulated;

type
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

class function TFiscalModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: TFiscalServiceFactory;
  Settings: IFiscalServiceFactory;
  Documents: IFiscalDocumentServiceFactory;
  Log: IServerLog;
begin
  Factory := TFiscalServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds,
    AContext.DataDirectory);
  Settings := Factory;
  Documents := Factory;
  Log := AContext.Log;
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
          Log.Error(Format('%s nfce_auto_emit_failed: %s: %s', [Context.RequestId, E.ClassName, E.Message]));
      end;
    end;
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TFiscalSettingsService,
        function: TObject
        begin
          Result := Settings.CreateFiscalSettingsService;
        end);
      ARequest.Services.AddFactory(TFiscalDocumentService,
        function: TObject
        begin
          Result := Documents.CreateFiscalDocumentService;
        end);
    end;
end;

end.
