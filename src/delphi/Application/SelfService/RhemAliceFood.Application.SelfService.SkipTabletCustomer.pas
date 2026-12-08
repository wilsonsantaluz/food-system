unit RhemAliceFood.Application.SelfService.SkipTabletCustomer;

// Caso de uso: SkipTabletCustomer.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TSkipTabletCustomer = class(TTableTerminalUseCase)
  public
    procedure Execute(const ASecret, ARequestId, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

procedure TSkipTabletCustomer.Execute(const ASecret, ARequestId, AOrigin: string);
var
  Identity_: TTerminalIdentity;
  Session: TAttendanceSession;
begin
  FWork.BeginTransaction;
  try
    if not Identity(ASecret, Identity_) then
      raise ETerminalDenied.Create('invalid_terminal');
    if not FRepository.FindActiveSession(Identity_.TerminalId, Session) then
      raise ETerminalConflict.Create('attendance_required');
    FRepository.SaveCustomerSkipped(Session.Id, UtcNowText);
    FRepository.AuditTablet('tablet.customer', 'success', Identity_.CompanyId,
      Identity_.EstablishmentId, Identity_.TerminalId, ARequestId, AOrigin, FClock.UnixSeconds);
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
