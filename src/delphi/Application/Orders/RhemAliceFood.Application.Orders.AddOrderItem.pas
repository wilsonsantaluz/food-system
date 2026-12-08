unit RhemAliceFood.Application.Orders.AddOrderItem;

// Caso de uso: AddOrderItem.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TAddOrderItem = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, AProductId: string; const AQuantity: Integer;
      const ANote, ARequestId, AOrigin: string; const AOptions: TArray<TOptionSelection> = nil): TOrder;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TAddOrderItem.Execute(const AToken, AEstablishmentId, AId, AProductId: string; const AQuantity: Integer;
  const ANote, ARequestId, AOrigin: string; const AOptions: TArray<TOptionSelection>): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Menu: TArray<TMenuViewItem>;
  Item: TOrderItem;
  Children: TArray<TOrderItem>;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    if (AQuantity < 1) or (AQuantity > 9999) then
      raise EDomainValidation.Create('invalid_field:quantity');
    if Length(ANote) > 140 then
      raise EDomainValidation.Create('invalid_field:note');
    // O balcão usa o cardápio e os preços do salão; retirada e entrega, os do delivery (Fase 4).
    if TDeliveryRules.HasStages(Order.Channel) then
      Menu := FCatalog.MenuView(Context.Scope.CompanyId, Context.Scope.EstablishmentId, 'delivery', UtcNowText)
    else
      Menu := FCatalog.MenuView(Context.Scope.CompanyId, Context.Scope.EstablishmentId, 'salon', UtcNowText);
    Item := NewProductItem(Order, Menu, AProductId, AQuantity, ANote);
    Item.CreatedBy := Context.Identity.UserId;
    Item.Origin := 'staff';
    Children := PriceOptions(Order, Item, Menu, AOptions);
    InsertLine(Order, Item, Children);
    Recalculate(Order);
    Result := Finish(Context, Order, 'orders.item.add');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
