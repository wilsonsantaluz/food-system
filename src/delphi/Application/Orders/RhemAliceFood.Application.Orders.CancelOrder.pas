unit RhemAliceFood.Application.Orders.CancelOrder;

// Caso de uso: CancelOrder.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TCancelOrder = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, AReason: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TOrder;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TCancelOrder.Execute(const AToken, AEstablishmentId, AId, AReason: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Item: TOrderItem;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    if not (Order.Status in [osOpen, osClosing]) then
      raise EOrderConflict.Create('order_not_open');
    if Length(Order.Payments) > 0 then
      raise EOrderConflict.Create('order_has_payments');
    for Item in Order.Items do
      if Item.Status <> isCancelled then
        raise EOrderConflict.Create('order_has_items');
    if (Length(Trim(AReason)) < 3) or (Length(AReason) > 140) then
      raise EDomainValidation.Create('required_field:reason');
    Order.Status := osCancelled;
    Order.CancelReason := Trim(AReason);
    Order.ClosedBy := Context.Identity.UserId;
    Order.ClosedAt := UtcNowText;
    Result := Finish(Context, Order, 'orders.cancel');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
