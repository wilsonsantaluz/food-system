unit RhemAliceFood.Application.PublicPanel.RevokeOrderTracking;

// Caso de uso: RevokeOrderTracking.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.PublicPanel.Ports,
  RhemAliceFood.Application.PublicPanel.UseCase;

type
  TRevokeOrderTracking = class(TPublicPanelUseCase)
  public
    procedure Execute(const AToken, AEstablishmentId, AOrderId, ARequestId, AOrigin,
      ANow: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Hash, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.SelfService.TerminalRules;

procedure TRevokeOrderTracking.Execute(const AToken, AEstablishmentId, AOrderId, ARequestId,
  AOrigin, ANow: string);
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'tracking.revoke', ARequestId, AOrigin);
  try
    FRepository.RevokeTracking(Context.Scope.EstablishmentId, LowerCase(AOrderId),
      Context.Identity.UserId, 'revoked', ANow);
    FRecords.Audit('orders.tracking.revoke', LowerCase(AOrderId), Context);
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
