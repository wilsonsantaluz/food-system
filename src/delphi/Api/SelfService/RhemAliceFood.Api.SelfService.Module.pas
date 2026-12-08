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
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Infrastructure.Context.Database, RhemAliceFood.Application.Services.TableTerminals,
  RhemAliceFood.Api.SelfService.Controller, RhemAliceFood.Infrastructure.Repositories.TableTerminals,
  RhemAliceFood.Infrastructure.Repositories.Orders, RhemAliceFood.Infrastructure.Organization.Authorizer,
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory, RhemAliceFood.Infrastructure.Catalog.Views,
  RhemAliceFood.Infrastructure.Catalog.ImageStore, RhemAliceFood.Infrastructure.Security.PinKey;

type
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
    function CreateTableTerminalService: TTableTerminalService;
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

function TTableTerminalServiceFactory.CreateTableTerminalService: TTableTerminalService;
var
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  Work := Database;
  Result := TTableTerminalService.Create(Work, TTableTerminalRepository.Create(Database.Connection),
    TScopeDirectory.Create(Database.Connection),
    TCatalogViews.Create(Database.Connection), TScopedAuthorizer.Create(Database.Connection, FIdleSeconds),
    FSecurity.CreateAuthenticator, FTokens, FClock, TOrderRepository.Create(Database.Connection),
    TFileImageStore.ForDatabase(FConfig), FSecurity.PasswordHasher, FPinKey);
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
      ARequest.Services.AddFactory(TTableTerminalService,
        function: TObject
        begin
          Result := Factory.CreateTableTerminalService;
        end);
    end;
end;

end.
