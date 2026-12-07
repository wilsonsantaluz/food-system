unit RhemAliceFood.Api.Orders.Module;

// Composição da feature Orders: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TOrdersModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Interfaces.UnitOfWork, RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Application.Services.Orders, RhemAliceFood.Application.Services.Printing,
  RhemAliceFood.Application.Services.TableTerminals, RhemAliceFood.Application.Services.Production,
  RhemAliceFood.Application.Services.Stock, RhemAliceFood.Api.Orders.Controller,
  RhemAliceFood.Infrastructure.Repositories.Orders, RhemAliceFood.Infrastructure.Repositories.Records,
  RhemAliceFood.Infrastructure.Repositories.Printing, RhemAliceFood.Infrastructure.Repositories.TableTerminals,
  RhemAliceFood.Infrastructure.Repositories.Production, RhemAliceFood.Infrastructure.Repositories.Stock;

type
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

class function TOrdersModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: IOrderServiceFactory;
begin
  Factory := TOrderServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds, AContext.Clock);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TOrderService,
        function: TObject
        begin
          Result := Factory.CreateOrderService;
        end);
    end;
end;

end.
