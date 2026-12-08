unit RhemAliceFood.Application.PublicPanel.Services;

// Painel público (ADR-0028): configuração e logotipo do painel, quadro de pedidos prontos e o
// rastreio do pedido por token.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.PublicPanel.Ports, RhemAliceFood.Application.Core.Service;

function UtcNowText: string;
function AddSecondsText(const AAt: string; const ASeconds: Integer): string;
function AddHoursText(const AAt: string; const AHours: Integer): string;

type
  TPublicPanelService = class
  strict private
    FWork: IUnitOfWork;
    FRepository: IPublicPanelRepository;
    FRecords: IScopeDirectory;
    FAuthorizer: IAuthorizer;
    FSecurity: ISessionAuthenticator;
    FTokens: ITokenGenerator;
    FClock: IClock;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    procedure ValidateSettings(var ASettings: TPublicPanelSettings);
    function SettingsFor(const AEstablishmentId, ANow: string; out ACompanyId, ACompanyName,
      AEstablishmentName: string; out AHasLogo: Boolean): TPublicPanelSettings;
    function BuildSnapshot(const AEstablishmentId, ANow: string): TPublicPanelSnapshot;
    function BuildTracking(const AEstablishmentId, AOrderId, ANow: string;
      out ADeliveredAt: string): TPublicTracking;
    function PublicCode(const AOrder: TPublicOrder): string;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IPublicPanelRepository;
      const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
      const ATokens: ITokenGenerator; const AClock: IClock);
    destructor Destroy; override;
    function GetOrderTracking(const ACaller: TCaller; const AToken: string; const ANow: string): TPublicTracking;
    function GetPanelLogo(const ACompanyId: string; out AMediaType: string): TBytes;
    function GetPanelSettings(const ACaller: TCaller; const AEstablishmentId: string): TPublicPanelSettings;
    function GetPublicPanel(const AEstablishmentId: string; const ANow: string): TPublicPanelSnapshot;
    function IssueOrderTracking(const ACaller: TCaller; const AEstablishmentId: string; const AOrderId: string; const ANow: string; out AExpiresAt: string): string;
    procedure RevokeOrderTracking(const ACaller: TCaller; const AEstablishmentId: string; const AOrderId: string; const ANow: string);
    function SavePanelSettings(const ACaller: TCaller; const AEstablishmentId: string; const ASettings: TPublicPanelSettings; const AExpectedVersion: Integer): TPublicPanelSettings;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Hash, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.SelfService.TerminalRules;

function UtcNowText: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Now));
end;

function AddSecondsText(const AAt: string; const ASeconds: Integer): string;
begin
  Result := TTerminalRules.AddSeconds(AAt, ASeconds);
end;

function AddHoursText(const AAt: string; const AHours: Integer): string;
begin
  Result := AddSecondsText(AAt, AHours * 3600);
end;

constructor TPublicPanelService.Create(const AWork: IUnitOfWork; const ARepository: IPublicPanelRepository;
  const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
  const ATokens: ITokenGenerator; const AClock: IClock);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
  FTokens := ATokens;
  FClock := AClock;
end;

destructor TPublicPanelService.Destroy;
begin
  inherited;
end;

procedure TPublicPanelService.Fail(const E: Exception);
begin
  if FWork.IsActive then FWork.Rollback;
end;

function TPublicPanelService.Start(const AToken, AEstablishmentId, APermission, ARequestId,
  AOrigin: string): TAccessContext;
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
  CompanyId, Establishment: string;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Establishment := LowerCase(AEstablishmentId);
    if not IsCanonicalId(Establishment) or not FRecords.ResolveEstablishment(Establishment, CompanyId) then
      raise ERecordNotFound.Create('not_found');
    Scope.EstablishmentId := Establishment;
    Scope.CompanyId := CompanyId;
    Result := FAuthorizer.Demand(Identity, APermission, Scope, False, ARequestId, AOrigin);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TPublicPanelService.ValidateSettings(var ASettings: TPublicPanelSettings);
