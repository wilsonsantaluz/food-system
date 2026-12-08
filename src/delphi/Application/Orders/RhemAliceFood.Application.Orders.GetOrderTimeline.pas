unit RhemAliceFood.Application.Orders.GetOrderTimeline;

// Caso de uso: GetOrderTimeline.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TGetOrderTimeline = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AIncludeFinancial: Boolean;
      const ARequestId, AOrigin: string): TArray<TTimelineEntry>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TGetOrderTimeline.Execute(const AToken, AEstablishmentId, AId: string;
  const AIncludeFinancial: Boolean; const ARequestId, AOrigin: string): TArray<TTimelineEntry>;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.read', ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) or
      not FRepository.Find(Context.Scope.EstablishmentId, LowerCase(AId), False, Order) then
      raise ERecordNotFound.Create('not_found');
    if AIncludeFinancial then
      Context := FAuthorizer.Demand(Context.Identity, 'orders.close', Context.Scope, False, ARequestId, AOrigin);
    Result := FRepository.Timeline(Context.Scope.EstablishmentId, Order.Id, AIncludeFinancial);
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
