unit RhemAliceFood.Api.PublicPanel.Controller;

// Fase F: painel público e rastreamento. O painel usa cookie de terminal display; o
// rastreamento troca um token opaco do fragmento da URL por cookie HttpOnly restrito ao pedido.
interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TPublicPanelController = class(TApiController)
  private
    procedure ReadSettings(Req: THorseRequest; Res: THorseResponse);
    procedure SaveSettings(Req: THorseRequest; Res: THorseResponse);
    procedure PanelPair(Req: THorseRequest; Res: THorseResponse);
    procedure PanelBoard(Req: THorseRequest; Res: THorseResponse);
    procedure PanelLogo(Req: THorseRequest; Res: THorseResponse);
    procedure IssueTracking(Req: THorseRequest; Res: THorseResponse);
    procedure RevokeTracking(Req: THorseRequest; Res: THorseResponse);
    procedure TrackingSession(Req: THorseRequest; Res: THorseResponse);
    procedure TrackingRead(Req: THorseRequest; Res: THorseResponse);
    procedure TrackingLogo(Req: THorseRequest; Res: THorseResponse);
    procedure TrackingEnd(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  RhemAliceFood.Application.PublicPanel.GetPanelSettings,
  RhemAliceFood.Application.PublicPanel.SavePanelSettings,
  RhemAliceFood.Application.PublicPanel.GetPublicPanel,
  RhemAliceFood.Application.PublicPanel.GetOrderTracking,
  RhemAliceFood.Application.PublicPanel.IssueOrderTracking,
  RhemAliceFood.Application.PublicPanel.RevokeOrderTracking,
  RhemAliceFood.Application.PublicPanel.GetPanelLogo,
  RhemAliceFood.Application.SelfService.PairDisplay,
  RhemAliceFood.Application.SelfService.GetCurrentDisplay,
  System.SysUtils, System.DateUtils, System.JSON, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.PublicPanel.Ports, RhemAliceFood.Application.SelfService.Ports,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext;

const
  PanelCookie = 'rf_panel';
  PanelPath = '/v1/public/panel';
  TrackingCookie = 'rf_track';
  TrackingPath = '/v1/public/tracking';

function Nullable(const AText: string): TJSONValue;
begin
  if AText = '' then Result := TJSONNull.Create else Result := TJSONString.Create(AText);
end;

function OptionalInt(const ABody: TJSONObject; const AName: string; const ADefault: Int64): Int64;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then Exit(ADefault);
  if not (Value is TJSONNumber) or not TryStrToInt64(Value.ToString, Result) then
    raise EResourceValidation.Create('invalid_field:' + AName);
end;

function SafeBool(const ABody: TJSONObject; const AName: string; const ADefault: Boolean): Boolean;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then Exit(ADefault);
  if not (Value is TJSONBool) then
    raise EResourceValidation.Create('invalid_field:' + AName);
  Result := TJSONBool(Value).AsBoolean;
end;

function SafeText(const ABody: TJSONObject; const AName, ADefault: string): string;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then Exit(ADefault);
  if not (Value is TJSONString) then
    raise EResourceValidation.Create('invalid_field:' + AName);
  Result := Trim(Value.Value);
end;

function CookieValue(const ARequest: THorseRequest; const AName: string): string;
begin
  Result := TTerminalRules.CookieValue(Header(ARequest, 'Cookie'), AName);
end;

// A validade absoluta da credencial limita o Max-Age; renovar o cookie nunca a estende.
function CredentialMaxAge(const AExpiresAt: string; const ADays: Integer): Integer;
var Expires, UtcNow_: TDateTime; Remaining: Integer;
begin
  Result := ADays * 86400;
  if (AExpiresAt = '') or not TryISO8601ToDate(AExpiresAt, Expires, True) then Exit;
  UtcNow_ := TTimeZone.Local.ToUniversalTime(Now);
  Remaining := SecondsBetween(Expires, UtcNow_);
  if Remaining < Result then Result := Remaining;
  if Result < 1 then Result := 1;
end;

function IsHttps(const ARequest: THorseRequest): Boolean;
begin
  Result := TApiRequestContext.Current(ARequest).Secure;
end;

procedure RequireTransport(const ARequest: THorseRequest);
var
  Ip: string;
begin
  if IsHttps(ARequest) or
    SameText(GetEnvironmentVariable('RHEMALICE_FOOD_TABLET_ALLOW_HTTP'), 'true') then Exit;
  Ip := TApiRequestContext.Current(ARequest).RemoteIp;
  if (Ip = '127.0.0.1') or (Ip = '::1') then Exit;
  raise EApiForbidden.Create('https_required');
end;

// Fase H: TV em HTTP só com opt-in explícito; nunca há downgrade silencioso em produção.
procedure RequirePanelTransport(const ARequest: THorseRequest);
var
  Ip: string;
begin
  if IsHttps(ARequest) or
    SameText(GetEnvironmentVariable('RHEMALICE_FOOD_PANEL_ALLOW_HTTP'), 'true') then Exit;
  Ip := TApiRequestContext.Current(ARequest).RemoteIp;
  if (Ip = '127.0.0.1') or (Ip = '::1') then Exit;
  raise EApiForbidden.Create('https_required');
end;

procedure RequirePanelCsrf(const ARequest: THorseRequest);
begin
  if Header(ARequest, 'X-RhemAlice-Panel') = '' then
    raise EApiForbidden.Create('csrf_header_required');
  if SameText(Header(ARequest, 'Sec-Fetch-Site'), 'cross-site') then
    raise EApiForbidden.Create('csrf_check_failed');
end;

function CookieText(const ARequest: THorseRequest; const AName, APath, AValue: string;
  const AMaxAge: Integer): string;
begin
  Result := Format('%s=%s; Path=%s; Max-Age=%d; HttpOnly; SameSite=Strict',
    [AName, AValue, APath, AMaxAge]);
  if IsHttps(ARequest) then Result := Result + '; Secure';
end;

function ReadSettingsIfMatch(const ARequest: THorseRequest): Integer;
begin
  if Trim(Header(ARequest, 'If-Match')) = '"0"' then Exit(0);
  Result := ReadIfMatch(ARequest);
end;

function SettingsJson(const ASettings: TPublicPanelSettings): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('display_name', ASettings.DisplayName);
  Result.AddPair('mode', ASettings.Mode);
  Result.AddPair('theme', ASettings.Theme);
  Result.AddPair('show_counter', TJSONBool.Create(ASettings.ShowCounter));
  Result.AddPair('show_pickup', TJSONBool.Create(ASettings.ShowPickup));
  Result.AddPair('show_delivery', TJSONBool.Create(ASettings.ShowDelivery));
  Result.AddPair('refresh_seconds', TJSONNumber.Create(ASettings.RefreshSeconds));
  Result.AddPair('highlight_seconds', TJSONNumber.Create(ASettings.HighlightSeconds));
  Result.AddPair('remain_seconds', TJSONNumber.Create(ASettings.RemainSeconds));
  Result.AddPair('credential_days', TJSONNumber.Create(ASettings.CredentialDays));
  Result.AddPair('tracking_after_hours', TJSONNumber.Create(ASettings.TrackingAfterHours));
  Result.AddPair('tracking_absolute_hours', TJSONNumber.Create(ASettings.TrackingAbsoluteHours));
  Result.AddPair('audio_enabled', TJSONBool.Create(ASettings.AudioEnabled));
  Result.AddPair('institutional_message', Nullable(ASettings.InstitutionalMessage));
  Result.AddPair('version', TJSONNumber.Create(ASettings.Version));
end;

function OrderJson(const AOrder: TPublicOrder): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('public_code', AOrder.PublicCode);
  Result.AddPair('label', AOrder.DisplayLabel);
  Result.AddPair('channel', AOrder.Channel);
  Result.AddPair('status', AOrder.Status);
  Result.AddPair('status_text', AOrder.StatusText);
  Result.AddPair('updated_at', AOrder.UpdatedAt);
  Result.AddPair('ready_at', Nullable(AOrder.ReadyAt));
  Result.AddPair('delivered_at', Nullable(AOrder.DeliveredAt));
  Result.AddPair('highlight', TJSONBool.Create(AOrder.Highlight));
  Result.AddPair('total_items', TJSONNumber.Create(AOrder.TotalItems));
  Result.AddPair('ready_items', TJSONNumber.Create(AOrder.ReadyItems));
  Result.AddPair('delivered_items', TJSONNumber.Create(AOrder.DeliveredItems));
end;

function PanelJson(const APanel: TPublicPanelSnapshot): TJSONObject;
var
  Orders: TJSONArray;
  Order: TPublicOrder;
begin
  Result := TJSONObject.Create;
  Result.AddPair('display_name', APanel.DisplayName);
  Result.AddPair('company_name', APanel.CompanyName);
  Result.AddPair('establishment_name', APanel.EstablishmentName);
  Result.AddPair('has_logo', TJSONBool.Create(APanel.HasLogo));
  Result.AddPair('generated_at', APanel.GeneratedAt);
  Result.AddPair('settings', SettingsJson(APanel.Settings));
  Orders := TJSONArray.Create;
  Result.AddPair('orders', Orders);
  for Order in APanel.Orders do Orders.AddElement(OrderJson(Order));
end;

function TrackingJson(const ATracking: TPublicTracking): TJSONObject;
var
  Events: TJSONArray;
  Event: TPublicEvent;
  Row: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('public_code', ATracking.PublicCode);
  Result.AddPair('label', ATracking.DisplayLabel);
  Result.AddPair('status', ATracking.Status);
  Result.AddPair('status_text', ATracking.StatusText);
  Result.AddPair('message', ATracking.Message);
  Result.AddPair('updated_at', ATracking.UpdatedAt);
  Result.AddPair('delivered_at', Nullable(ATracking.DeliveredAt));
  Events := TJSONArray.Create;
  Result.AddPair('events', Events);
  for Event in ATracking.Events do
  begin
    Row := TJSONObject.Create;
    Row.AddPair('type', Event.EventType);
    Row.AddPair('label', Event.EventLabel);
    Row.AddPair('occurred_at', Event.OccurredAt);
    Events.AddElement(Row);
  end;
end;

procedure TPublicPanelController.RegisterRoutes;
const
  Base = '/v1/establishments/:establishment_id';
begin
  THorse.Get(Base + '/public-panel/settings', ReadSettings);
  THorse.Put(Base + '/public-panel/settings', SaveSettings);
  THorse.Post(Base + '/orders/:order_id/tracking-token', IssueTracking);
  THorse.Delete(Base + '/orders/:order_id/tracking-token', RevokeTracking);
  THorse.Post('/v1/public/panel/pairing', PanelPair);
  THorse.Get('/v1/public/panel', PanelBoard);
  THorse.Get('/v1/public/panel/logo', PanelLogo);
  THorse.Post('/v1/public/tracking/session', TrackingSession);
  THorse.Get('/v1/public/tracking', TrackingRead);
  THorse.Get('/v1/public/tracking/logo', TrackingLogo);
  THorse.Delete('/v1/public/tracking/session', TrackingEnd);
end;

procedure TPublicPanelController.ReadSettings(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Settings: TPublicPanelSettings;
begin
  Context := TApiRequestContext.Current(Req);
  Settings := TApiScope.Resolve<TGetPanelSettings>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Settings.Version);
  WriteJson(Res, 200, SettingsJson(Settings));
end;

procedure TPublicPanelController.SaveSettings(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Settings: TPublicPanelSettings;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['display_name', 'mode', 'theme', 'show_counter', 'show_pickup', 'show_delivery',
      'refresh_seconds', 'highlight_seconds', 'remain_seconds', 'credential_days', 'tracking_after_hours',
      'tracking_absolute_hours', 'audio_enabled', 'institutional_message']);
    Settings := Default(TPublicPanelSettings);
    Settings.DisplayName := SafeText(Body, 'display_name', '');
    Settings.Mode := SafeText(Body, 'mode', 'pickup');
    Settings.Theme := SafeText(Body, 'theme', 'dark');
    Settings.ShowCounter := SafeBool(Body, 'show_counter', True);
    Settings.ShowPickup := SafeBool(Body, 'show_pickup', True);
    Settings.ShowDelivery := SafeBool(Body, 'show_delivery', True);
    Settings.RefreshSeconds := OptionalInt(Body, 'refresh_seconds', 4);
    Settings.HighlightSeconds := OptionalInt(Body, 'highlight_seconds', 15);
    Settings.RemainSeconds := OptionalInt(Body, 'remain_seconds', 30);
    Settings.CredentialDays := OptionalInt(Body, 'credential_days', 90);
    Settings.TrackingAfterHours := OptionalInt(Body, 'tracking_after_hours', 24);
    Settings.TrackingAbsoluteHours := OptionalInt(Body, 'tracking_absolute_hours', 168);
    Settings.AudioEnabled := SafeBool(Body, 'audio_enabled', False);
    Settings.InstitutionalMessage := SafeText(Body, 'institutional_message', '');
    Settings := TApiScope.Resolve<TSavePanelSettings>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
      Settings, ReadSettingsIfMatch(Req), Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Settings.Version);
  WriteJson(Res, 200, SettingsJson(Settings));