begin
  ASettings.DisplayName := Trim(ASettings.DisplayName);
  ASettings.InstitutionalMessage := Trim(ASettings.InstitutionalMessage);
  if (ASettings.Mode <> 'pickup') and (ASettings.Mode <> 'tracking') then
    raise EDomainValidation.Create('invalid_field:mode');
  if (ASettings.Theme <> 'light') and (ASettings.Theme <> 'dark') then
    raise EDomainValidation.Create('invalid_field:theme');
  if Length(ASettings.DisplayName) > 80 then
    raise EDomainValidation.Create('invalid_field:display_name');
  if Length(ASettings.InstitutionalMessage) > 160 then
    raise EDomainValidation.Create('invalid_field:institutional_message');
  if not (ASettings.ShowCounter or ASettings.ShowPickup or ASettings.ShowDelivery) then
    raise EDomainValidation.Create('required_field:channels');
  if (ASettings.RefreshSeconds < 2) or (ASettings.RefreshSeconds > 60) then
    raise EDomainValidation.Create('invalid_field:refresh_seconds');
  if (ASettings.HighlightSeconds < 0) or (ASettings.HighlightSeconds > 300) then
    raise EDomainValidation.Create('invalid_field:highlight_seconds');
  if (ASettings.RemainSeconds < 0) or (ASettings.RemainSeconds > 600) then
    raise EDomainValidation.Create('invalid_field:remain_seconds');
  if (ASettings.CredentialDays < 1) or (ASettings.CredentialDays > 365) then
    raise EDomainValidation.Create('invalid_field:credential_days');
  if (ASettings.TrackingAfterHours < 1) or (ASettings.TrackingAfterHours > 168) then
    raise EDomainValidation.Create('invalid_field:tracking_after_hours');
  if (ASettings.TrackingAbsoluteHours < 1) or (ASettings.TrackingAbsoluteHours > 720) then
    raise EDomainValidation.Create('invalid_field:tracking_absolute_hours');
end;

function TPublicPanelService.SettingsFor(const AEstablishmentId, ANow: string; out ACompanyId,
  ACompanyName, AEstablishmentName: string; out AHasLogo: Boolean): TPublicPanelSettings;
begin
  if not FRepository.ReadSettings(AEstablishmentId, ANow, Result, ACompanyId, ACompanyName,
    AEstablishmentName, AHasLogo) then
    raise EPublicPanelNotFound.Create('panel_not_found');
  if Result.DisplayName = '' then
    Result.DisplayName := AEstablishmentName;
end;

function TPublicPanelService.PublicCode(const AOrder: TPublicOrder): string;
begin
  if AOrder.Channel = 'delivery' then
    Result := 'D' + AOrder.PublicCode
  else
    Result := AOrder.PublicCode;
end;

function TPublicPanelService.BuildSnapshot(const AEstablishmentId, ANow: string): TPublicPanelSnapshot;
var
  Settings: TPublicPanelSettings;
  CompanyId, CompanyName, EstablishmentName, RemainCutoff: string;
  HasLogo: Boolean;
  Orders, Filtered: TArray<TPublicOrder>;
  Order: TPublicOrder;
  ActiveItems, DeliveredItems, ReadyItems, I: Integer;
  IsActive: Boolean;
begin
  Result := Default(TPublicPanelSnapshot);
  Settings := SettingsFor(AEstablishmentId, ANow, CompanyId, CompanyName, EstablishmentName, HasLogo);
  Result.Settings := Settings;
  Result.CompanyName := CompanyName;
  Result.EstablishmentName := EstablishmentName;
  Result.DisplayName := Settings.DisplayName;
  Result.HasLogo := HasLogo;
  Result.GeneratedAt := ANow;
  Orders := FRepository.Projection(AEstablishmentId, '', ANow);
  RemainCutoff := AddSecondsText(ANow, -Settings.RemainSeconds);
  Filtered := nil;
  for I := 0 to High(Orders) do
  begin
    Order := Orders[I];
    if (Order.Channel = 'counter') and not Settings.ShowCounter then Continue;
    if (Order.Channel = 'pickup') and not Settings.ShowPickup then Continue;
    if (Order.Channel = 'delivery') and not Settings.ShowDelivery then Continue;
    ActiveItems := Order.TotalItems;
    DeliveredItems := Order.DeliveredItems;
    ReadyItems := Order.ReadyItems;
    IsActive := (ActiveItems - DeliveredItems) > 0;
    if Order.Status = 'cancelled' then Continue;
    if not IsActive and (Order.DeliveredAt <> '') and (Order.DeliveredAt < RemainCutoff) then
      Continue;
    // Pronto e ainda não entregue nunca desaparece por tempo.
    if (Order.Status = 'delivered') and (Order.DeliveredAt = '') then Continue;
    Order.PublicCode := PublicCode(Order);
    if Order.Status = 'ready' then
      Order.Highlight := (Order.ReadyAt <> '') and
        (Order.ReadyAt >= AddSecondsText(ANow, -Settings.HighlightSeconds));
    Filtered := Filtered + [Order];
  end;
  Result.Orders := Filtered;
end;

function TPublicPanelService.BuildTracking(const AEstablishmentId, AOrderId, ANow: string;
  out ADeliveredAt: string): TPublicTracking;
var
  Orders: TArray<TPublicOrder>;
  Order: TPublicOrder;
  Events: TArray<TPublicEvent>;
  Event: TPublicEvent;
  Settings: TPublicPanelSettings;
  CompanyId, CompanyName, EstablishmentName, RemainCutoff: string;
  HasLogo: Boolean;
