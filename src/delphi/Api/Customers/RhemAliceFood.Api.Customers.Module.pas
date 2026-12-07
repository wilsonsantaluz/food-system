unit RhemAliceFood.Api.Customers.Module;

// Composição da feature Customers: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TCustomersModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Interfaces.UnitOfWork, RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Application.Services.Customers, RhemAliceFood.Api.Customers.Controller,
  RhemAliceFood.Infrastructure.Repositories.Customers, RhemAliceFood.Infrastructure.Repositories.Records;

type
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

class function TCustomersModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: ICustomerServiceFactory;
begin
  Factory := TCustomerServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TCustomerService,
        function: TObject
        begin
          Result := Factory.CreateCustomerService;
        end);
    end;
end;

end.
