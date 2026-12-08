unit RhemAliceFood.Application.Orders.ChangeOrderStage;

// Fase 4: avança a etapa da retirada ou entrega; ACourierGiven troca o entregador junto.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TChangeOrderStage = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, AStage: string; const ACourierGiven: Boolean;
      const ACourierId, ARequestId, AOrigin: string): TOrder;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TChangeOrderStage.Execute(const AToken, AEstablishmentId, AId, AStage: string;
  const ACourierGiven: Boolean; const ACourierId, ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Next: TOrderStage;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    if Order.Status = osCancelled then
      raise EOrderConflict.Create('order_cancelled');
    if not TDeliveryRules.HasStages(Order.Channel) then
      raise EOrderConflict.Create('stage_not_applicable');
    // A etapa só avança; a final não depende do pagamento (o entregador pode voltar com o dinheiro).
    try
      Next := TDeliveryRules.ParseStage(AStage);
      TDeliveryRules.CheckAdvance(Order.Channel, TDeliveryRules.ParseStage(Order.Stage), Next);
    except
      on E: EDeliveryRule do
        if E.Message.StartsWith('invalid_field') then
          raise EDomainValidation.Create(E.Message)
        else
          raise EOrderConflict.Create(E.Message);
    end;
    if ACourierGiven then
    begin
      if (ACourierId <> '') and (Order.Channel <> 'delivery') then
        raise EDomainValidation.Create('invalid_field:courier_id');
      Order.CourierId := UserReference(ACourierId, 'courier_id');
    end;
    AddStage(Order, Next, Context.Identity.UserId);
    Result := Finish(Context, Order, 'orders.stage');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
