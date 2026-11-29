unit RhemAliceFood.ApiServer;

interface

uses
  IdHeaderList,
  IdContext,
  IdCustomHTTPServer,
  RhemAliceFood.Application.Security, RhemAliceFood.Application.Organization,
  RhemAliceFood.Application.Access, RhemAliceFood.Application.Records,
  RhemAliceFood.Api.Organization, RhemAliceFood.Api.Access, RhemAliceFood.Api.Records;

type
  TRhemAliceFoodApiServer = class
  private
    FPort: Word;
    FSecurityFactory: ISecurityServiceFactory;
    FOrganizationAdapter: TOrganizationHttpAdapter;
    FAccessAdapter: TAccessHttpAdapter;
    FRecordsAdapter: TRecordsHttpAdapter;
    procedure ParseAuthentication(AContext: TIdContext; const AAuthType, AAuthData: string;
      var VUsername, VPassword: string; var VHandled: Boolean);
    procedure HeadersAvailable(AContext: TIdContext; const AUri: string;
      AHeaders: TIdHeaderList; var VContinueProcessing: Boolean);
    procedure Connected(AContext: TIdContext);
    procedure HandleGet(
      AContext: TIdContext;
      ARequestInfo: TIdHTTPRequestInfo;
      AResponseInfo: TIdHTTPResponseInfo);

  public
    constructor Create(const APort: Word; const ASecurityFactory: ISecurityServiceFactory = nil;
      const AOrganizationFactory: IOrganizationServiceFactory = nil;
      const AAccessFactory: IAccessServiceFactory = nil;
      const ARecordFactory: IRecordServiceFactory = nil);
    destructor Destroy; override;
    procedure Run;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.DateUtils,
  System.JSON,
  RhemAliceFood.Domain.Organization,
  RhemAliceFood.Domain.Resources,
  RhemAliceFood.Api.Common,
  FireDAC.Stan.Error,
  IdHTTPServer;

procedure TRhemAliceFoodApiServer.HandleGet(
  AContext: TIdContext;
  ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo);
var
  Id: TGUID;
  RequestId: string;
  ErrorBody: TJSONObject;
  Service: TSecurityService;
  Json, Value: TJSONValue;
  Body: TJSONObject;
  TextStream: TStringStream;
  Login, Password, Token, Authorization, ContentType: string;
  Issued: TIssuedSession;
  Identity: TSessionIdentity;
  Separator: Integer;

  procedure WriteError(const AStatus: Integer; const ACode: string);
  begin
    AResponseInfo.ResponseNo := AStatus;
    ErrorBody := TJSONObject.Create;
    try
      ErrorBody.AddPair('error', ACode);
      ErrorBody.AddPair('request_id', RequestId);
      AResponseInfo.ContentText := ErrorBody.ToJSON;
    finally
      ErrorBody.Free;
    end;
  end;

  procedure WriteObject(const AStatus: Integer; const ABody: TJSONObject);
  begin
    try
      AResponseInfo.ResponseNo := AStatus;
      AResponseInfo.ContentText := ABody.ToJSON;
    finally ABody.Free; end;
  end;
