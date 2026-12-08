unit RhemAliceFood.Application.SelfService.StartTableSession;

// Sessão temporária de mesa (Fase 9.7): iniciar com PIN + código da mesa; consultar.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TStartTableSession = class(TTableTerminalUseCase)
  public
    function Execute(const ASecret, APin, ATableCode, ARequestId, AOrigin: string;
      out ACreated: Boolean): TAttendanceSession;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TStartTableSession.Execute(const ASecret, APin, ATableCode, ARequestId,
  AOrigin: string; out ACreated: Boolean): TAttendanceSession;
begin
  Result := StartAttendance(ASecret, APin, ATableCode, ARequestId, AOrigin, ACreated);
end;

end.
