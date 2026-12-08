unit RhemAliceFood.Application.PublicPanel.UseCase;

// Estado e passos comuns dos casos de uso (PublicPanel).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.PublicPanel.Ports;

function UtcNowText: string;
function AddSecondsText(const AAt: string; const ASeconds: Integer): string;
function AddHoursText(const AAt: string; const AHours: Integer): string;

type
  TPublicPanelUseCase = class
  protected
    FWork: IUnitOfWork;
    FRepository: IPublicPanelRepository;
    FRecords: IScopeDirectory;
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
      const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
      const ATokens: ITokenGenerator; const AClock: IClock); virtual;
    destructor Destroy; override;
  end;

  TPublicPanelUseCaseClass = class of TPublicPanelUseCase;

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

constructor TPublicPanelUseCase.Create(const AWork: IUnitOfWork; const ARepository: IPublicPanelRepository;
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

destructor TPublicPanelUseCase.Destroy;
begin
  inherited;
end;

procedure TPublicPanelUseCase.Fail(const E: Exception);
begin
  if FWork.IsActive then FWork.Rollback;
end;

function TPublicPanelUseCase.Start(const AToken, AEstablishmentId, APermission, ARequestId,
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

function TPublicPanelUseCase.Defaults(const AEstablishmentName: string): TPublicPanelSettings;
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

procedure TPublicPanelUseCase.ValidateSettings(var ASettings: TPublicPanelSettings);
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

function TPublicPanelUseCase.SettingsFor(const AEstablishmentId, ANow: string; out ACompanyId,
  ACompanyName, AEstablishmentName: string; out AHasLogo: Boolean): TPublicPanelSettings;
begin
  if not FRepository.ReadSettings(AEstablishmentId, ANow, Result, ACompanyId, ACompanyName,
    AEstablishmentName, AHasLogo) then
    raise EPublicPanelNotFound.Create('panel_not_found');
  if Result.DisplayName = '' then
    Result.DisplayName := AEstablishmentName;
end;

function TPublicPanelUseCase.PublicCode(const AOrder: TPublicOrder): string;
begin
  if AOrder.Channel = 'delivery' then
    Result := 'D' + AOrder.PublicCode
  else
    Result := AOrder.PublicCode;
end;

function TPublicPanelUseCase.BuildSnapshot(const AEstablishmentId, ANow: string): TPublicPanelSnapshot;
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

function TPublicPanelUseCase.BuildTracking(const AEstablishmentId, AOrderId, ANow: string;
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

end.
