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
  RhemAliceFood.Application.Interfaces.UnitOfWork, RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Application.Services.TableTerminals, RhemAliceFood.Api.SelfService.Controller,
  RhemAliceFood.Infrastructure.Repositories.TableTerminals, RhemAliceFood.Infrastructure.Repositories.Orders,
  RhemAliceFood.Infrastructure.Repositories.Records, RhemAliceFood.Infrastructure.Security.PinKey,
  RhemAliceFood.Application.Services.Records;

type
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
