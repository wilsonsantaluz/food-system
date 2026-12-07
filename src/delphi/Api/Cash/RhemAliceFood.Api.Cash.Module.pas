unit RhemAliceFood.Api.Cash.Module;

// Composição da feature Cash: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TCashModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Interfaces.UnitOfWork, RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Application.Services.Cash, RhemAliceFood.Api.Cash.Controller,
  RhemAliceFood.Infrastructure.Repositories.Cash, RhemAliceFood.Infrastructure.Repositories.Records;

type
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

class function TCashModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: ICashServiceFactory;
begin
  Factory := TCashServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TCashService,
        function: TObject
        begin
          Result := Factory.CreateCashService;
        end);
    end;
end;

end.
