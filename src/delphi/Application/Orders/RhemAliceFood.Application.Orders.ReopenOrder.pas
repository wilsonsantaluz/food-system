unit RhemAliceFood.Application.Orders.ReopenOrder;

// Caso de uso: ReopenOrder.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TReopenOrder = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TOrder;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TReopenOrder.Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
  const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.reopen', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    if Order.Status <> osClosing then
      raise EOrderConflict.Create('order_not_closing');
    if Length(Order.Payments) > 0 then
      raise EOrderConflict.Create('order_has_payments');
    Order.Status := osOpen;
    Order.ServiceFeeBps := FRepository.ServiceFeeBps(Order.EstablishmentId);
    if Order.Channel <> 'salon' then
      Order.ServiceFeeBps := 0; // taxa de serviço só no salão
    Order.DiscountCents := 0;
    Order.DiscountReason := '';
    Order.ClosedBy := '';
    Order.ClosedAt := '';
    Recalculate(Order);
    Result := Finish(Context, Order, 'orders.reopen');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
