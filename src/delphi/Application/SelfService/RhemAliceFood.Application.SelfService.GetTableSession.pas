unit RhemAliceFood.Application.SelfService.GetTableSession;

// Caso de uso: GetTableSession.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TGetTableSession = class(TTableTerminalUseCase)
  public
    function Execute(const ASecret, ARequestId, AOrigin: string): TTabletSessionState;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TGetTableSession.Execute(const ASecret, ARequestId, AOrigin: string): TTabletSessionState;
var
  Identity_: TTerminalIdentity;
  Now: string;
begin
  Identity_ := BeginTabletIdentity(ASecret);
  try
    Result := Default(TTabletSessionState);
    Now := UtcNowText;
    // Comanda paga/encerrada libera o aparelho; a sessão ativa é a única que vale.
    FRepository.EndStaleSessions(Identity_.TerminalId, Now);
    if not FRepository.FindActiveSession(Identity_.TerminalId, Result.Session) then
    begin
      Result.Session := Default(TAttendanceSession);
      // Fase 9.9: sem sessão válida nenhuma operação de consumidor é liberada; terminais
      // legados com mesa fixa também precisam do PIN do garçom e do código da mesa.
      Result.Required := True;
    end;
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