end;

procedure TPublicPanelController.PanelPair(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Identity: TTerminalIdentity;
  Secret: string;
  Panel: TPublicPanelSnapshot;
begin
  Context := TApiRequestContext.Current(Req);
  RequirePanelTransport(Req);
  RequirePanelCsrf(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['code', 'platform', 'model']);
    Identity := TApiScope.Resolve<TPairDisplay>(Req).Execute(TextField(Body, 'code', True),
      TextField(Body, 'platform', True), TextField(Body, 'model', True), Context.RequestId, Context.RemoteIp, Secret);
  finally
    Body.Free;
  end;
  Panel := TApiScope.Resolve<TGetPublicPanel>(Req).Execute(Identity.EstablishmentId, FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"',
    TTimeZone.Local.ToUniversalTime(Now)));
  Res.AddHeader('Set-Cookie', CookieText(Req, PanelCookie, PanelPath, Secret,
    CredentialMaxAge(Identity.CredentialExpiresAt, Panel.Settings.CredentialDays)));
  WriteJson(Res, 201, PanelJson(Panel));
end;

procedure TPublicPanelController.PanelBoard(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Identity: TTerminalIdentity;
  Panel: TPublicPanelSnapshot;
begin
  Context := TApiRequestContext.Current(Req);
  RequirePanelTransport(Req);
  Identity := TApiScope.Resolve<TGetCurrentDisplay>(Req).Execute(CookieValue(Req, PanelCookie), Context.RequestId, Context.RemoteIp);
  Panel := TApiScope.Resolve<TGetPublicPanel>(Req).Execute(Identity.EstablishmentId, FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"',
    TTimeZone.Local.ToUniversalTime(Now)));
  Res.AddHeader('Cache-Control', 'no-store');
  Res.AddHeader('Set-Cookie', CookieText(Req, PanelCookie, PanelPath, CookieValue(Req, PanelCookie),
    CredentialMaxAge(Identity.CredentialExpiresAt, Panel.Settings.CredentialDays)));
  WriteJson(Res, 200, PanelJson(Panel));
