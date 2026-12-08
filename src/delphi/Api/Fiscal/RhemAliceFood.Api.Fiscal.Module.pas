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
  RhemAliceFood.Application.Fiscal.DocumentUseCase,
  RhemAliceFood.Application.Fiscal.ListFiscalDocuments,
  RhemAliceFood.Application.Fiscal.GetFiscalDocument,
  RhemAliceFood.Application.Fiscal.RetransmitFiscalDocument,
  RhemAliceFood.Application.Fiscal.RetransmitPendingDocuments,
  RhemAliceFood.Application.Fiscal.ConsultFiscalDocument,
  RhemAliceFood.Application.Fiscal.CancelFiscalDocument,
  RhemAliceFood.Application.Fiscal.InvalidateFiscalNumbers,
  RhemAliceFood.Application.Fiscal.ListFiscalInvalidations,
  RhemAliceFood.Application.Fiscal.PrintFiscalDanfe,
  RhemAliceFood.Application.Fiscal.SaveFiscalLogo,
  RhemAliceFood.Application.Fiscal.DeleteFiscalLogo,
  RhemAliceFood.Application.Fiscal.GetCompanyLogo,
  RhemAliceFood.Application.Fiscal.GetEstablishmentLogo,
  RhemAliceFood.Application.Fiscal.SettingsUseCase,
  RhemAliceFood.Application.Fiscal.GetFiscalSettings,
  RhemAliceFood.Application.Fiscal.SaveFiscalSettings,
  RhemAliceFood.Application.Fiscal.SaveFiscalCertificate,
  RhemAliceFood.Application.Fiscal.CheckFiscalService,
  RhemAliceFood.Application.Fiscal.EmitFiscalDocument,
  RhemAliceFood.Application.Interfaces.ServerLog, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Ports, RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Application.Fiscal.SettingsPorts, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Api.Fiscal.Controller, RhemAliceFood.Api.Fiscal.DocumentsController,
  RhemAliceFood.Api.Orders.Controller, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Common,
  RhemAliceFood.Infrastructure.Repositories.FiscalDocuments,
  RhemAliceFood.Infrastructure.Repositories.FiscalSettings, RhemAliceFood.Infrastructure.Repositories.Orders,
  RhemAliceFood.Infrastructure.Repositories.Printing, RhemAliceFood.Infrastructure.Organization.Authorizer,
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory, RhemAliceFood.Infrastructure.Security.Dpapi,
  RhemAliceFood.Infrastructure.Fiscal.Certificate, RhemAliceFood.Infrastructure.Fiscal.Acbr,
  RhemAliceFood.Infrastructure.Fiscal.Simulated;

type
  IFiscalServiceFactory = interface
    ['{5782E754-3658-5451-9E73-12C7773D55AD}']
    function CreateFiscalSettings(const AClass: TFiscalSettingsUseCaseClass): TFiscalSettingsUseCase;
    function CreateFiscalDocument(const AClass: TFiscalDocumentUseCaseClass): TFiscalDocumentUseCase;
  end;

  // Parâmetros fiscais (SQL próprio: segredos cifrados em BLOB).
  TFiscalServiceFactory = class(TInterfacedObject, IFiscalServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: IIdentityFactory;
    FIdleSeconds: Integer;
    FVault: ISecretVault;
    FInspector: ICertificateInspector;
    FProvider: IFiscalProvider;
  public
    // Fase 8: RHEMALICE_FOOD_FISCAL_SIMULATOR=1 troca a SEFAZ pelo simulador (cenários em
    // <dados>\fiscal-simulator.txt); a montagem e a assinatura continuam reais.
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
      const AIdleSeconds: Integer; const ADataDirectory: string);
    function CreateFiscalSettings(const AClass: TFiscalSettingsUseCaseClass): TFiscalSettingsUseCase;
    function CreateFiscalDocument(const AClass: TFiscalDocumentUseCaseClass): TFiscalDocumentUseCase;
  end;

