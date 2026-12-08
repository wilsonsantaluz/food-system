unit RhemAliceFood.Application.SelfService.UpdateTerminal;

// Caso de uso: UpdateTerminal.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TUpdateTerminal = class(TTableTerminalUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, AName: string; const AActive: Boolean;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TTableTerminal;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TUpdateTerminal.Execute(const AToken, AEstablishmentId, AId, AName: string;
  const AActive: Boolean; const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TTableTerminal;
var
  Context: TAccessContext;
  Terminal: TTableTerminal;
  Reason: string;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.write', ARequestId, AOrigin);
  try
    LockOrFail(Context, AId);
    Terminal := Load(Context, AId);
    if Terminal.Version <> AExpectedVersion then
      raise EVersionConflict.Create('version_conflict');
    ValidateFields(Context, AName);
    // Inativar encerra a credencial do dispositivo e os códigos pendentes: o tablet volta ao
    // pareamento na próxima requisição. O cadastro não altera a mesa (derivada da sessão).
    Reason := '';
    if Terminal.Active and not AActive then
      Reason := 'inactivated';
    Terminal.Nickname := Trim(AName);
    Terminal.AutoName := False;
    Terminal.Name := Terminal.Nickname;
    Terminal.Active := AActive;
    Terminal.Version := Terminal.Version + 1;
    Terminal.UpdatedAt := UtcNowText;
    FRepository.Update(Terminal);
    if Reason <> '' then
    begin
      FRepository.RevokeCredentials(Terminal.Id, UtcNowText, Context.Identity.UserId, Reason);
      FRepository.CancelCodes(Terminal.Id, UtcNowText);
    end;
    if not AActive then
      FRepository.EndSessionsOfTerminal(Terminal.Id, UtcNowText, 'inactivated');
    FRecords.Audit('terminals.update', Terminal.Id, Context);
    Result := Load(Context, Terminal.Id);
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