end;

procedure TPublicPanelController.PanelLogo(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Identity: TTerminalIdentity;
  MediaType: string;
  Content: TBytes;
begin
  Context := TApiRequestContext.Current(Req);
  RequirePanelTransport(Req);
  Identity := TApiScope.Resolve<TGetCurrentDisplay>(Req).Execute(CookieValue(Req, PanelCookie), Context.RequestId, Context.RemoteIp);
  Content := TApiScope.Resolve<TGetPanelLogo>(Req).Execute(Identity.CompanyId, MediaType);
  Res.AddHeader('X-Content-Type-Options', 'nosniff');
  Res.AddHeader('Cache-Control', 'private, max-age=300');
  Res.ContentType(MediaType);
  Res.Status(200).Send(Content);
end;

procedure TPublicPanelController.IssueTracking(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Token, ExpiresAt: string;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Token := TApiScope.Resolve<TIssueOrderTracking>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['order_id'], Context.RequestId, Context.RemoteIp,
    FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Now)), ExpiresAt);
  Body := TJSONObject.Create;
  Body.AddPair('token', Token);
  Body.AddPair('expires_at', ExpiresAt);
  Body.AddPair('path', '/rastreio#t=' + Token);
  WriteJson(Res, 201, Body);
end;

procedure TPublicPanelController.RevokeTracking(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  TApiScope.Resolve<TRevokeOrderTracking>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['order_id'], Context.RequestId, Context.RemoteIp,
    FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Now)));
  WriteNoContent(Res);
