unit RhemAliceFood.Application.Orders.GetTabletSubmission;

// Resultado de um envio anterior pela chave (recuperação após falha de rede); 404 se não houve.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TGetTabletSubmission = class(TOrderUseCase)
  public
    function Execute(const ASecret, AKey, ARequestId, AOrigin: string): TTabletSubmission;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TGetTabletSubmission.Execute(const ASecret, AKey, ARequestId, AOrigin: string): TTabletSubmission;
var
  Actor: TTabletActor;
  Row: TTabletSubmissionRow;
  Order: TOrder;
begin
  Actor := StartTablet(ASecret);
  try
    if not TTerminalRules.ValidIdempotencyKey(AKey) or not FRepository.FindSubmission(Actor.TerminalId, AKey, Row) or
      not FRepository.Find(Actor.EstablishmentId, Row.OrderId, True, Order) then
      raise ERecordNotFound.Create('not_found');
    Result := SubmissionResult(Order, Row);
    Result.Replayed := True;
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
