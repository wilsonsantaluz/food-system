unit RhemAliceFood.Application.SelfService.GeneratePairingCode;

// Caso de uso: GeneratePairingCode.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TGeneratePairingCode = class(TTableTerminalUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TPairingCode;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TGeneratePairingCode.Execute(const AToken, AEstablishmentId, AId, ARequestId,
  AOrigin: string): TPairingCode;
var
  Context: TAccessContext;
  Terminal: TTableTerminal;
  Now: string;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.write', ARequestId, AOrigin);
  try
    LockOrFail(Context, AId);
    Terminal := Load(Context, AId);
    if not Terminal.Active then
      raise ETerminalConflict.Create('terminal_inactive');
    if not Terminal.TableActive then
      raise ETerminalConflict.Create('table_inactive');
    Now := UtcNowText;
    // Um código válido por terminal: o novo substitui os anteriores. A credencial atual continua
    // valendo até o código ser usado (reparear não derruba o tablet antes da troca).
    FRepository.CancelCodes(Terminal.Id, Now);
    Result.Code := TTerminalRules.CodeFromRandom(FTokens.NewToken);
    Result.ExpiresAt := TTerminalRules.AddSeconds(Now, PairingCodeSeconds);
    FRepository.InsertCode(NewId, Terminal.Id, SecretHash(Result.Code), Result.ExpiresAt, Context.Identity.UserId, Now);
    FRecords.Audit('terminals.pairing_code', Terminal.Id, Context);
    Result.Terminal := Load(Context, Terminal.Id);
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
