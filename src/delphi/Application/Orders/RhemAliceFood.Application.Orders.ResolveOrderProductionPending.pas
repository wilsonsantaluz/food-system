unit RhemAliceFood.Application.Orders.ResolveOrderProductionPending;

// Caso de uso: ResolveOrderProductionPending.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TResolveOrderProductionPending = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, AProductionItemId, ADecision,
      AReason: string; const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TResolveOrderProductionPending.Execute(const AToken, AEstablishmentId, AId, AProductionItemId,
  ADecision, AReason: string; const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  OrderItemId: string;
  I, Index: Integer;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.cancel_item', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    if (ADecision <> 'cancel') and (ADecision <> 'keep_charge') then
      raise EDomainValidation.Create('invalid_field:decision');
    if Length(Trim(AReason)) < 3 then
      raise EDomainValidation.Create('required_field:reason');
    if Length(AReason) > 140 then
      raise EDomainValidation.Create('invalid_field:reason');
    if not IsCanonicalId(LowerCase(AProductionItemId)) or
      not FRepository.FindProductionPending(Order.Id, LowerCase(AProductionItemId), OrderItemId) then
      raise EOrderConflict.Create('commercial_pending_not_found');
    Index := -1;
    for I := 0 to High(Order.Items) do
      if Order.Items[I].Id = OrderItemId then
      begin
        Index := I;
        Break;
      end;
    if Index < 0 then
      raise ERecordNotFound.Create('not_found');
    if ADecision = 'cancel' then
    begin
      if Order.Status <> osOpen then
        raise EOrderConflict.Create('order_not_open');
      if Order.Items[Index].Status = isCancelled then
        raise EOrderConflict.Create('item_already_cancelled');
      FRepository.CancelItem(Order.Id, Order.Items[Index].Id, Context.Identity.UserId, Trim(AReason), UtcNowText);
      Order.Items[Index].Status := isCancelled;
      for I := 0 to High(Order.Items) do
        if Order.Items[I].ParentItemId = Order.Items[Index].Id then
          Order.Items[I].Status := isCancelled;
    end;
    FRepository.ResolveProductionPending(Order.Id, OrderItemId, LowerCase(AProductionItemId), ADecision,
      Context.Identity.UserId, Trim(AReason), UtcNowText);
    Recalculate(Order);
    Result := Finish(Context, Order, 'orders.production.regularize');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
