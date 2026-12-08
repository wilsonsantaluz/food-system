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
  RhemAliceFood.Application.Orders.UseCase,
  RhemAliceFood.Application.Orders.OpenOrder,
  RhemAliceFood.Application.Orders.ListOrders,
  RhemAliceFood.Application.Orders.UpdateOrderDetails,
  RhemAliceFood.Application.Orders.ChangeOrderStage,
  RhemAliceFood.Application.Orders.GetOrder,
  RhemAliceFood.Application.Orders.GetOrderProductOptions,
  RhemAliceFood.Application.Orders.AddOrderItem,
  RhemAliceFood.Application.Orders.ChangeOrderItemQuantity,
  RhemAliceFood.Application.Orders.GetSalonBoard,
  RhemAliceFood.Application.Orders.GetOrderTimeline,
  RhemAliceFood.Application.Orders.ResolveOrderProductionPending,
  RhemAliceFood.Application.Orders.CancelOrderItem,
  RhemAliceFood.Application.Orders.SendOrder,
  RhemAliceFood.Application.Orders.TransferOrder,
  RhemAliceFood.Application.Orders.CloseOrder,
  RhemAliceFood.Application.Orders.ReopenOrder,
  RhemAliceFood.Application.Orders.PayOrder,
  RhemAliceFood.Application.Orders.SplitOrder,
  RhemAliceFood.Application.Orders.CancelOrder,
  RhemAliceFood.Application.Orders.GetTabletAttendance,
  RhemAliceFood.Application.Orders.SubmitTabletOrder,
  RhemAliceFood.Application.Orders.GetTabletSubmission,
  RhemAliceFood.Application.Stock.UseCase,
  RhemAliceFood.Application.Printing.PrintQueue,
  RhemAliceFood.Application.Production.KitchenQueue,
  RhemAliceFood.Application.Stock.OrderStockConsumer,
  RhemAliceFood.Application.SelfService.TabletAuthentication,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Infrastructure.Core.Database,
  RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports,
  RhemAliceFood.Application.SelfService.Ports,
  RhemAliceFood.Application.Production.Ports,
  RhemAliceFood.Application.Stock.Ports,
  RhemAliceFood.Api.Orders.Controller,
  RhemAliceFood.Infrastructure.Repositories.Orders,
  RhemAliceFood.Infrastructure.Organization.Authorizer,
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory,
  RhemAliceFood.Infrastructure.Catalog.Views,
  RhemAliceFood.Infrastructure.Repositories.Printing,
  RhemAliceFood.Infrastructure.Repositories.TableTerminals,
  RhemAliceFood.Infrastructure.Repositories.Production,
  RhemAliceFood.Infrastructure.Repositories.Stock,
  RhemAliceFood.Application.Orders.DeliveryZonePorts,
  RhemAliceFood.Infrastructure.Orders.DeliveryZoneRepository,
  RhemAliceFood.Application.Orders.ListDeliveryZones,
  RhemAliceFood.Application.Orders.GetDeliveryZone,
  RhemAliceFood.Application.Orders.CreateDeliveryZone,
  RhemAliceFood.Application.Orders.UpdateDeliveryZone,
  RhemAliceFood.Application.Orders.DeleteDeliveryZone;

type
  IOrderServiceFactory = interface
    ['{4CD07C23-5697-535E-BF8E-1B264D0DCA06}']
    function CreateOrder(const AClass: TOrderUseCaseClass): TOrderUseCase;
  end;

  TOrderServiceFactory = class(TInterfacedObject, IOrderServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: IIdentityFactory;
    FIdleSeconds: Integer;
    FClock: IClock;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
      const AIdleSeconds: Integer; const AClock: IClock);
    function CreateOrder(const AClass: TOrderUseCaseClass): TOrderUseCase;
  end;

constructor TOrderServiceFactory.Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
  const AIdleSeconds: Integer; const AClock: IClock);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
  FClock := AClock;
end;

