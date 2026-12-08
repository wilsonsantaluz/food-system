unit RhemAliceFood.Application.Orders.CancelOrderItem;

// Caso de uso: CancelOrderItem.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TCancelOrderItem = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, AItemId, AReason, ARequestId, AOrigin: string): TOrder;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TCancelOrderItem.Execute(const AToken, AEstablishmentId, AId, AItemId, AReason, ARequestId,
  AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  I, Index: Integer;
  WasSent: Boolean;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    Index := -1;
    for I := 0 to High(Order.Items) do
      if Order.Items[I].Id = LowerCase(AItemId) then
        Index := I;
    if Index < 0 then
      raise ERecordNotFound.Create('not_found');
    if Order.Items[Index].ParentItemId <> '' then
      raise EOrderConflict.Create('cancel_parent_item');
    if Order.Items[Index].Status = isCancelled then
      raise EOrderConflict.Create('item_already_cancelled');
    // IT-07: item já enviado à produção exige permissão própria e motivo.
    if Order.Items[Index].Status = isSent then
    begin
      if Length(Trim(AReason)) < 3 then
        raise EDomainValidation.Create('required_field:reason');
      FAuthorizer.Demand(Context.Identity, 'orders.cancel_item', Context.Scope, False, ARequestId, AOrigin);
    end;
    if Length(AReason) > 140 then
      raise EDomainValidation.Create('invalid_field:reason');
    WasSent := Order.Items[Index].Status = isSent;
    FRepository.CancelItem(Order.Id, Order.Items[Index].Id, Context.Identity.UserId, Trim(AReason), UtcNowText);
    if WasSent and (FProductionQueue <> nil) then
      FProductionQueue.ItemCancelled(Context.Scope.EstablishmentId, Order.Id, Order.Items[Index].Id,
        Context.Identity.UserId, Trim(AReason), UtcNowText);
    Order.Items[Index].Status := isCancelled;
    for I := 0 to High(Order.Items) do
      if Order.Items[I].ParentItemId = Order.Items[Index].Id then
        Order.Items[I].Status := isCancelled;
    Recalculate(Order);
    Result := Finish(Context, Order, 'orders.item.cancel');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