constructor TFiscalServiceFactory.Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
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

function TFiscalServiceFactory.CreateFiscalDocument(const AClass: TFiscalDocumentUseCaseClass): TFiscalDocumentUseCase;
var
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  Work := Database;
  Result := AClass.Create(Work, TFiscalDocumentRepository.Create(Database.Connection),
    TFiscalSettingsRepository.Create(Database.Connection), TOrderRepository.Create(Database.Connection),
    TPrintRepository.Create(Database.Connection), TScopeDirectory.Create(Database.Connection),
    TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), FSecurity.CreateAuthenticator, FVault, FProvider);
end;

function TFiscalServiceFactory.CreateFiscalSettings(const AClass: TFiscalSettingsUseCaseClass): TFiscalSettingsUseCase;
var
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  Work := Database;
  Result := AClass.Create(Work, TFiscalSettingsRepository.Create(Database.Connection),
    TScopeDirectory.Create(Database.Connection), TScopedAuthorizer.Create(Database.Connection, FIdleSeconds),
    FSecurity.CreateAuthenticator, FVault, FInspector, FProvider);
end;

procedure AddFiscalSettingsCase(const ARequest: THorseRequest; const AFactory: IFiscalServiceFactory;
  const AClass: TFiscalSettingsUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    begin
      Result := AFactory.CreateFiscalSettings(AClass);
    end);
end;

procedure AddFiscalDocumentCase(const ARequest: THorseRequest; const AFactory: IFiscalServiceFactory;
  const AClass: TFiscalDocumentUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    begin
      Result := AFactory.CreateFiscalDocument(AClass);
    end);
end;

class function TFiscalModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: TFiscalServiceFactory;
  Settings: IFiscalServiceFactory;
  Documents: IFiscalServiceFactory;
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
        TApiScope.Resolve<TEmitFiscalDocument>(ARequest).Execute(BearerToken(ARequest), AEstablishmentId, AOrderId,
          True, Context.RequestId, Context.RemoteIp, Found);
      except
        on E: Exception do
          Log.Error(Format('%s nfce_auto_emit_failed: %s: %s', [Context.RequestId, E.ClassName, E.Message]));
      end;
    end;
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      AddFiscalSettingsCase(ARequest, Settings, TGetFiscalSettings);
      AddFiscalSettingsCase(ARequest, Settings, TSaveFiscalSettings);
      AddFiscalSettingsCase(ARequest, Settings, TSaveFiscalCertificate);
      AddFiscalSettingsCase(ARequest, Settings, TCheckFiscalService);
      AddFiscalDocumentCase(ARequest, Documents, TEmitFiscalDocument);
      AddFiscalDocumentCase(ARequest, Documents, TListFiscalDocuments);
      AddFiscalDocumentCase(ARequest, Documents, TGetFiscalDocument);
      AddFiscalDocumentCase(ARequest, Documents, TRetransmitFiscalDocument);
      AddFiscalDocumentCase(ARequest, Documents, TRetransmitPendingDocuments);
      AddFiscalDocumentCase(ARequest, Documents, TConsultFiscalDocument);
      AddFiscalDocumentCase(ARequest, Documents, TCancelFiscalDocument);
      AddFiscalDocumentCase(ARequest, Documents, TInvalidateFiscalNumbers);
      AddFiscalDocumentCase(ARequest, Documents, TListFiscalInvalidations);
      AddFiscalDocumentCase(ARequest, Documents, TPrintFiscalDanfe);
      AddFiscalDocumentCase(ARequest, Documents, TSaveFiscalLogo);
      AddFiscalDocumentCase(ARequest, Documents, TDeleteFiscalLogo);
      AddFiscalDocumentCase(ARequest, Documents, TGetCompanyLogo);
      AddFiscalDocumentCase(ARequest, Documents, TGetEstablishmentLogo);
    end;
end;

end.
