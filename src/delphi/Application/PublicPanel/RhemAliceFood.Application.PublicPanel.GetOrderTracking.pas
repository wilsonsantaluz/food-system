unit RhemAliceFood.Application.PublicPanel.GetOrderTracking;

// Caso de uso: GetOrderTracking.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.PublicPanel.Ports,
  RhemAliceFood.Application.PublicPanel.UseCase;

type
  TGetOrderTracking = class(TPublicPanelUseCase)
  public
    function Execute(const AToken, AOrigin, ANow: string): TPublicTracking;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Hash, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.SelfService.TerminalRules;

function TGetOrderTracking.Execute(const AToken, AOrigin, ANow: string): TPublicTracking;
var
  Attempt: TLoginAttempt;
  Unix: Int64;
  Key, Hash, EstablishmentId, CompanyId, OrderId, ExpiresAt, RevokedAt, DeliveredAt: string;
  Settings: TPublicPanelSettings;
  CompanyName, EstablishmentName, RemainCutoff: string;
  HasLogo: Boolean;
  Tracking: TPublicTracking;
begin
  Key := 'public.tracking';
  Unix := FClock.UnixSeconds;
  Hash := LowerCase(THashSHA2.GetHashString(AToken));
  Attempt := FRepository.ReadAttempt(Key, AOrigin);
  if Attempt.BlockedUntil > Unix then
    raise EPublicPanelThrottled.Create(Attempt.BlockedUntil - Unix);
  if (Attempt.WindowStart = 0) or (Unix - Attempt.WindowStart >= 900) then
  begin
    Attempt.WindowStart := Unix;
    Attempt.Failures := 0;
    Attempt.BlockedUntil := 0;
  end;
  if not FRepository.FindTracking(Hash, ANow, EstablishmentId, CompanyId, OrderId, ExpiresAt, RevokedAt) then
  begin
    Inc(Attempt.Failures);
    if Attempt.Failures >= 20 then Attempt.BlockedUntil := Unix + 900;
    FRepository.SaveAttempt(Key, AOrigin, Attempt);
    raise EPublicPanelNotFound.Create('tracking_unavailable');
  end;
  if (RevokedAt <> '') or (ExpiresAt < ANow) then
    raise EPublicPanelNotFound.Create('tracking_unavailable');
  Settings := SettingsFor(EstablishmentId, ANow, CompanyId, CompanyName, EstablishmentName, HasLogo);
  Tracking := BuildTracking(EstablishmentId, OrderId, ANow, DeliveredAt);
  Tracking.CompanyId := CompanyId;
  if (Tracking.DeliveredAt <> '') and
    (Tracking.DeliveredAt < AddHoursText(ANow, -Settings.TrackingAfterHours)) then
    raise EPublicPanelNotFound.Create('tracking_unavailable');
  FRepository.ClearAttempt(Key, AOrigin);
  FRepository.TouchTracking(Hash, ANow);
  Result := Tracking;
end;

end.
