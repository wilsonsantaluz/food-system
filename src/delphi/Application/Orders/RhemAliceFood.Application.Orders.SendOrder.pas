unit RhemAliceFood.Application.Orders.SendOrder;

// Caso de uso: SendOrder.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TSendOrder = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TOrder;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TSendOrder.Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Item: TOrderItem;
  Pending: TArray<string>;
  SentAt: string;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    Pending := nil;
    for Item in Order.Items do
      if (Item.Kind = 'product') and (Item.Status = isPending) then
        Pending := Pending + [Item.Id];
    SentAt := UtcNowText;
    if FRepository.MarkSent(Order.Id, SentAt) = 0 then
      raise EOrderConflict.Create('nothing_to_send');
    // Fase D: produção criada antes da impressão; a fila de produção não depende da impressora.
    if (FProductionQueue <> nil) and (Length(Pending) > 0) then
      FProductionQueue.OrderSent(ProductionSources(Order, Pending, SentAt), Context.Identity.UserId, '');
    // Fase 6: comanda de produção por setor (só com setor ativo na filial).
    if (FPrintQueue <> nil) and (Length(Pending) > 0) then
      FPrintQueue.OrderSent(Order, Pending, Context.Identity.UserId);
    Result := Finish(Context, Order, 'orders.send');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
