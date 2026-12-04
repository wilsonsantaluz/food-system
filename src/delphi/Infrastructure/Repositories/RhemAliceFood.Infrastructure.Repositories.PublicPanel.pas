unit RhemAliceFood.Infrastructure.Repositories.PublicPanel;

// Fase F: leitura agregada da projeção pública e persistência mínima de configuração/token.
interface

uses
  System.SysUtils, FireDAC.Comp.Client, RhemAliceFood.Application.Services.PublicPanel,
  RhemAliceFood.Application.Services.Security;

type
  TPublicPanelRepository = class(TInterfacedObject, IPublicPanelRepository)
  private
    FConnection: TFDConnection;
    function NewQuery(const ASql: string): TFDQuery;
    function ReadOrderRows(const ASql: string; const AParams: array of Variant): TArray<TPublicOrder>;
  public
    constructor Create(const AConnection: TFDConnection);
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

implementation

uses
  System.Variants, System.DateUtils, RhemAliceFood.Domain.Exceptions;

function Nullable(const AText: string): Variant;
begin
  if AText = '' then Result := Null else Result := AText;
end;

constructor TPublicPanelRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TPublicPanelRepository.NewQuery(const ASql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
end;

function TPublicPanelRepository.ReadSettings(const AEstablishmentId, ANow: string;
  out ASettings: TPublicPanelSettings; out ACompanyId, ACompanyName, AEstablishmentName: string;
  out AHasLogo: Boolean): Boolean;
var
  Q: TFDQuery;
begin
  ASettings := Default(TPublicPanelSettings);
  ACompanyId := '';
  ACompanyName := '';
  AEstablishmentName := '';
  AHasLogo := False;
  Q := NewQuery('SELECT e.company_id, e.name AS establishment_name, co.name AS company_name, ' +
    '(SELECT COUNT(*) FROM company_logos l WHERE l.company_id = e.company_id) AS logos, ' +
    's.display_name, s.mode, s.show_counter, s.show_pickup, s.show_delivery, s.refresh_seconds, ' +
    's.highlight_seconds, s.remain_seconds, s.credential_days, s.tracking_after_hours, ' +
    's.tracking_absolute_hours, s.audio_enabled, s.theme, s.institutional_message, s.version ' +
    'FROM establishments e JOIN companies co ON co.id = e.company_id ' +
    'LEFT JOIN public_panel_settings s ON s.establishment_id = e.id ' +
    'WHERE e.id = :e AND e.active = 1 AND co.active = 1');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
    if not Result then Exit;
    ACompanyId := Q.FieldByName('company_id').AsString;
    ACompanyName := Q.FieldByName('company_name').AsString;
    AEstablishmentName := Q.FieldByName('establishment_name').AsString;
    AHasLogo := Q.FieldByName('logos').AsInteger > 0;
    ASettings.DisplayName := AEstablishmentName;
    ASettings.Mode := 'pickup';
    ASettings.Theme := 'dark';
    ASettings.ShowCounter := True;
    ASettings.ShowPickup := True;
    ASettings.ShowDelivery := True;
    ASettings.RefreshSeconds := 4;
    ASettings.HighlightSeconds := 15;
    ASettings.RemainSeconds := 30;
    ASettings.CredentialDays := 90;
    ASettings.TrackingAfterHours := 24;
    ASettings.TrackingAbsoluteHours := 168;
    ASettings.Version := 0;
    if not Q.FieldByName('version').IsNull then
    begin
      ASettings.DisplayName := Q.FieldByName('display_name').AsString;
      ASettings.Mode := Q.FieldByName('mode').AsString;
      ASettings.ShowCounter := Q.FieldByName('show_counter').AsInteger = 1;
      ASettings.ShowPickup := Q.FieldByName('show_pickup').AsInteger = 1;
      ASettings.ShowDelivery := Q.FieldByName('show_delivery').AsInteger = 1;
      ASettings.RefreshSeconds := Q.FieldByName('refresh_seconds').AsInteger;
      ASettings.HighlightSeconds := Q.FieldByName('highlight_seconds').AsInteger;
      ASettings.RemainSeconds := Q.FieldByName('remain_seconds').AsInteger;
      ASettings.CredentialDays := Q.FieldByName('credential_days').AsInteger;
      ASettings.TrackingAfterHours := Q.FieldByName('tracking_after_hours').AsInteger;
      ASettings.TrackingAbsoluteHours := Q.FieldByName('tracking_absolute_hours').AsInteger;
      ASettings.AudioEnabled := Q.FieldByName('audio_enabled').AsInteger = 1;
      ASettings.Theme := Q.FieldByName('theme').AsString;
      ASettings.InstitutionalMessage := Q.FieldByName('institutional_message').AsString;
      ASettings.Version := Q.FieldByName('version').AsInteger;
    end;
  finally
    Q.Free;
  end;
end;

procedure TPublicPanelRepository.SaveSettings(const AEstablishmentId, ACompanyId: string;
  const ASettings: TPublicPanelSettings; const AExpectedVersion: Integer; const ANow: string);
var
  Q: TFDQuery;
  Affected: Integer;
begin
  if AExpectedVersion = 0 then
  begin
    try
      FConnection.ExecSQL('INSERT INTO public_panel_settings (establishment_id, company_id, display_name, ' +
        'mode, show_counter, show_pickup, show_delivery, refresh_seconds, highlight_seconds, remain_seconds, ' +
        'credential_days, tracking_after_hours, tracking_absolute_hours, audio_enabled, theme, ' +
        'institutional_message, updated_at, version) VALUES (:e, :c, :name, :mode, :counter, :pickup, ' +
        ':delivery, :refresh, :highlight, :remain, :credential, :after, :absolute, :audio, :theme, :message, ' +
        ':at, 1)', [AEstablishmentId, ACompanyId, Nullable(ASettings.DisplayName), ASettings.Mode,
        Ord(ASettings.ShowCounter), Ord(ASettings.ShowPickup), Ord(ASettings.ShowDelivery),
        ASettings.RefreshSeconds, ASettings.HighlightSeconds, ASettings.RemainSeconds,
        ASettings.CredentialDays, ASettings.TrackingAfterHours, ASettings.TrackingAbsoluteHours,
        Ord(ASettings.AudioEnabled), ASettings.Theme, Nullable(ASettings.InstitutionalMessage), ANow]);
    except
      raise EPublicPanelConflict.Create('version_conflict');
    end;
    Exit;
  end;
  Q := NewQuery('UPDATE public_panel_settings SET display_name = :name, mode = :mode, ' +
    'show_counter = :counter, show_pickup = :pickup, show_delivery = :delivery, ' +
    'refresh_seconds = :refresh, highlight_seconds = :highlight, remain_seconds = :remain, ' +
    'credential_days = :credential, tracking_after_hours = :after, tracking_absolute_hours = :absolute, ' +
    'audio_enabled = :audio, theme = :theme, institutional_message = :message, ' +
    'updated_at = :at, version = version + 1 WHERE establishment_id = :e AND version = :expected');
  try
    Q.ParamByName('name').Value := Nullable(ASettings.DisplayName);
    Q.ParamByName('mode').AsString := ASettings.Mode;
    Q.ParamByName('counter').AsInteger := Ord(ASettings.ShowCounter);
    Q.ParamByName('pickup').AsInteger := Ord(ASettings.ShowPickup);
    Q.ParamByName('delivery').AsInteger := Ord(ASettings.ShowDelivery);
    Q.ParamByName('refresh').AsInteger := ASettings.RefreshSeconds;
    Q.ParamByName('highlight').AsInteger := ASettings.HighlightSeconds;
    Q.ParamByName('remain').AsInteger := ASettings.RemainSeconds;
    Q.ParamByName('credential').AsInteger := ASettings.CredentialDays;
    Q.ParamByName('after').AsInteger := ASettings.TrackingAfterHours;
    Q.ParamByName('absolute').AsInteger := ASettings.TrackingAbsoluteHours;
    Q.ParamByName('audio').AsInteger := Ord(ASettings.AudioEnabled);
    Q.ParamByName('theme').AsString := ASettings.Theme;
    Q.ParamByName('message').Value := Nullable(ASettings.InstitutionalMessage);
    Q.ParamByName('at').AsString := ANow;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Q.ExecSQL;
    Affected := Q.RowsAffected;
    if Affected = 0 then
      raise EPublicPanelConflict.Create('version_conflict');
  finally
    Q.Free;
  end;
end;

function TPublicPanelRepository.ReadOrderRows(const ASql: string;
  const AParams: array of Variant): TArray<TPublicOrder>;
var
  Q: TFDQuery;
  Row: TPublicOrder;
  Waiting, Preparing, Ready, Delivered, Active, Total: Integer;
  CallNumber, Channel: string;
begin
  Result := nil;
  Q := NewQuery(ASql);
  try
    if Length(AParams) > 0 then Q.ParamByName('e').AsString := AParams[0];
    if Length(AParams) > 1 then Q.ParamByName('order').AsString := AParams[1];
    Q.Open;
    while not Q.Eof do
    begin
      Waiting := Q.FieldByName('waiting_count').AsInteger;
      Preparing := Q.FieldByName('preparing_count').AsInteger;
      Ready := Q.FieldByName('ready_count').AsInteger;
      Delivered := Q.FieldByName('delivered_count').AsInteger;
      Active := Waiting + Preparing + Ready + Delivered;
      Total := Active;
      if Active = 0 then
        Row.Status := 'cancelled'
      else if Delivered = Active then
        Row.Status := 'delivered'
      else if (Waiting = 0) and (Preparing = 0) then
        Row.Status := 'ready'
      else if (Preparing > 0) or (Ready > 0) then
        Row.Status := 'preparing'
      else
        Row.Status := 'received';
      case Row.Status[1] of
        'r': if Row.Status = 'ready' then Row.StatusText := 'Pronto' else Row.StatusText := 'Recebido';
        'p': Row.StatusText := 'Em preparação';
        'd': Row.StatusText := 'Entregue';
      else
        Row.StatusText := 'Indisponível';
      end;
      Row.OrderId := Q.FieldByName('id').AsString;
      Channel := Q.FieldByName('channel').AsString;
      CallNumber := Q.FieldByName('call_number').AsString;
      Row.Channel := Channel;
      if (Channel = 'counter') or (Channel = 'pickup') then
      begin
        if CallNumber <> '' then Row.PublicCode := CallNumber
        else Row.PublicCode := IntToStr(Q.FieldByName('order_number').AsInteger);
        Row.DisplayLabel := 'Senha';
      end
      else
      begin
        Row.PublicCode := IntToStr(Q.FieldByName('order_number').AsInteger);
        Row.DisplayLabel := 'Pedido';
      end;
      Row.OpenedAt := Q.FieldByName('opened_at').AsString;
      Row.UpdatedAt := Q.FieldByName('updated_at').AsString;
      Row.ReadyAt := Q.FieldByName('ready_at').AsString;
      Row.DeliveredAt := Q.FieldByName('delivered_at').AsString;
      Row.TotalItems := Total;
      Row.ReadyItems := Ready;
      Row.DeliveredItems := Delivered;
      Result := Result + [Row];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TPublicPanelRepository.Projection(const AEstablishmentId, AOrderId: string;
  const ANow: string): TArray<TPublicOrder>;
var
  Sql: string;
begin
  Sql := 'SELECT o.id, o.order_number, o.call_number, o.channel, o.opened_at, ' +
    'COUNT(pi.id) AS total_count, ' +
    'SUM(CASE WHEN pi.status = ''waiting'' THEN 1 ELSE 0 END) AS waiting_count, ' +
    'SUM(CASE WHEN pi.status = ''preparing'' THEN 1 ELSE 0 END) AS preparing_count, ' +
    'SUM(CASE WHEN pi.status = ''ready'' THEN 1 ELSE 0 END) AS ready_count, ' +
    'SUM(CASE WHEN pi.status = ''delivered'' THEN 1 ELSE 0 END) AS delivered_count, ' +
    'MAX(CASE WHEN pi.status = ''ready'' THEN pi.ready_at END) AS ready_at, ' +
    'MAX(CASE WHEN pi.status = ''delivered'' THEN pi.delivered_at END) AS delivered_at, ' +
    'MAX(pi.updated_at) AS updated_at FROM orders o ' +
    'JOIN production_items pi ON pi.order_id = o.id ' +
    'WHERE o.establishment_id = :e AND o.channel IN (''counter'',''pickup'',''delivery'') ' +
    'AND o.status <> ''cancelled''';
  if AOrderId <> '' then Sql := Sql + ' AND o.id = :order';
  Sql := Sql + ' GROUP BY o.id, o.order_number, o.call_number, o.channel, o.opened_at ' +
    'ORDER BY o.opened_at DESC FETCH FIRST 500 ROWS ONLY';
  if AOrderId <> '' then
    Result := ReadOrderRows(Sql, [AEstablishmentId, AOrderId])
  else
    Result := ReadOrderRows(Sql, [AEstablishmentId]);
end;

function TPublicPanelRepository.Events(const AOrderId: string): TArray<TPublicEvent>;
var
  Q: TFDQuery;
  Row: TPublicEvent;
begin
  Result := nil;
  Q := NewQuery('SELECT event_type, MIN(occurred_at) AS event_at FROM production_events ' +
    'WHERE order_id = :o AND event_type IN (''created'',''started'',''ready'',''delivered'',''cancel_authorized'') ' +
    'GROUP BY event_type ORDER BY MIN(occurred_at)');
  try
    Q.ParamByName('o').AsString := AOrderId;
    Q.Open;
    while not Q.Eof do
    begin
      Row := Default(TPublicEvent);
      Row.EventType := Q.FieldByName('event_type').AsString;
      Row.OccurredAt := Q.FieldByName('event_at').AsString;
      if Row.EventType = 'created' then Row.EventLabel := 'Pedido recebido'
      else if Row.EventType = 'started' then Row.EventLabel := 'Em preparação'
      else if Row.EventType = 'ready' then Row.EventLabel := 'Pronto'
      else if Row.EventType = 'delivered' then Row.EventLabel := 'Entregue'
      else Row.EventLabel := 'Indisponível';
      Result := Result + [Row];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TPublicPanelRepository.OrderForTracking(const AEstablishmentId, AOrderId: string;
  out ACompanyId, AChannel, AStatus, ADeliveredAt: string): Boolean;
var
  Q: TFDQuery;
begin
  ACompanyId := '';
  AChannel := '';
  AStatus := '';
  ADeliveredAt := '';
  Q := NewQuery('SELECT o.company_id, o.channel, o.status, ' +
    '(SELECT MAX(pi.delivered_at) FROM production_items pi WHERE pi.order_id = o.id) AS delivered_at ' +
    'FROM orders o WHERE o.establishment_id = :e AND o.id = :id AND o.status <> ''cancelled''');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('id').AsString := AOrderId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      ACompanyId := Q.FieldByName('company_id').AsString;
      AChannel := Q.FieldByName('channel').AsString;
      AStatus := Q.FieldByName('status').AsString;
      ADeliveredAt := Q.FieldByName('delivered_at').AsString;
    end;
  finally
    Q.Free;
  end;
end;

procedure TPublicPanelRepository.RevokeTracking(const AEstablishmentId, AOrderId, AUserId,
  AReason, AAt: string);
begin
  FConnection.ExecSQL('UPDATE order_tracking_tokens SET revoked_at = :at, revoked_by = :u, ' +
    'revoke_reason = :r WHERE establishment_id = :e AND order_id = :o AND revoked_at IS NULL',
    [AAt, Nullable(AUserId), AReason, AEstablishmentId, AOrderId]);
end;

procedure TPublicPanelRepository.InsertTracking(const AEstablishmentId, ACompanyId, AOrderId,
  AUserId, AHash, AAt, AExpiresAt: string);
var
  Id: string;
begin
  Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
  FConnection.ExecSQL('INSERT INTO order_tracking_tokens (id, company_id, establishment_id, order_id, ' +
    'token_hash, created_by, created_at, expires_at) VALUES (:id, :c, :e, :o, :h, :u, :at, :x)',
    [Id, ACompanyId, AEstablishmentId, AOrderId, AHash, Nullable(AUserId), AAt, AExpiresAt]);
end;

function TPublicPanelRepository.FindTracking(const AHash, ANow: string; out AEstablishmentId,
  ACompanyId, AOrderId, AExpiresAt, ARevokedAt: string): Boolean;
var
  Q: TFDQuery;
begin
  AEstablishmentId := '';
  ACompanyId := '';
  AOrderId := '';
  AExpiresAt := '';
  ARevokedAt := '';
  Q := NewQuery('SELECT establishment_id, company_id, order_id, expires_at, revoked_at ' +
    'FROM order_tracking_tokens WHERE token_hash = :h');
  try
    Q.ParamByName('h').AsString := AHash;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      AEstablishmentId := Q.FieldByName('establishment_id').AsString;
      ACompanyId := Q.FieldByName('company_id').AsString;
      AOrderId := Q.FieldByName('order_id').AsString;
      AExpiresAt := Q.FieldByName('expires_at').AsString;
      ARevokedAt := Q.FieldByName('revoked_at').AsString;
    end;
  finally
    Q.Free;
  end;
end;

procedure TPublicPanelRepository.TouchTracking(const AHash, ANow: string);
begin
  FConnection.ExecSQL('UPDATE order_tracking_tokens SET last_used_at = :at WHERE token_hash = :h',
    [ANow, AHash]);
end;

function TPublicPanelRepository.ReadLogo(const ACompanyId: string; out AMediaType: string;
  out AContent: TBytes): Boolean;
var
  Q: TFDQuery;
begin
  AContent := nil;
  AMediaType := '';
  Q := NewQuery('SELECT media_type, content FROM company_logos WHERE company_id = :c');
  try
    Q.ParamByName('c').AsString := ACompanyId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      AMediaType := Q.FieldByName('media_type').AsString;
      AContent := Q.FieldByName('content').AsBytes;
    end;
  finally
    Q.Free;
  end;
end;

function TPublicPanelRepository.ReadAttempt(const AKey, AOrigin: string): TLoginAttempt;
var
  Q: TFDQuery;
begin
  Result := Default(TLoginAttempt);
  Q := NewQuery('SELECT window_start, failures, blocked_until FROM login_attempts ' +
    'WHERE identity_key = :k AND origin = :o');
  try
    Q.ParamByName('k').AsString := AKey;
    Q.ParamByName('o').AsString := AOrigin;
    Q.Open;
    if not Q.Eof then
    begin
      Result.WindowStart := Q.FieldByName('window_start').AsLargeInt;
      Result.Failures := Q.FieldByName('failures').AsInteger;
      Result.BlockedUntil := Q.FieldByName('blocked_until').AsLargeInt;
    end;
  finally
    Q.Free;
  end;
end;

procedure TPublicPanelRepository.SaveAttempt(const AKey, AOrigin: string;
  const AAttempt: TLoginAttempt);
begin
  FConnection.ExecSQL('UPDATE OR INSERT INTO login_attempts (identity_key, origin, window_start, failures, ' +
    'blocked_until) VALUES (:k, :o, :w, :f, :b) MATCHING (identity_key, origin)',
    [AKey, AOrigin, AAttempt.WindowStart, AAttempt.Failures, AAttempt.BlockedUntil]);
end;

procedure TPublicPanelRepository.ClearAttempt(const AKey, AOrigin: string);
begin
  FConnection.ExecSQL('DELETE FROM login_attempts WHERE identity_key = :k AND origin = :o', [AKey, AOrigin]);
end;

end.