begin
  Result := Default(TPublicTracking);
  ADeliveredAt := '';
  Orders := FRepository.Projection(AEstablishmentId, AOrderId, ANow);
  if Length(Orders) = 0 then
    raise EPublicPanelNotFound.Create('tracking_unavailable');
  Order := Orders[0];
  ADeliveredAt := Order.DeliveredAt;
  Result.PublicCode := PublicCode(Order);
  Result.DisplayLabel := Order.DisplayLabel;
  Result.Status := Order.Status;
  Result.StatusText := Order.StatusText;
  Result.UpdatedAt := Order.UpdatedAt;
  Result.DeliveredAt := Order.DeliveredAt;
  Settings := SettingsFor(AEstablishmentId, ANow, CompanyId, CompanyName, EstablishmentName, HasLogo);
  if Order.Status = 'received' then
    Result.Message := 'Recebemos seu pedido.'
  else if Order.Status = 'preparing' then
    Result.Message := 'Seu pedido está em preparação.'
  else if Order.Status = 'ready' then
  begin
    if Order.Channel = 'delivery' then Result.Message := 'Seu pedido está pronto para entrega.'
    else Result.Message := 'Seu pedido está pronto para retirada.';
  end
  else if Order.Status = 'delivered' then
    Result.Message := 'Pedido entregue. Obrigado!'
  else
    Result.Message := 'Este pedido não está disponível no momento.';
  Events := FRepository.Events(AOrderId);
  // Um item cancelado não transforma a timeline pública em "indisponível" se o pedido segue ativo.
  SetLength(Result.Events, 0);
  for Event in Events do
    if (Order.Status = 'cancelled') or (Event.EventType <> 'cancel_authorized') then
      Result.Events := Result.Events + [Event];
end;

function TPublicPanelService.GetOrderTracking(const ACaller: TCaller; const AToken: string; const ANow: string): TPublicTracking;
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
  Attempt := FRepository.ReadAttempt(Key, ACaller.Origin);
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
    FRepository.SaveAttempt(Key, ACaller.Origin, Attempt);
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
  FRepository.ClearAttempt(Key, ACaller.Origin);
  FRepository.TouchTracking(Hash, ANow);
  Result := Tracking;
end;

function TPublicPanelService.GetPanelLogo(const ACompanyId: string; out AMediaType: string): TBytes;
begin
  if not FRepository.ReadLogo(ACompanyId, AMediaType, Result) then
    raise EPublicPanelNotFound.Create('not_found');
end;

function TPublicPanelService.GetPanelSettings(const ACaller: TCaller; const AEstablishmentId: string): TPublicPanelSettings;
var
  Context: TAccessContext;
  CompanyId, CompanyName, EstablishmentName: string;
  HasLogo: Boolean;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'terminals.read', ACaller.RequestId, ACaller.Origin);
  try
    Result := SettingsFor(Context.Scope.EstablishmentId, UtcNowText, CompanyId, CompanyName,
      EstablishmentName, HasLogo);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TPublicPanelService.GetPublicPanel(const AEstablishmentId: string; const ANow: string): TPublicPanelSnapshot;
begin
  Result := BuildSnapshot(AEstablishmentId, ANow);
end;

function TPublicPanelService.IssueOrderTracking(const ACaller: TCaller; const AEstablishmentId: string; const AOrderId: string; const ANow: string; out AExpiresAt: string): string;
var
  Context: TAccessContext;
  CompanyId, Channel, Status, DeliveredAt: string;
  Settings: TPublicPanelSettings;
  CompanyName, EstablishmentName: string;
  HasLogo: Boolean;
  Raw: string;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'tracking.issue', ACaller.RequestId, ACaller.Origin);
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

procedure TPublicPanelService.RevokeOrderTracking(const ACaller: TCaller; const AEstablishmentId: string; const AOrderId: string; const ANow: string);
var
  Context: TAccessContext;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'tracking.revoke', ACaller.RequestId, ACaller.Origin);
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

function TPublicPanelService.SavePanelSettings(const ACaller: TCaller; const AEstablishmentId: string; const ASettings: TPublicPanelSettings; const AExpectedVersion: Integer): TPublicPanelSettings;
var
  Context: TAccessContext;
  CompanyId, CompanyName, EstablishmentName: string;
  HasLogo: Boolean;
  Settings: TPublicPanelSettings;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'terminals.write', ACaller.RequestId, ACaller.Origin);
  try
    Settings := ASettings;
    ValidateSettings(Settings);
    SettingsFor(Context.Scope.EstablishmentId, UtcNowText, CompanyId, CompanyName,
      EstablishmentName, HasLogo);
    FRepository.SaveSettings(Context.Scope.EstablishmentId, Context.Scope.CompanyId, Settings,
      AExpectedVersion, UtcNowText);
    Result := SettingsFor(Context.Scope.EstablishmentId, UtcNowText, CompanyId, CompanyName,
      EstablishmentName, HasLogo);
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
