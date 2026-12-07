unit RhemAliceFood.Application.Services.PublicPanel;

// Fase F: projeções públicas do salão/retirada e rastreamento individual.
// O painel autentica por credencial de terminal tipo display; o rastreamento usa um token opaco
// por pedido. Nenhuma entidade comercial, evento interno, valor ou dado pessoal sai daqui.
interface

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports, RhemAliceFood.Application.Services.Records;

type
  TPublicPanelSettings = record
    DisplayName, Mode, Theme, InstitutionalMessage: string;
    ShowCounter, ShowPickup, ShowDelivery, AudioEnabled: Boolean;
    RefreshSeconds, HighlightSeconds, RemainSeconds, CredentialDays, TrackingAfterHours,
      TrackingAbsoluteHours, Version: Integer;
  end;

  TPublicOrder = record
    OrderId, PublicCode, DisplayLabel, Channel, Status, StatusText, OpenedAt, UpdatedAt,
      ReadyAt, DeliveredAt: string;
    TotalItems, ReadyItems, DeliveredItems: Integer;
    Highlight: Boolean;
  end;

  TPublicEvent = record
    EventType, EventLabel, OccurredAt: string;
  end;

  TPublicTracking = record
    CompanyId, PublicCode, DisplayLabel, Status, StatusText, Message, UpdatedAt, DeliveredAt: string;
    Events: TArray<TPublicEvent>;
  end;

  TPublicPanelSnapshot = record
    Settings: TPublicPanelSettings;
    CompanyName, EstablishmentName, DisplayName: string;
    HasLogo: Boolean;
    Orders: TArray<TPublicOrder>;
    GeneratedAt: string;
  end;

  TIssuedTracking = record
    Token, ExpiresAt: string;
  end;

  EPublicPanelNotFound = class(Exception);
  EPublicPanelConflict = class(Exception);
  EPublicPanelThrottled = class(Exception)
  private
    FRetryAfter: Integer;
  public
    constructor Create(const ARetryAfter: Integer);
    property RetryAfter: Integer read FRetryAfter;
  end;

  IPublicPanelRepository = interface
    ['{D5A8C2F4-9E71-4B3A-8C6D-1F0E7A2B5C94}']
    function ReadSettings(const AEstablishmentId, ANow: string; out ASettings: TPublicPanelSettings;
      out ACompanyId, ACompanyName, AEstablishmentName: string; out AHasLogo: Boolean): Boolean;
    procedure SaveSettings(const AEstablishmentId, ACompanyId: string; const ASettings: TPublicPanelSettings;
      const AExpectedVersion: Integer; const ANow: string);
    function Projection(const AEstablishmentId, AOrderId: string; const ANow: string): TArray<TPublicOrder>;
    function Events(const AOrderId: string): TArray<TPublicEvent>;
    function OrderForTracking(const AEstablishmentId, AOrderId: string; out ACompanyId, AChannel, AStatus,
      ADeliveredAt: string): Boolean;
    procedure RevokeTracking(const AEstablishmentId, AOrderId, AUserId, AReason, AAt: string);
    procedure InsertTracking(const AEstablishmentId, ACompanyId, AOrderId, AUserId, AHash, AAt,
      AExpiresAt: string);
    function FindTracking(const AHash, ANow: string; out AEstablishmentId, ACompanyId, AOrderId,
      AExpiresAt, ARevokedAt: string): Boolean;
    procedure TouchTracking(const AHash, ANow: string);
    function ReadLogo(const ACompanyId: string; out AMediaType: string; out AContent: TBytes): Boolean;
    function ReadAttempt(const AKey, AOrigin: string): TLoginAttempt;
    procedure SaveAttempt(const AKey, AOrigin: string; const AAttempt: TLoginAttempt);
    procedure ClearAttempt(const AKey, AOrigin: string);
  end;

  TPublicPanelService = class
  private
    FWork: IUnitOfWork;
    FRepository: IPublicPanelRepository;
    FRecords: IRecordRepository;
    FAuthorizer: IAuthorizer;
    FSecurity: ISessionAuthenticator;
    FTokens: ITokenGenerator;
    FClock: IClock;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    function Defaults(const AEstablishmentName: string): TPublicPanelSettings;
    procedure ValidateSettings(var ASettings: TPublicPanelSettings);
    function SettingsFor(const AEstablishmentId, ANow: string; out ACompanyId, ACompanyName,
      AEstablishmentName: string; out AHasLogo: Boolean): TPublicPanelSettings;
    function BuildSnapshot(const AEstablishmentId, ANow: string): TPublicPanelSnapshot;
    function BuildTracking(const AEstablishmentId, AOrderId, ANow: string;
      out ADeliveredAt: string): TPublicTracking;
    function PublicCode(const AOrder: TPublicOrder): string;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IPublicPanelRepository;
      const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
      const ATokens: ITokenGenerator; const AClock: IClock);
    destructor Destroy; override;
    function ReadSettings(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TPublicPanelSettings;
    function SaveSettings(const AToken, AEstablishmentId: string; const ASettings: TPublicPanelSettings;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TPublicPanelSettings;
    // Chamadas somente após autenticar a credencial display no controller.
    function Panel(const AEstablishmentId, ANow: string): TPublicPanelSnapshot;
    function Tracking(const AToken, AOrigin, ANow: string): TPublicTracking;
    function IssueTracking(const AToken, AEstablishmentId, AOrderId, ARequestId, AOrigin: string;
      const ANow: string; out AExpiresAt: string): string;
    procedure RevokeTracking(const AToken, AEstablishmentId, AOrderId, ARequestId, AOrigin,
      ANow: string);
    function Logo(const ACompanyId: string; out AMediaType: string): TBytes;
  end;

  IPublicPanelServiceFactory = interface
    ['{A2E7D1C9-4B36-4F80-9D5A-6C1B8E3F7A20}']
    function CreateService: TPublicPanelService;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  System.DateUtils, System.Hash, RhemAliceFood.Domain.Exceptions,
  RhemAliceFood.Domain.Rules.Resources, RhemAliceFood.Domain.Rules.Terminals;

constructor EPublicPanelThrottled.Create(const ARetryAfter: Integer);
begin
  inherited Create('tracking_temporarily_limited');
  FRetryAfter := ARetryAfter;
end;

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
  const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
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

function TPublicPanelService.Defaults(const AEstablishmentName: string): TPublicPanelSettings;
begin
  Result := Default(TPublicPanelSettings);
  Result.DisplayName := AEstablishmentName;
  Result.Mode := 'pickup';
  Result.Theme := 'dark';
  Result.ShowCounter := True;
  Result.ShowPickup := True;
  Result.ShowDelivery := True;
  Result.RefreshSeconds := 4;
  Result.HighlightSeconds := 15;
  Result.RemainSeconds := 30;
  Result.CredentialDays := 90;
  Result.TrackingAfterHours := 24;
  Result.TrackingAbsoluteHours := 168;
  Result.Version := 0;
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

function TPublicPanelService.ReadSettings(const AToken, AEstablishmentId, ARequestId,
  AOrigin: string): TPublicPanelSettings;
var
  Context: TAccessContext;
  CompanyId, CompanyName, EstablishmentName: string;
  HasLogo: Boolean;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.read', ARequestId, AOrigin);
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

function TPublicPanelService.SaveSettings(const AToken, AEstablishmentId: string;
  const ASettings: TPublicPanelSettings; const AExpectedVersion: Integer; const ARequestId,
  AOrigin: string): TPublicPanelSettings;
var
  Context: TAccessContext;
  CompanyId, CompanyName, EstablishmentName: string;
  HasLogo: Boolean;
  Settings: TPublicPanelSettings;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.write', ARequestId, AOrigin);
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

function TPublicPanelService.PublicCode(const AOrder: TPublicOrder): string;
begin
  if AOrder.Channel = 'delivery' then
    Result := 'D' + AOrder.PublicCode
  else
    Result := AOrder.PublicCode;
end;

function TPublicPanelService.Panel(const AEstablishmentId, ANow: string): TPublicPanelSnapshot;
begin
  Result := BuildSnapshot(AEstablishmentId, ANow);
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

function TPublicPanelService.Tracking(const AToken, AOrigin, ANow: string): TPublicTracking;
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

function TPublicPanelService.IssueTracking(const AToken, AEstablishmentId, AOrderId, ARequestId,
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

procedure TPublicPanelService.RevokeTracking(const AToken, AEstablishmentId, AOrderId, ARequestId,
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

function TPublicPanelService.Logo(const ACompanyId: string; out AMediaType: string): TBytes;
begin
  if not FRepository.ReadLogo(ACompanyId, AMediaType, Result) then
    raise EPublicPanelNotFound.Create('not_found');
end;

end.
