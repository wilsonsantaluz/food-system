unit RhemAliceFood.Application.Orders.GetSalonBoard;

// Fase E: salão, timeline e regularização comercial de produção cancelada.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TGetSalonBoard = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, ARoomId, ARequestId, AOrigin: string): TSalonBoard;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TGetSalonBoard.Execute(const AToken, AEstablishmentId, ARoomId, ARequestId,
  AOrigin: string): TSalonBoard;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'floor.read', ARequestId, AOrigin);
  try
    if (ARoomId <> '') and not IsCanonicalId(LowerCase(ARoomId)) then
      raise EDomainValidation.Create('invalid_field:room_id');
    Result := FRepository.SalonBoard(Context.Scope.EstablishmentId, LowerCase(ARoomId));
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
