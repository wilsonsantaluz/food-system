unit RhemAliceFood.Application.Orders.GetOrderProductOptions;

// Caso de uso: GetOrderProductOptions.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TGetOrderProductOptions = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AProductId, ARequestId, AOrigin: string): TArray<TOptionGroup>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TGetOrderProductOptions.Execute(const AToken, AEstablishmentId, AProductId, ARequestId,
  AOrigin: string): TArray<TOptionGroup>;
var Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.read', ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AProductId)) or
      (FCatalog.ProductState(Context.Scope.CompanyId, LowerCase(AProductId)) <> rfActive) then
      raise ERecordNotFound.Create('not_found');
    Result := FRepository.OptionGroups(Context.Scope.CompanyId, LowerCase(AProductId));
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

end.
