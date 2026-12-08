unit RhemAliceFood.Application.Orders.TransferOrder;

// Caso de uso: TransferOrder.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TTransferOrder = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, ATableId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TOrder;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TTransferOrder.Execute(const AToken, AEstablishmentId, AId, ATableId: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    if not (Order.Status in [osOpen, osClosing]) or (Order.Channel <> 'salon') then
      raise EOrderConflict.Create('order_not_open');
    if not IsCanonicalId(LowerCase(ATableId)) or
      not FRepository.TableIsUsable(Order.EstablishmentId, LowerCase(ATableId)) then
      raise EDomainValidation.Create('invalid_reference:table_id');
    Order.TableId := LowerCase(ATableId);
    Result := Finish(Context, Order, 'orders.transfer');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
