unit RhemAliceFood.Application.Orders.ListOrders;

// Caso de uso: ListOrders.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TListOrders = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AStatus, AChannel, ATableId, ARequestId, AOrigin: string;
      const ALimit: Integer): TArray<TOrder>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TListOrders.Execute(const AToken, AEstablishmentId, AStatus, AChannel, ATableId,
  ARequestId, AOrigin: string; const ALimit: Integer): TArray<TOrder>;
begin
  Start(AToken, AEstablishmentId, 'orders.read', ARequestId, AOrigin);
  try
    if (AStatus <> '') and (AStatus <> 'active') then
      TOrderRules.ParseStatus(AStatus);
    if (AChannel <> '') and not TDeliveryRules.ValidChannel(AChannel) then
      raise EDomainValidation.Create('invalid_field:channel');
    if (ATableId <> '') and not IsCanonicalId(LowerCase(ATableId)) then
      raise EDomainValidation.Create('invalid_field:table_id');
    if (ALimit < 1) or (ALimit > 500) then
      raise EDomainValidation.Create('invalid_field:limit');
    Result := FRepository.List(LowerCase(AEstablishmentId), AStatus, AChannel, LowerCase(ATableId), ALimit);
    FWork.Commit;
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
