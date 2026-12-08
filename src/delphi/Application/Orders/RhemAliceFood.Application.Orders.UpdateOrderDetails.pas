unit RhemAliceFood.Application.Orders.UpdateOrderDetails;

// Fase 4: altera cliente, endereço, região, agendamento, entregador, atendente, observação e
// "finalizar ao pagar" com a comanda aberta (If-Match).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TUpdateOrderDetails = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ADetails: TOrderDetails;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TUpdateOrderDetails.Execute(const AToken, AEstablishmentId, AId: string; const ADetails: TOrderDetails;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    // A taxa de entrega muda o total: só com a comanda aberta (antes do fechamento).
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    ApplyDetails(Order, ADetails);
    Recalculate(Order);
    Result := Finish(Context, Order, 'orders.details');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