function TOrderServiceFactory.CreateOrder(const AClass: TOrderUseCaseClass): TOrderUseCase;
var
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  Work := Database;
  // Fase 9.4: o envio do tablet autentica o terminal na mesma conexão/transação do pedido.
  Result := AClass.Create(Work, TOrderRepository.Create(Database.Connection),
    TScopeDirectory.Create(Database.Connection),
    TCatalogViews.Create(Database.Connection), TScopedAuthorizer.Create(Database.Connection, FIdleSeconds),
    FSecurity.CreateAuthenticator, TProductionQueue.Create(TPrintRepository.Create(Database.Connection)),
    TTabletAuthenticator.Create(TTableTerminalRepository.Create(Database.Connection), FClock),
    TKitchenProductionQueue.Create(TProductionRepository.Create(Database.Connection)),
    // ST04: o consumidor de estoque compartilha a MESMA unidade de trabalho e conexão, então a
    // baixa da venda roda dentro da transação do pagamento (rollback do pedido desfaz a baixa).
    TOrderStockConsumer.Create(TStockUseCase.Create(Work,
      TStockRepository.Create(Database.Connection),
      TScopeDirectory.Create(Database.Connection),
      TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), nil)));
end;

procedure AddOrderCase(const ARequest: THorseRequest; const AFactory: IOrderServiceFactory;
  const AClass: TOrderUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    begin
      Result := AFactory.CreateOrder(AClass);
    end);
end;

procedure AddDeliveryZoneCase(const ARequest: THorseRequest; const AContext: TModuleContext;
  const AClass: TDeliveryZoneUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    var
      Database: TDbUnitOfWork;
      Work: IUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(AContext.Config);
      Work := Database;
      Result := AClass.Create(Work, TDeliveryZoneRepository.Create(Database.Connection),
        TScopeDirectory.Create(Database.Connection),
        TScopedAuthorizer.Create(Database.Connection, AContext.IdleSeconds), AContext.Security.CreateAuthenticator);
    end);
end;

class function TOrdersModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Context: TModuleContext;
  Factory: IOrderServiceFactory;
begin
  Context := AContext;
  Factory := TOrderServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds, AContext.Clock);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      AddOrderCase(ARequest, Factory, TOpenOrder);
      AddOrderCase(ARequest, Factory, TListOrders);
      AddOrderCase(ARequest, Factory, TUpdateOrderDetails);
      AddOrderCase(ARequest, Factory, TChangeOrderStage);
      AddOrderCase(ARequest, Factory, TGetOrder);
      AddOrderCase(ARequest, Factory, TGetOrderProductOptions);
      AddOrderCase(ARequest, Factory, TAddOrderItem);
      AddOrderCase(ARequest, Factory, TChangeOrderItemQuantity);
      AddOrderCase(ARequest, Factory, TGetSalonBoard);
      AddOrderCase(ARequest, Factory, TGetOrderTimeline);
      AddOrderCase(ARequest, Factory, TResolveOrderProductionPending);
      AddOrderCase(ARequest, Factory, TCancelOrderItem);
      AddOrderCase(ARequest, Factory, TSendOrder);
      AddOrderCase(ARequest, Factory, TTransferOrder);
      AddOrderCase(ARequest, Factory, TCloseOrder);
      AddOrderCase(ARequest, Factory, TReopenOrder);
      AddOrderCase(ARequest, Factory, TPayOrder);
      AddOrderCase(ARequest, Factory, TSplitOrder);
      AddOrderCase(ARequest, Factory, TCancelOrder);
      AddOrderCase(ARequest, Factory, TGetTabletAttendance);
      AddOrderCase(ARequest, Factory, TSubmitTabletOrder);
      AddOrderCase(ARequest, Factory, TGetTabletSubmission);
      AddDeliveryZoneCase(ARequest, Context, TListDeliveryZones);
      AddDeliveryZoneCase(ARequest, Context, TGetDeliveryZone);
      AddDeliveryZoneCase(ARequest, Context, TCreateDeliveryZone);
      AddDeliveryZoneCase(ARequest, Context, TUpdateDeliveryZone);
      AddDeliveryZoneCase(ARequest, Context, TDeleteDeliveryZone);
    end;
end;

end.
