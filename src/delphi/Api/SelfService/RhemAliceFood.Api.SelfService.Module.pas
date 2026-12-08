unit RhemAliceFood.Api.SelfService.Module;

// Composição da feature SelfService: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TSelfServiceModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.SelfService.UseCase,
  RhemAliceFood.Application.SelfService.ListTerminals,
  RhemAliceFood.Application.SelfService.AuthorizeDeployment,
  RhemAliceFood.Application.SelfService.AuthorizeBackup,
  RhemAliceFood.Application.SelfService.GetTerminal,
  RhemAliceFood.Application.SelfService.AddTerminal,
  RhemAliceFood.Application.SelfService.UpdateTerminal,
  RhemAliceFood.Application.SelfService.GeneratePairingCode,
  RhemAliceFood.Application.SelfService.RevokeTerminal,
  RhemAliceFood.Application.SelfService.RemoveTerminal,
  RhemAliceFood.Application.SelfService.GenerateTableCode,
  RhemAliceFood.Application.SelfService.PairTerminal,
  RhemAliceFood.Application.SelfService.PairDisplay,
  RhemAliceFood.Application.SelfService.GetCurrentDisplay,
  RhemAliceFood.Application.SelfService.GetDisplayLogo,
  RhemAliceFood.Application.SelfService.IdentifyTabletCustomer,
  RhemAliceFood.Application.SelfService.SkipTabletCustomer,
  RhemAliceFood.Application.SelfService.GetCurrentTerminal,
  RhemAliceFood.Application.SelfService.StartTableSession,
  RhemAliceFood.Application.SelfService.GetTableSession,
  RhemAliceFood.Application.SelfService.GetTabletLogo,
  RhemAliceFood.Application.SelfService.GetTabletMenu,
  RhemAliceFood.Application.SelfService.GetTabletProductOptions,
  RhemAliceFood.Application.SelfService.GetTabletProductImage,
  RhemAliceFood.Application.SelfService.ListTabletRequests,
  RhemAliceFood.Application.SelfService.CreateServiceRequest,
  RhemAliceFood.Application.SelfService.CancelServiceRequest,
  RhemAliceFood.Application.SelfService.ListServiceRequests,
  RhemAliceFood.Application.SelfService.AcknowledgeServiceRequest,
  RhemAliceFood.Application.SelfService.ResolveServiceRequest,
  RhemAliceFood.Application.SelfService.GetTabletSettings,
  RhemAliceFood.Application.SelfService.SaveTabletSettings,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Infrastructure.Context.Database, RhemAliceFood.Application.SelfService.Ports,
  RhemAliceFood.Api.SelfService.Controller, RhemAliceFood.Infrastructure.Repositories.TableTerminals,
  RhemAliceFood.Infrastructure.Repositories.Orders, RhemAliceFood.Infrastructure.Organization.Authorizer,
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory, RhemAliceFood.Infrastructure.Catalog.Views,
  RhemAliceFood.Infrastructure.Catalog.ImageStore, RhemAliceFood.Infrastructure.Security.PinKey;

type
  ITableTerminalServiceFactory = interface
    ['{27A077C0-3C65-5FA0-A034-60258D286EC2}']
    function CreateTableTerminal(const AClass: TTableTerminalUseCaseClass): TTableTerminalUseCase;
  end;

  TTableTerminalServiceFactory = class(TInterfacedObject, ITableTerminalServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: IIdentityFactory;
    FIdleSeconds: Integer;
    FTokens: ITokenGenerator;
    FClock: IClock;
    FPinKey: IPinLookupKey;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
      const AIdleSeconds: Integer; const ATokens: ITokenGenerator; const AClock: IClock;
      const APinKey: IPinLookupKey = nil);
    function CreateTableTerminal(const AClass: TTableTerminalUseCaseClass): TTableTerminalUseCase;
  end;

constructor TTableTerminalServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: IIdentityFactory; const AIdleSeconds: Integer; const ATokens: ITokenGenerator;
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

function TTableTerminalServiceFactory.CreateTableTerminal(const AClass: TTableTerminalUseCaseClass): TTableTerminalUseCase;
var
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  Work := Database;
  Result := AClass.Create(Work, TTableTerminalRepository.Create(Database.Connection),
    TScopeDirectory.Create(Database.Connection),
    TCatalogViews.Create(Database.Connection), TScopedAuthorizer.Create(Database.Connection, FIdleSeconds),
    FSecurity.CreateAuthenticator, FTokens, FClock, TOrderRepository.Create(Database.Connection),
    TFileImageStore.ForDatabase(FConfig), FSecurity.PasswordHasher, FPinKey);
end;

procedure AddTableTerminalCase(const ARequest: THorseRequest; const AFactory: ITableTerminalServiceFactory;
  const AClass: TTableTerminalUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    begin
      Result := AFactory.CreateTableTerminal(AClass);
    end);
end;

class function TSelfServiceModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: ITableTerminalServiceFactory;
begin
  Factory := TTableTerminalServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds,
    AContext.Tokens, AContext.Clock, AContext.PinKey);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      AddTableTerminalCase(ARequest, Factory, TListTerminals);
      AddTableTerminalCase(ARequest, Factory, TAuthorizeDeployment);
      AddTableTerminalCase(ARequest, Factory, TAuthorizeBackup);
      AddTableTerminalCase(ARequest, Factory, TGetTerminal);
      AddTableTerminalCase(ARequest, Factory, TAddTerminal);
      AddTableTerminalCase(ARequest, Factory, TUpdateTerminal);
      AddTableTerminalCase(ARequest, Factory, TGeneratePairingCode);
      AddTableTerminalCase(ARequest, Factory, TRevokeTerminal);
      AddTableTerminalCase(ARequest, Factory, TRemoveTerminal);
      AddTableTerminalCase(ARequest, Factory, TGenerateTableCode);
      AddTableTerminalCase(ARequest, Factory, TPairTerminal);
      AddTableTerminalCase(ARequest, Factory, TPairDisplay);
      AddTableTerminalCase(ARequest, Factory, TGetCurrentDisplay);
      AddTableTerminalCase(ARequest, Factory, TGetDisplayLogo);
      AddTableTerminalCase(ARequest, Factory, TIdentifyTabletCustomer);
      AddTableTerminalCase(ARequest, Factory, TSkipTabletCustomer);
      AddTableTerminalCase(ARequest, Factory, TGetCurrentTerminal);
      AddTableTerminalCase(ARequest, Factory, TStartTableSession);
      AddTableTerminalCase(ARequest, Factory, TGetTableSession);
      AddTableTerminalCase(ARequest, Factory, TGetTabletLogo);
      AddTableTerminalCase(ARequest, Factory, TGetTabletMenu);
      AddTableTerminalCase(ARequest, Factory, TGetTabletProductOptions);
      AddTableTerminalCase(ARequest, Factory, TGetTabletProductImage);
      AddTableTerminalCase(ARequest, Factory, TListTabletRequests);
      AddTableTerminalCase(ARequest, Factory, TCreateServiceRequest);
      AddTableTerminalCase(ARequest, Factory, TCancelServiceRequest);
      AddTableTerminalCase(ARequest, Factory, TListServiceRequests);
      AddTableTerminalCase(ARequest, Factory, TAcknowledgeServiceRequest);
      AddTableTerminalCase(ARequest, Factory, TResolveServiceRequest);
      AddTableTerminalCase(ARequest, Factory, TGetTabletSettings);
      AddTableTerminalCase(ARequest, Factory, TSaveTabletSettings);
    end;
end;

end.
