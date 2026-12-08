unit RhemAliceFood.Application.Orders.SplitOrder;

// Fase 7: divisão em N partes (AParts 0 = não divide) e/ou valor dos itens escolhidos. Só
// consulta, nada é gravado.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TSplitOrder = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AParts: Integer;
      const AItems: TArray<TPaymentItem>; const ARequestId, AOrigin: string): TSplitResult;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TSplitOrder.Execute(const AToken, AEstablishmentId, AId: string; const AParts: Integer;
  const AItems: TArray<TPaymentItem>; const ARequestId, AOrigin: string): TSplitResult;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.read', ARequestId, AOrigin);
  try
    Order := Load(Context, AId);
    if Order.Status = osCancelled then
      raise EOrderConflict.Create('order_cancelled');
    Result := Default(TSplitResult);
    Result.Parts := AParts;
    Result.TotalCents := Order.TotalCents;
    Result.BalanceCents := Order.BalanceCents;
    if AParts <> 0 then
      try
        Result.TotalParts := TOrderRules.Split(Order.TotalCents, AParts);
        Result.BalanceParts := TOrderRules.Split(Order.BalanceCents, AParts);
      except
        on E: EOrderRule do
          raise EDomainValidation.Create(E.Message);
      end;
    if Length(AItems) > 0 then
    begin
      Result.Items := PriceItems(Order, AItems, Result.ItemsCents);
      Result.SuggestedCents := TOrderRules.ItemsShare(Result.ItemsCents, Order.SubtotalCents, Order.TotalCents,
        Order.BalanceCents);
    end;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
