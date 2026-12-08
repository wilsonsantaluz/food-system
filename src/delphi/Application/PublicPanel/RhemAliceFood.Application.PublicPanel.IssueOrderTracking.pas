unit RhemAliceFood.Application.PublicPanel.IssueOrderTracking;

// Caso de uso: IssueOrderTracking.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.PublicPanel.Ports,
  RhemAliceFood.Application.PublicPanel.UseCase;

type
  TIssueOrderTracking = class(TPublicPanelUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AOrderId, ARequestId, AOrigin: string;
      const ANow: string; out AExpiresAt: string): string;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Hash, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.SelfService.TerminalRules;

function TIssueOrderTracking.Execute(const AToken, AEstablishmentId, AOrderId, ARequestId,
  AOrigin: string; const ANow: string; out AExpiresAt: string): string;
var
  Context: TAccessContext;
  CompanyId, Channel, Status, DeliveredAt: string;
  Settings: TPublicPanelSettings;
  CompanyName, EstablishmentName: string;
  HasLogo: Boolean;
  Raw: string;
begin
  Context := Start(AToken, AEstablishmentId, 'tracking.issue', ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AOrderId)) or
      not FRepository.OrderForTracking(Context.Scope.EstablishmentId, LowerCase(AOrderId), CompanyId,
        Channel, Status, DeliveredAt) then
      raise ERecordNotFound.Create('not_found');
    if (Channel <> 'counter') and (Channel <> 'pickup') and (Channel <> 'delivery') then
      raise EPublicPanelConflict.Create('tracking_not_supported');
    Settings := SettingsFor(Context.Scope.EstablishmentId, ANow, CompanyId, CompanyName,
      EstablishmentName, HasLogo);
    Raw := FTokens.NewToken;
    AExpiresAt := AddHoursText(ANow, Settings.TrackingAbsoluteHours);
    FRepository.RevokeTracking(Context.Scope.EstablishmentId, LowerCase(AOrderId),
      Context.Identity.UserId, 'reissued', ANow);
    FRepository.InsertTracking(Context.Scope.EstablishmentId, Context.Scope.CompanyId,
      LowerCase(AOrderId), Context.Identity.UserId, LowerCase(THashSHA2.GetHashString(Raw)), ANow, AExpiresAt);
    FRecords.Audit('orders.tracking.issue', LowerCase(AOrderId), Context);
    FWork.Commit;
    Result := Raw;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