begin
  CreateGUID(Id);
  RequestId := GUIDToString(Id);
  AResponseInfo.ContentType := 'application/json; charset=utf-8';
  AResponseInfo.CustomHeaders.Values['X-Request-ID'] := RequestId;
  AResponseInfo.CustomHeaders.Values['Cache-Control'] := 'no-store';
  try
    if ARequestInfo.Document = '/health' then
    begin
      if ARequestInfo.Command <> 'GET' then
      begin
        AResponseInfo.CustomHeaders.Values['Allow'] := 'GET';
        WriteError(405, 'method_not_allowed');
      end
      else
      begin
        AResponseInfo.ResponseNo := 200;
        AResponseInfo.ContentText := '{"status":"ok"}';
      end;
      Exit;
    end;
    if (FOrganizationAdapter <> nil) and FOrganizationAdapter.Handle(ARequestInfo, AResponseInfo, RequestId) then Exit;
    if (FAccessAdapter <> nil) and FAccessAdapter.Handle(ARequestInfo, AResponseInfo, RequestId) then Exit;
    if (FRecordsAdapter <> nil) and FRecordsAdapter.Handle(ARequestInfo, AResponseInfo, RequestId) then Exit;
    if (ARequestInfo.Document <> '/v1/sessions') and
      (ARequestInfo.Document <> '/v1/sessions/current') then
    begin WriteError(404, 'not_found'); Exit; end;
    // Browser integration is deliberately not enabled by a desktop Bearer endpoint.
    if ARequestInfo.RawHeaders.Values['Origin'] <> '' then
    begin WriteError(403, 'browser_integration_not_enabled'); Exit; end;
    if not SameText(ARequestInfo.Host, Format('127.0.0.1:%d', [FPort])) and
      not ((FPort = 80) and SameText(ARequestInfo.Host, '127.0.0.1')) then
    begin WriteError(400, 'invalid_host'); Exit; end;
    if FSecurityFactory = nil then
    begin WriteError(503, 'security_unavailable'); Exit; end;
    Service := FSecurityFactory.CreateService;
    try
      if ARequestInfo.Document = '/v1/sessions' then
      begin
        if ARequestInfo.Command <> 'POST' then
        begin
          AResponseInfo.CustomHeaders.Values['Allow'] := 'POST';
          WriteError(405, 'method_not_allowed'); Exit;
        end;
        ContentType := ARequestInfo.ContentType;
        Separator := Pos(';', ContentType);
        if Separator > 0 then ContentType := Copy(ContentType, 1, Separator - 1);
        if not SameText(Trim(ContentType), 'application/json') then
        begin WriteError(415, 'json_required'); Exit; end;
        if (ARequestInfo.PostStream = nil) or (ARequestInfo.PostStream.Size > 16384) then
        begin WriteError(400, 'invalid_body'); Exit; end;
        TextStream := TStringStream.Create('', TEncoding.UTF8);
        try
          ARequestInfo.PostStream.Position := 0;
          TextStream.CopyFrom(ARequestInfo.PostStream, 0);
          Json := TJSONObject.ParseJSONValue(TextStream.DataString);
        finally TextStream.Free; end;
        try
          if not (Json is TJSONObject) then
          begin WriteError(400, 'invalid_json'); Exit; end;
          if TJSONObject(Json).Count <> 2 then
          begin WriteError(400, 'invalid_fields'); Exit; end;
          Value := TJSONObject(Json).GetValue('login');
          if not (Value is TJSONString) then
          begin WriteError(400, 'invalid_login'); Exit; end;
          Login := Value.Value;
          Value := TJSONObject(Json).GetValue('password');
          if not (Value is TJSONString) then
          begin WriteError(400, 'invalid_password'); Exit; end;
          Password := Value.Value;
          Issued := Service.SignIn(Login, Password, ARequestInfo.RemoteIP, RequestId);
        finally Json.Free; Password := ''; end;
        Body := TJSONObject.Create;
        Body.AddPair('token', Issued.Token);
        Body.AddPair('expires_at', DateToISO8601(UnixToDateTime(Issued.ExpiresAt, True), True));
        Body.AddPair('idle_timeout_seconds', TJSONNumber.Create(Issued.IdleSeconds));
        WriteObject(201, Body);
      end
      else
      begin
        Authorization := ARequestInfo.RawHeaders.Values['Authorization'];
        Token := '';
        if SameText(Copy(Authorization, 1, 7), 'Bearer ') then Token := Copy(Authorization, 8, MaxInt);
        if ARequestInfo.Command = 'GET' then
        begin
          Identity := Service.Authenticate(Token, ARequestInfo.RemoteIP, RequestId);
          Body := TJSONObject.Create;
          Body.AddPair('id', Identity.UserId); Body.AddPair('login', Identity.Login);
          Body.AddPair('display_name', Identity.DisplayName);
          WriteObject(200, Body);
        end
        else if ARequestInfo.Command = 'DELETE' then
        begin
          Service.SignOut(Token, ARequestInfo.RemoteIP, RequestId);
          AResponseInfo.ResponseNo := 204; AResponseInfo.ContentText := '';
        end
        else
        begin
          AResponseInfo.CustomHeaders.Values['Allow'] := 'GET, DELETE';
          WriteError(405, 'method_not_allowed');
        end;
      end;
    finally Service.Free; end;
  except
    on E: ESignInDenied do
    begin
      AResponseInfo.CustomHeaders.Values['WWW-Authenticate'] := 'Bearer';
      WriteError(401, 'invalid_credentials');
    end;
    on E: ESessionDenied do
    begin
      AResponseInfo.CustomHeaders.Values['WWW-Authenticate'] := 'Bearer';
      WriteError(401, 'invalid_session');
    end;
    on E: ESignInThrottled do
    begin
      AResponseInfo.CustomHeaders.Values['Retry-After'] := IntToStr(E.RetryAfter);
      WriteError(429, 'login_temporarily_limited');
    end;
    on E: ESecurityBusy do
    begin
      AResponseInfo.CustomHeaders.Values['Retry-After'] := '1';
      WriteError(503, 'security_busy');
    end;
    on E: ESecurityValidation do WriteError(422, E.Message);
    on E: EOrganizationValidation do WriteError(422, E.Message);
    on E: EOrganizationForbidden do WriteError(403, E.Message);
    on E: EOrganizationNotFound do WriteError(404, 'not_found');
    on E: EOrganizationDuplicate do WriteError(409, E.Message);
    on E: EOrganizationConflict do WriteError(412, E.Message);
    on E: EOrganizationBadRequest do WriteError(400, E.Message);
    on E: EOrganizationPreconditionRequired do WriteError(428, E.Message);
    on E: EResourceValidation do WriteError(422, E.Message);
    on E: EAccessForbidden do WriteError(403, 'permission_denied');
    on E: EApiForbidden do WriteError(403, E.Message);
    on E: ERecordNotFound do WriteError(404, 'not_found');
    on E: ERecordDuplicate do WriteError(409, E.Message);
    on E: ERecordConflict do WriteError(412, 'version_conflict');
    on E: EApiBadRequest do WriteError(400, E.Message);
    on E: EApiPreconditionRequired do WriteError(428, E.Message);
    on E: EApiUnsupportedMedia do WriteError(415, E.Message);
    on E: EApiMethodNotAllowed do WriteError(405, E.Message);
    on E: EFDDBEngineException do
    begin
      // Only the engine error kind/code: never SQL text, parameters or row data.
      WriteLn(ErrOutput, Format('%s %s kind=%d code=%d', [RequestId, E.ClassName, Ord(E.Kind), E.ErrorCode]));
      WriteError(500, 'internal_error');
    end;
    on E: Exception do
    begin
      // Do not log request bodies, credentials, or database contents.
      WriteLn(ErrOutput, RequestId + ' ' + E.ClassName);
      WriteError(500, 'internal_error');
    end;
  end;
