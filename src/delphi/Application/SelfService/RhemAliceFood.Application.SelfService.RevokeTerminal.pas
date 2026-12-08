unit RhemAliceFood.Application.SelfService.RevokeTerminal;

// Caso de uso: RevokeTerminal.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TRevokeTerminal = class(TTableTerminalUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TTableTerminal;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TRevokeTerminal.Execute(const AToken, AEstablishmentId, AId, ARequestId,
  AOrigin: string): TTableTerminal;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.write', ARequestId, AOrigin);
  try
    LockOrFail(Context, AId);
    FRepository.RevokeCredentials(LowerCase(AId), UtcNowText, Context.Identity.UserId, 'revoked');
    FRepository.CancelCodes(LowerCase(AId), UtcNowText);
    FRepository.EndSessionsOfTerminal(LowerCase(AId), UtcNowText, 'revoked');
    FRecords.Audit('terminals.revoke', LowerCase(AId), Context);
    Result := Load(Context, AId);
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
