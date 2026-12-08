unit RhemAliceFood.Application.Cash.GetCurrentCashSession;

// Caso de uso: GetCurrentCashSession.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Rules.Cash, RhemAliceFood.Application.Cash.Ports,
  RhemAliceFood.Application.Cash.UseCase;

type
  TGetCurrentCashSession = class(TCashUseCase)
  public
    function Execute(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TCashSession;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Orders.Ports;

function TGetCurrentCashSession.Execute(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TCashSession;
var
  Context: TAccessContext;
  Id: string;
begin
  Context := Start(AToken, AEstablishmentId, 'cash.operate', ARequestId, AOrigin);
  try
    if not FRepository.FindOpen(Context.Scope.EstablishmentId, Context.Identity.UserId, Id) then
      raise ERecordNotFound.Create('not_found');
    Result := Reload(Context, Id);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