end;

constructor TRhemAliceFoodApiServer.Create(const APort: Word; const ASecurityFactory: ISecurityServiceFactory;
  const AOrganizationFactory: IOrganizationServiceFactory; const AAccessFactory: IAccessServiceFactory;
  const ARecordFactory: IRecordServiceFactory);
begin
  inherited Create;
  if APort = 0 then
    raise EArgumentOutOfRangeException.Create('A porta da API deve estar entre 1 e 65535.');

  FPort := APort;
  FSecurityFactory := ASecurityFactory;
  if AOrganizationFactory <> nil then
    FOrganizationAdapter := TOrganizationHttpAdapter.Create(AOrganizationFactory, ASecurityFactory, APort);
  if AAccessFactory <> nil then FAccessAdapter := TAccessHttpAdapter.Create(AAccessFactory, APort);
  if ARecordFactory <> nil then FRecordsAdapter := TRecordsHttpAdapter.Create(ARecordFactory, APort);
end;

destructor TRhemAliceFoodApiServer.Destroy;
begin
  FRecordsAdapter.Free;
  FAccessAdapter.Free;
  FOrganizationAdapter.Free;
  inherited;
end;

procedure TRhemAliceFoodApiServer.ParseAuthentication(AContext: TIdContext;
  const AAuthType, AAuthData: string; var VUsername, VPassword: string; var VHandled: Boolean);
begin
  // Scheme validation belongs to the adapter, not Indy's Basic-only parser.
  VUsername := ''; VPassword := ''; VHandled := True;
end;

procedure TRhemAliceFoodApiServer.HeadersAvailable(AContext: TIdContext;
  const AUri: string; AHeaders: TIdHeaderList; var VContinueProcessing: Boolean);
var LengthText, Path: string; Size, Limit: Int64;
begin
  VContinueProcessing := False;
  if AHeaders.Values['Transfer-Encoding'] <> '' then Exit;
  if (AHeaders.Values['X-HTTP-Method-Override'] <> '') or
    (AHeaders.Values['X-HTTP-Method'] <> '') or (AHeaders.Values['X-METHOD-OVERRIDE'] <> '') then Exit;
  LengthText := AHeaders.Values['Content-Length'];
  // Somente o upload de imagem de produto aceita corpo maior que 16 KiB.
  Limit := MaxJsonBytes;
  Path := AUri;
  if Pos('?', Path) > 0 then Path := Copy(Path, 1, Pos('?', Path) - 1);
  if Path.StartsWith('/v1/companies/') and Path.EndsWith('/images') then Limit := MaxImageUploadBytes;
  if (LengthText <> '') and
    (not TryStrToInt64(LengthText, Size) or (Size < 0) or (Size > Limit)) then Exit;
  VContinueProcessing := True;
end;

procedure TRhemAliceFoodApiServer.Connected(AContext: TIdContext);
begin
  AContext.Connection.IOHandler.ReadTimeout := 5000;
  AContext.Connection.IOHandler.MaxLineLength := 8192;
end;

procedure TRhemAliceFoodApiServer.Run;
var
  HttpServer: TIdHTTPServer;
begin
  HttpServer := TIdHTTPServer.Create(nil);
  try
    HttpServer.Bindings.Add.IP := '127.0.0.1';
    HttpServer.Bindings[0].Port := FPort;
    HttpServer.OnCommandGet := HandleGet;
    HttpServer.OnCommandOther := HandleGet;
    HttpServer.OnParseAuthentication := ParseAuthentication;
    HttpServer.OnHeadersAvailable := HeadersAvailable;
    HttpServer.OnConnect := Connected;
    HttpServer.MaximumHeaderLineCount := 64;
    HttpServer.MaxConnections := 32;
    HttpServer.SessionState := False;
    HttpServer.Active := True;
    WriteLn(Format('API local ativa em http://127.0.0.1:%d.', [FPort]));
    WriteLn('Pressione Enter para encerrar.');
    ReadLn;
    HttpServer.Active := False;
  finally
    HttpServer.Free;
  end;
end;

end.
