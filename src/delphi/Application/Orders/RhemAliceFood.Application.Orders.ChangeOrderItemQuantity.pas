unit RhemAliceFood.Application.Orders.ChangeOrderItemQuantity;

// Caso de uso: ChangeOrderItemQuantity.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TChangeOrderItemQuantity = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, AItemId: string; const AQuantity,
      AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TChangeOrderItemQuantity.Execute(const AToken, AEstablishmentId, AId, AItemId: string;
  const AQuantity, AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Item, Child: TOrderItem;
  Index, ChildIndex, I, OldQuantity, ChildQuantity: Integer;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    if (AQuantity < 1) or (AQuantity > 9999) then
      raise EDomainValidation.Create('invalid_field:quantity');
    Index := -1;
    for I := 0 to High(Order.Items) do
      if Order.Items[I].Id = LowerCase(AItemId) then
        Index := I;
    if Index < 0 then
      raise ERecordNotFound.Create('not_found');
    Item := Order.Items[Index];
    if (Item.ParentItemId <> '') or (Item.Kind <> 'product') then
      raise EOrderConflict.Create('item_not_editable');
    if Item.Status = isCancelled then
      raise EOrderConflict.Create('item_already_cancelled');
    if Item.Status <> isPending then
      raise EOrderConflict.Create('item_already_sent');
    OldQuantity := Item.Quantity;
    if OldQuantity <= 0 then
      raise EOrderConflict.Create('item_not_editable');
    // A escolha de complemento é gravada por unidade do produto principal. Preserva-se a
    // identidade do item e dos filhos; a quantidade apenas acompanha a nova quantidade principal.
    for ChildIndex := 0 to High(Order.Items) do
      if (Order.Items[ChildIndex].ParentItemId = Item.Id) and
        (Order.Items[ChildIndex].Status <> isCancelled) then
      begin
        Child := Order.Items[ChildIndex];
        ChildQuantity := (Child.Quantity div OldQuantity) * AQuantity;
        if (ChildQuantity < 1) or (ChildQuantity > 9999) then
          raise EDomainValidation.Create('invalid_field:quantity');
        Child.Quantity := ChildQuantity;
        Child.TotalCents := Child.UnitPriceCents * ChildQuantity;
        Order.Items[ChildIndex] := Child;
        FRepository.UpdateItemQuantity(Order.Id, Child.Id, Child.Quantity, Child.TotalCents);
      end;
    Item.Quantity := AQuantity;
    Item.TotalCents := Item.UnitPriceCents * AQuantity;
    Order.Items[Index] := Item;
    FRepository.UpdateItemQuantity(Order.Id, Item.Id, Item.Quantity, Item.TotalCents);
    Recalculate(Order);
    Result := Finish(Context, Order, 'orders.item.quantity');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
