unit RhemAliceFood.Api.Printing.Module;

// Composição da feature Printing: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TPrintingModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Interfaces.UnitOfWork, RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Application.Services.Printing, RhemAliceFood.Api.Printing.Controller,
  RhemAliceFood.Infrastructure.Repositories.Printing, RhemAliceFood.Infrastructure.Repositories.Orders,
  RhemAliceFood.Infrastructure.Repositories.Records;

type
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

class function TPrintingModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: IPrintServiceFactory;
begin
  Factory := TPrintServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TPrintService,
        function: TObject
        begin
          Result := Factory.CreatePrintService;
        end);
    end;
end;

end.