end;

procedure TPublicPanelController.TrackingSession(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Token: string;
  Tracking: TPublicTracking;
begin
  Context := TApiRequestContext.Current(Req);
  RequireTransport(Req);
  RequirePanelCsrf(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['token']);
    Token := TextField(Body, 'token', True);
  finally
    Body.Free;
  end;
  Tracking := TApiScope.Resolve<TGetOrderTracking>(Req).Execute(Token, Context.RemoteIp,
    FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Now)));
  Res.AddHeader('Cache-Control', 'no-store');
  Res.AddHeader('Set-Cookie', CookieText(Req, TrackingCookie, TrackingPath, Token, 86400));
  WriteJson(Res, 200, TrackingJson(Tracking));
end;

procedure TPublicPanelController.TrackingRead(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Tracking: TPublicTracking;
begin
  Context := TApiRequestContext.Current(Req);
  RequireTransport(Req);
  Tracking := TApiScope.Resolve<TGetOrderTracking>(Req).Execute(CookieValue(Req, TrackingCookie), Context.RemoteIp,
    FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Now)));
  Res.AddHeader('Cache-Control', 'no-store');
  WriteJson(Res, 200, TrackingJson(Tracking));
end;

procedure TPublicPanelController.TrackingLogo(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Token: string;
  Tracking: TPublicTracking;
  MediaType: string;
  Content: TBytes;
begin
  // O token já autorizou o pedido; o logotipo é o da empresa daquela projeção, sem revelar ids.
  Context := TApiRequestContext.Current(Req);
  RequireTransport(Req);
  Token := CookieValue(Req, TrackingCookie);
  Tracking := TApiScope.Resolve<TGetOrderTracking>(Req).Execute(Token, Context.RemoteIp,
    FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Now)));
  Content := TApiScope.Resolve<TGetPanelLogo>(Req).Execute(Tracking.CompanyId, MediaType);
  Res.AddHeader('X-Content-Type-Options', 'nosniff');
  Res.AddHeader('Cache-Control', 'private, max-age=300');
  Res.ContentType(MediaType);
  Res.Status(200).Send(Content);
end;

procedure TPublicPanelController.TrackingEnd(Req: THorseRequest; Res: THorseResponse);
begin
  Res.AddHeader('Set-Cookie', CookieText(Req, TrackingCookie, TrackingPath, '', 0));
  WriteNoContent(Res);
end;

end.
