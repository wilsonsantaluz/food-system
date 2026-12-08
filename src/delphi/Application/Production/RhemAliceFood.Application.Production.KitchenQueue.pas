unit RhemAliceFood.Application.Production.KitchenQueue;

// Adaptador que liga pedidos a esta feature.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Production,
  RhemAliceFood.Application.Production.Ports;

type
  // Fila chamada por TOrderService na mesma conexão/transação do envio.
  TKitchenProductionQueue = class(TInterfacedObject, IOrderProductionQueue)
  private
    FRepository: IProductionRepository;
  public
    constructor Create(const ARepository: IProductionRepository);
    procedure OrderSent(const AItems: TArray<TProductionSource>; const AUserId, ATerminalId: string);
    procedure ItemCancelled(const AEstablishmentId, AOrderId, AItemId, AUserId, AReason, AAt: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

constructor TKitchenProductionQueue.Create(const ARepository: IProductionRepository);
begin
  inherited Create;
  FRepository := ARepository;
end;

procedure TKitchenProductionQueue.OrderSent(const AItems: TArray<TProductionSource>; const AUserId, ATerminalId: string);
begin
  if Length(AItems) > 0 then
    FRepository.InsertFromSources(AItems, AUserId, ATerminalId);
end;

procedure TKitchenProductionQueue.ItemCancelled(const AEstablishmentId, AOrderId, AItemId, AUserId, AReason,
  AAt: string);
begin
  FRepository.MarkCommercialCancelled(AEstablishmentId, AOrderId, AItemId, AUserId, AReason, AAt);
end;

end.
