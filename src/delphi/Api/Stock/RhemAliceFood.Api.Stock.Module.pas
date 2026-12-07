unit RhemAliceFood.Api.Stock.Module;

// Composição da feature Stock: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TStockModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Interfaces.UnitOfWork, RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Application.Services.Stock, RhemAliceFood.Api.Stock.Controller,
  RhemAliceFood.Infrastructure.Repositories.Stock, RhemAliceFood.Infrastructure.Repositories.Records;

type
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

class function TStockModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: IStockServiceFactory;
begin
  Factory := TStockServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TStockService,
        function: TObject
        begin
          Result := Factory.CreateStockService;
        end);
    end;
end;

end.
