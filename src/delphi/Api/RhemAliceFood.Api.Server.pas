unit RhemAliceFood.Api.Server;

// Servidor HTTP (Indy, somente 127.0.0.1). Equivalente ao pipeline do ASP.NET:
// - /health (liveness do processo);
// - roteamento: o primeiro controller que reconhece a rota atende a requisição;
// - limites de cabeçalho/corpo antes de ler o corpo (ADR-0006);
// - conversão única de exceções em respostas JSON {"error","request_id"}.
// Os controllers são criados pela Composition Root (Bootstrap) e pertencem ao servidor.

interface

uses
  System.Generics.Collections, IdHeaderList, IdContext, IdCustomHTTPServer,
  RhemAliceFood.Api.Controllers.Base;

type
  TRhemAliceFoodApiServer = class
  private
    FPort: Word;
    FControllers: TObjectList<TApiController>;
    procedure ParseAuthentication(AContext: TIdContext; const AAuthType, AAuthData: string;
      var VUsername, VPassword: string; var VHandled: Boolean);
    procedure HeadersAvailable(AContext: TIdContext; const AUri: string;
      AHeaders: TIdHeaderList; var VContinueProcessing: Boolean);
    procedure Connected(AContext: TIdContext);
    procedure HandleRequest(AContext: TIdContext; ARequestInfo: TIdHTTPRequestInfo;
      AResponseInfo: TIdHTTPResponseInfo);
  public
    // O servidor passa a ser dono dos controllers recebidos (ordem = prioridade de rota).
    constructor Create(const APort: Word; const AControllers: array of TApiController);
    destructor Destroy; override;
    procedure Run;
  end;

implementation

uses
  System.SysUtils, System.JSON, IdHTTPServer,
  RhemAliceFood.Domain.Exceptions, RhemAliceFood.Domain.Rules.Resources,
  RhemAliceFood.Application.Services.Security, RhemAliceFood.Application.Services.Organization,
  RhemAliceFood.Application.Services.Records, RhemAliceFood.Api.Common,
  RhemAliceFood.Api.Controllers.Organization, FireDAC.Stan.Error;

constructor TRhemAliceFoodApiServer.Create(const APort: Word; const AControllers: array of TApiController);
var
  Controller: TApiController;
begin
  inherited Create;
  FControllers := TObjectList<TApiController>.Create(True);
  for Controller in AControllers do
    FControllers.Add(Controller);
  if APort = 0 then
    raise EArgumentOutOfRangeException.Create('A porta da API deve estar entre 1 e 65535.');
  FPort := APort;
end;

destructor TRhemAliceFoodApiServer.Destroy;
begin
  FControllers.Free;
  inherited;
end;

procedure TRhemAliceFoodApiServer.HandleRequest(AContext: TIdContext; ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo);
var
  Id: TGUID;
  RequestId: string;
  Controller: TApiController;

  procedure WriteError(const AStatus: Integer; const ACode: string);
  var
    ErrorBody: TJSONObject;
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
    for Controller in FControllers do
      if Controller.Handle(ARequestInfo, AResponseInfo, RequestId) then
        Exit;
    WriteError(404, 'not_found');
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
    on E: EDomainValidation do WriteError(422, E.Message);
    on E: EOrganizationForbidden do WriteError(403, E.Message);
    on E: EOrganizationNotFound do WriteError(404, 'not_found');
    on E: EDuplicateRecord do WriteError(409, E.Message);
    on E: EVersionConflict do WriteError(412, E.Message);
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
      // Somente tipo/código do driver: nunca SQL, parâmetros ou dados.
      WriteLn(ErrOutput, Format('%s %s kind=%d code=%d', [RequestId, E.ClassName, Ord(E.Kind), E.ErrorCode]));
      WriteError(500, 'internal_error');
    end;
    on E: Exception do
    begin
      // Não registrar corpo, credenciais nem conteúdo do banco.
      WriteLn(ErrOutput, RequestId + ' ' + E.ClassName);
      WriteError(500, 'internal_error');
    end;
  end;
end;

procedure TRhemAliceFoodApiServer.ParseAuthentication(AContext: TIdContext;
  const AAuthType, AAuthData: string; var VUsername, VPassword: string; var VHandled: Boolean);
begin
  // O esquema (Bearer) é validado pelos controllers, não pelo parser Basic do Indy.
  VUsername := '';
  VPassword := '';
  VHandled := True;
end;

procedure TRhemAliceFoodApiServer.HeadersAvailable(AContext: TIdContext;
  const AUri: string; AHeaders: TIdHeaderList; var VContinueProcessing: Boolean);
var
  LengthText, Path: string;
  Size, Limit: Int64;
begin
  VContinueProcessing := False;
  if AHeaders.Values['Transfer-Encoding'] <> '' then
    Exit;
  if (AHeaders.Values['X-HTTP-Method-Override'] <> '') or
    (AHeaders.Values['X-HTTP-Method'] <> '') or (AHeaders.Values['X-METHOD-OVERRIDE'] <> '') then
    Exit;
  LengthText := AHeaders.Values['Content-Length'];
  // Somente o upload de imagem de produto aceita corpo maior que 16 KiB.
  Limit := MaxJsonBytes;
  Path := AUri;
  if Pos('?', Path) > 0 then
    Path := Copy(Path, 1, Pos('?', Path) - 1);
  if Path.StartsWith('/v1/companies/') and Path.EndsWith('/images') then
    Limit := MaxImageUploadBytes;
  if (LengthText <> '') and
    (not TryStrToInt64(LengthText, Size) or (Size < 0) or (Size > Limit)) then
    Exit;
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
    HttpServer.OnCommandGet := HandleRequest;
    HttpServer.OnCommandOther := HandleRequest;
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
