unit RhemAliceFood.Application.SelfService.RemoveTerminal;

// Exclusão definitiva: somente terminal sem histórico de atendimento/comandas/chamados.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TRemoveTerminal = class(TTableTerminalUseCase)
  public
    procedure Execute(const AToken, AEstablishmentId, AId: string;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

procedure TRemoveTerminal.Execute(const AToken, AEstablishmentId, AId: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string);
var
  Context: TAccessContext;
  Terminal: TTableTerminal;
  Session: TAttendanceSession;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.write', ARequestId, AOrigin);
  try
    LockOrFail(Context, AId);
    Terminal := Load(Context, AId);
    if (AExpectedVersion > 0) and (Terminal.Version <> AExpectedVersion) then
      raise EVersionConflict.Create('version_conflict');
    if FRepository.FindActiveSession(Terminal.Id, Session) then
      raise ETerminalConflict.Create('active_attendance');
    if FRepository.HasHistory(Terminal.Id) then
      raise ETerminalConflict.Create('record_in_use');
    FRepository.PurgeTerminal(Terminal.Id, UtcNowText);
    FRecords.Audit('terminals.delete', Terminal.Id, Context);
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
