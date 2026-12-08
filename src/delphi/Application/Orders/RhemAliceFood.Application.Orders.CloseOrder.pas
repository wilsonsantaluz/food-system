unit RhemAliceFood.Application.Orders.CloseOrder;

// Caso de uso: CloseOrder.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TCloseOrder = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequest: TCloseRequest;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TCloseOrder.Execute(const AToken, AEstablishmentId, AId: string; const ARequest: TCloseRequest;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Item: TOrderItem;
  HasItems: Boolean;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.close', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    HasItems := False;
    for Item in Order.Items do
      HasItems := HasItems or (Item.Status <> isCancelled);
    if not HasItems then
      raise EOrderConflict.Create('order_without_items');
    // Fase E: produção cancelada e ainda cobrada exige decisão comercial explícita.
    if FRepository.ProductionPendingCount(Order.Id) > 0 then
      raise EOrderConflict.Create('commercial_pending');
    if not TOrderRules.ValidCustomerDocument(ARequest.CustomerDocument) then
      raise EDomainValidation.Create('invalid_field:customer_document');
    if (ARequest.DiscountCents > 0) and (Length(Trim(ARequest.DiscountReason)) < 3) then
      raise EDomainValidation.Create('required_field:discount_reason');
    if Length(ARequest.DiscountReason) > 140 then
      raise EDomainValidation.Create('invalid_field:discount_reason');
    if not ARequest.ServiceFee then
      Order.ServiceFeeBps := 0; // recusa registrada na auditoria (orders.close) com quem fechou
    Order.DiscountCents := ARequest.DiscountCents;
    Order.DiscountReason := Trim(ARequest.DiscountReason);
    Order.CustomerDocument := ARequest.CustomerDocument;
    Recalculate(Order);
    Order.Status := osClosing;
    Order.ClosedBy := Context.Identity.UserId;
    Order.ClosedAt := UtcNowText;
    Result := Finish(Context, Order, 'orders.close');
  except
    on E: EOrderRule do
    begin
      Fail(E);
      raise EDomainValidation.Create(E.Message);
    end;
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
