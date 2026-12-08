unit RhemAliceFood.Application.Cash.GetCashSession;

// Caso de uso: GetCashSession.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Cash.Rules, RhemAliceFood.Application.Cash.Ports,
  RhemAliceFood.Application.Cash.UseCase;

type
  TGetCashSession = class(TCashUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TCashSession;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Orders.Ports;

function TGetCashSession.Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TCashSession;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'cash.operate', ARequestId, AOrigin);
  try
    Result := Load(Context, AId);
    DemandOwner(Context, Result);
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
