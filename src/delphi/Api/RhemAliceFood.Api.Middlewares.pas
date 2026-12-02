unit RhemAliceFood.Api.Middlewares;

// Pipeline HTTP sobre o Horse (equivalente ao app.Use... do ASP.NET Core). Ordem:
//   1. Context   — contexto da requisição (Request ID, IP) e cabeçalhos comuns;
//   2. Errors    — exceções → {"error","request_id"} com o status do contrato;
//   3. Limits    — corpo por Content-Length (16 KiB; upload de imagem 720 000 B), sem
//                  Transfer-Encoding nem cabeçalhos de override de método;
//   4. Security  — Host permitido (DNS rebinding) e Origin/CORS configuráveis;
//   5. Static    — build do React (SPA) fora de /v1 e /health, quando WebRoot configurado; o
//                  certificado da CA interna (/rhemalice-food-ca.crt) e, com HTTPS ligado, o
//                  redirecionamento das páginas pedidas por HTTP na rede para a porta HTTPS;
//   6. Scope     — factories dos serviços da requisição (Composition Root).
// Finish (hook OnResponse) põe 404/405 do roteador no envelope JSON e grava a linha de log.
// Nenhum middleware contém regra de negócio. Autenticação, autorização e auditoria seguem
// nos serviços de aplicação, na mesma transação curta (ADR-0013).

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Application.Interfaces.ServerLog;

type
  TApiPolicy = record
    Port: Word;
    HttpsPort: Word; // 0 = sem HTTPS nativo
    AllowedHosts: TArray<string>;
    AllowedOrigins: TArray<string>;
    WebRoot: string;
    CaCertificateFile: string;
    TrustProxy: Boolean;
  end;

  TScopeRegistrar = reference to procedure(const ARequest: THorseRequest);

  TApiPipeline = class
  private
    FPolicy: TApiPolicy;
    FLog: IServerLog;
    FScope: TScopeRegistrar;
    function RemoteIp(const ARequest: THorseRequest): string;
    function IsApiPath(const APath: string): Boolean;
    function HostAllowed(const AHost: string): Boolean;
    function OriginAllowed(const ARequest: THorseRequest; const AOrigin: string; out ACrossOrigin: Boolean): Boolean;
    procedure HandleException(const E: Exception; const ARequest: THorseRequest; const AResponse: THorseResponse);
  public
    constructor Create(const APolicy: TApiPolicy; const ALog: IServerLog; const AScope: TScopeRegistrar);
    procedure Context(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    procedure Errors(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    procedure Limits(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    procedure Security(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    procedure StaticFiles(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    procedure Scope(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    // Hook OnResponse do Horse: roda após toda a cadeia (inclusive o 404/405 do roteador).
    procedure Finish(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    // Registra os middlewares acima no Horse, na ordem documentada.
    procedure Install;
  end;

const
  CaCertificatePath = '/rhemalice-food-ca.crt';

// Tipo de conteúdo dos arquivos publicados (independente da tabela MIME do Horse).
function StaticMediaType(const AExtension: string): string;

implementation

uses
  Winapi.Windows, System.IOUtils, System.StrUtils, FireDAC.Stan.Error, FireDAC.Stan.Intf,
  RhemAliceFood.Api.HttpSys,
  RhemAliceFood.Domain.Exceptions, RhemAliceFood.Domain.Rules.Resources,
  RhemAliceFood.Application.Services.Security, RhemAliceFood.Application.Services.Organization,
  RhemAliceFood.Application.Services.Records, RhemAliceFood.Api.Common,
  RhemAliceFood.Api.RequestContext, RhemAliceFood.Api.Controllers.Organization,
  RhemAliceFood.Api.Controllers.Fiscal, RhemAliceFood.Application.Services.FiscalSettings,
  RhemAliceFood.Application.Services.Orders, RhemAliceFood.Application.Services.FiscalDocuments,
  RhemAliceFood.Application.Services.Cash, RhemAliceFood.Application.Services.TableTerminals,
  RhemAliceFood.Api.Controllers.TableTerminals;

function StaticMediaType(const AExtension: string): string;
var
  Extension: string;
begin
  Extension := LowerCase(AExtension);
  if (Extension = '.js') or (Extension = '.mjs') then Result := 'text/javascript; charset=utf-8'
  else if Extension = '.css' then Result := 'text/css; charset=utf-8'
  else if Extension = '.html' then Result := 'text/html; charset=utf-8'
  else if Extension = '.webmanifest' then Result := 'application/manifest+json'
  else if (Extension = '.json') or (Extension = '.map') then Result := 'application/json'
  else if Extension = '.svg' then Result := 'image/svg+xml'
  else if Extension = '.png' then Result := 'image/png'
  else if (Extension = '.jpg') or (Extension = '.jpeg') then Result := 'image/jpeg'
  else if Extension = '.webp' then Result := 'image/webp'
  else if Extension = '.ico' then Result := 'image/x-icon'
  else if Extension = '.woff2' then Result := 'font/woff2'
  else if Extension = '.woff' then Result := 'font/woff'
  else if Extension = '.txt' then Result := 'text/plain; charset=utf-8'
  else if Extension = '.crt' then Result := 'application/x-x509-ca-cert'
  else Result := 'application/octet-stream';
end;

constructor TApiPipeline.Create(const APolicy: TApiPolicy; const ALog: IServerLog; const AScope: TScopeRegistrar);
begin
  inherited Create;
  FPolicy := APolicy;
  FLog := ALog;
  FScope := AScope;
end;

procedure TApiPipeline.Install;
begin
  THorse.Use(Context);
  THorse.Use(Errors);
  THorse.Use(Limits);
  THorse.Use(Security);
  THorse.Use(StaticFiles);
  THorse.Use(Scope);
  THorse.AddOnResponse(Finish);
end;

function TApiPipeline.IsApiPath(const APath: string): Boolean;
begin
  Result := (APath = '/health') or (APath = '/v1') or APath.StartsWith('/v1/');
end;

function TApiPipeline.RemoteIp(const ARequest: THorseRequest): string;
var
  Forwarded: TArray<string>;
begin
  Result := ARequest.RawWebRequest.RemoteAddr;
  if FPolicy.TrustProxy then
  begin
    // O reverse proxy confiável acrescenta o cliente ao fim da lista.
    Forwarded := Header(ARequest, 'X-Forwarded-For').Split([',']);
    if Length(Forwarded) > 0 then
      Result := Trim(Forwarded[High(Forwarded)]);
  end;
end;

procedure TApiPipeline.Context(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Context_: TApiRequestContext;
  Path: string;
begin
  // HTTPS: TLS no próprio HTTP.sys ou, só com TrustProxy, o protocolo informado pelo proxy.
  Context_ := TApiRequestContext.Create(RemoteIp(Req), RequestIsTls(Req) or
    (FPolicy.TrustProxy and SameText(Header(Req, 'X-Forwarded-Proto'), 'https')));
  Req.Services.Add(TApiRequestContext, Context_, True);
  Path := Req.RawWebRequest.PathInfo;
  Res.AddHeader('X-Request-ID', Context_.RequestId);
  if IsApiPath(Path) then
    Res.AddHeader('Cache-Control', 'no-store');
  Next;
end;

procedure TApiPipeline.Finish(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Context_: TApiRequestContext;
begin
  Context_ := TApiRequestContext(Req.Services.Resolve(TApiRequestContext));
  if Context_ = nil then
    Exit;
  // O roteador do Horse responde rota inexistente/método não registrado em texto puro,
  // depois da cadeia de middlewares; aqui saem no envelope JSON do contrato. Os 404/405
  // da própria API já são JSON e são reescritos de forma idêntica.
  if Res.Status = 404 then
    WriteError(Res, 404, 'not_found', Context_.RequestId)
  else if Res.Status = 405 then
    WriteError(Res, 405, 'method_not_allowed', Context_.RequestId);
  // Somente método, caminho (sem query), status, duração, request ID e IP.
  FLog.Request(Format('%s %s %d %dms rid=%s ip=%s', [Req.RawWebRequest.Method, Req.RawWebRequest.PathInfo,
    Res.Status, GetTickCount64 - Context_.StartedAt, Context_.RequestId, Context_.RemoteIp]));
end;

procedure TApiPipeline.HandleException(const E: Exception; const ARequest: THorseRequest;
  const AResponse: THorseResponse);
var
  RequestId: string;

  procedure Fail(const AStatus: Integer; const ACode: string);
  begin
    WriteError(AResponse, AStatus, ACode, RequestId);
  end;

begin
  RequestId := TApiRequestContext.Current(ARequest).RequestId;
  if E is ESignInDenied then
  begin
    AResponse.AddHeader('WWW-Authenticate', 'Bearer');
    Fail(401, 'invalid_credentials');
  end
  else if E is ESessionDenied then
  begin
    AResponse.AddHeader('WWW-Authenticate', 'Bearer');
    Fail(401, 'invalid_session');
  end
  else if E is ESignInThrottled then
  begin
    AResponse.AddHeader('Retry-After', IntToStr(ESignInThrottled(E).RetryAfter));
    Fail(429, 'login_temporarily_limited');
  end
  else if E is ESecurityBusy then
  begin
    AResponse.AddHeader('Retry-After', '1');
    Fail(503, 'security_busy');
  end
  else if E is ETerminalDenied then
  begin
    // Credencial do tablet ausente ou revogada: apaga o cookie; o tablet volta ao pareamento.
    ClearTerminalCookie(ARequest, AResponse);
    Fail(401, 'invalid_terminal');
  end
  else if E is EPairingThrottled then
  begin
    AResponse.AddHeader('Retry-After', IntToStr(EPairingThrottled(E).RetryAfter));
    Fail(429, 'pairing_temporarily_limited');
  end
  else if E is EPairingRejected then Fail(422, E.Message)
  else if E is EAttendanceThrottled then
  begin
    AResponse.AddHeader('Retry-After', IntToStr(EAttendanceThrottled(E).RetryAfter));
    Fail(429, 'attendance_temporarily_limited');
  end
  else if E is EAttendanceRejected then Fail(422, E.Message)
  else if E is ETerminalConflict then Fail(409, E.Message)
  else if E is ESecurityValidation then Fail(422, E.Message)
  else if E is EBootstrapUnavailable then Fail(409, E.Message)
  else if E is ETabletLineRejected then
    // Fase 9.4: linha do carrinho recusada; o tablet aponta o item pelo índice.
    WriteTabletLineError(AResponse, E.Message, ETabletLineRejected(E).Index, RequestId)
  else if E is EDomainValidation then Fail(422, E.Message)
  else if E is EOrganizationForbidden then Fail(403, E.Message)
  else if E is EOrganizationNotFound then Fail(404, 'not_found')
  else if E is EDuplicateRecord then Fail(409, E.Message)
  else if E is EVersionConflict then Fail(412, E.Message)
  else if E is EOrganizationBadRequest then Fail(400, E.Message)
  else if E is EOrganizationPreconditionRequired then Fail(428, E.Message)
  else if E is EResourceValidation then Fail(422, E.Message)
  else if E is EAccessForbidden then Fail(403, 'permission_denied')
  else if E is EApiForbidden then Fail(403, E.Message)
  else if E is ERecordNotFound then Fail(404, 'not_found')
  else if E is EApiNotFound then Fail(404, 'not_found')
  else if E is ERecordDuplicate then Fail(409, E.Message)
  else if E is ERecordConflict then Fail(412, 'version_conflict')
  else if E is EApiBadRequest then Fail(400, E.Message)
  else if E is EApiPreconditionRequired then Fail(428, E.Message)
  else if E is EFiscalPreconditionRequired then Fail(428, E.Message)
  else if E is EOrderConflict then Fail(409, E.Message)
  else if E is ECashConflict then Fail(409, E.Message)
  else if E is EFiscalEventRejected then Fail(422, E.Message)
  else if E is EFiscalBuildFailed then Fail(422, 'fiscal_build_failed')
  else if E is EFiscalProviderUnavailable then
  begin
    // Detalhe técnico (SEFAZ/TLS/tempo) só no log; nunca contém certificado, senha ou CSC.
    FLog.Error(Format('%s fiscal_provider_unavailable: %s', [RequestId, EFiscalProviderUnavailable(E).Detail]));
    Fail(502, 'fiscal_provider_unavailable');
  end
  else if E is EApiUnsupportedMedia then Fail(415, E.Message)
  else if E is EApiMethodNotAllowed then Fail(405, E.Message)
  else if E is EApiPayloadTooLarge then Fail(413, E.Message)
  else if (E is EFDDBEngineException) and (EFDDBEngineException(E).Kind in [ekRecordLocked, ekServerGone]) then
  begin
    // Banco temporariamente ocupado/indisponível: o cliente pode repetir; não é erro interno.
    FLog.Error(Format('%s %s kind=%d code=%d', [RequestId, E.ClassName,
      Ord(EFDDBEngineException(E).Kind), EFDDBEngineException(E).ErrorCode]));
    AResponse.AddHeader('Retry-After', '1');
    Fail(503, 'database_busy');
  end
  else if E is EFDDBEngineException then
  begin
    // Somente tipo/código do driver: nunca SQL, parâmetros ou dados.
    FLog.Error(Format('%s %s kind=%d code=%d', [RequestId, E.ClassName,
      Ord(EFDDBEngineException(E).Kind), EFDDBEngineException(E).ErrorCode]));
    Fail(500, 'internal_error');
  end
  else if E is EFDException then
  begin
    // Erro do FireDAC fora do driver (parâmetro, comando): só o código numérico.
    FLog.Error(Format('%s %s fdcode=%d', [RequestId, E.ClassName, EFDException(E).FDCode]));
    Fail(500, 'internal_error');
  end
  else
  begin
    // Não registrar corpo, credenciais nem conteúdo do banco.
    FLog.Error(RequestId + ' ' + E.ClassName);
    Fail(500, 'internal_error');
  end;
end;

procedure TApiPipeline.Errors(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  try
    Next;
  except
    on E: Exception do
      HandleException(E, Req, Res);
  end;
end;

procedure TApiPipeline.Limits(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  LengthText, Path: string;
  Size, Limit: Int64;
begin
  if Header(Req, 'Transfer-Encoding') <> '' then
    raise EApiBadRequest.Create('invalid_body');
  if (Header(Req, 'X-HTTP-Method-Override') <> '') or (Header(Req, 'X-HTTP-Method') <> '') or
    (Header(Req, 'X-METHOD-OVERRIDE') <> '') then
    raise EApiBadRequest.Create('method_override_not_allowed');
  // Uploads de imagens, logotipos e certificados aceitam corpo maior que 16 KiB.
  Limit := MaxJsonBytes;
  Path := Req.RawWebRequest.PathInfo;
  if Path.StartsWith('/v1/companies/') and
    (Path.EndsWith('/images') or Path.EndsWith('/logo')) then
    Limit := MaxImageUploadBytes;
  if Path.StartsWith('/v1/establishments/') and Path.EndsWith('/fiscal-settings/certificate') then
    Limit := MaxCertificateUploadBytes;
  LengthText := Header(Req, 'Content-Length');
  if (LengthText <> '') and (not TryStrToInt64(LengthText, Size) or (Size < 0)) then
    raise EApiBadRequest.Create('invalid_body');
  if (LengthText <> '') and (Size > Limit) then
    raise EApiPayloadTooLarge.Create('payload_too_large');
  Next;
end;

function TApiPipeline.HostAllowed(const AHost: string): Boolean;
var
  Name, Port: string;
  Separator: Integer;
begin
  Name := LowerCase(Trim(AHost));
  Port := '';
  if Name.StartsWith('[') then
    Exit(MatchStr('*', FPolicy.AllowedHosts)); // IPv6 literal: somente com '*'
  Separator := Name.LastIndexOf(':');
  if Separator >= 0 then
  begin
    Port := Name.Substring(Separator + 1);
    Name := Name.Substring(0, Separator);
  end;
  // Porta: a do servidor (HTTP ou HTTPS) ou ausente (porta padrão, inclusive atrás de reverse proxy).
  if (Port <> '') and (Port <> IntToStr(FPolicy.Port)) and
    ((FPolicy.HttpsPort = 0) or (Port <> IntToStr(FPolicy.HttpsPort))) and not FPolicy.TrustProxy then
    Exit(False);
  Result := (Name <> '') and (MatchStr(Name, FPolicy.AllowedHosts) or MatchStr('*', FPolicy.AllowedHosts));
end;

function TApiPipeline.OriginAllowed(const ARequest: THorseRequest; const AOrigin: string;
  out ACrossOrigin: Boolean): Boolean;
var
  Scheme: string;
begin
  ACrossOrigin := MatchStr(LowerCase(AOrigin), FPolicy.AllowedOrigins);
  if ACrossOrigin then
    Exit(True);
  // Mesma origem: o React publicado por este servidor (POST do navegador envia Origin).
  Scheme := 'http';
  if TApiRequestContext.Current(ARequest).Secure then
    Scheme := 'https';
  Result := (FPolicy.WebRoot <> '') and
    SameText(AOrigin, Scheme + '://' + Header(ARequest, 'Host'));
end;

procedure TApiPipeline.Security(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Path, Origin: string;
  CrossOrigin: Boolean;
begin
  Path := Req.RawWebRequest.PathInfo;
  if Path = '/health' then
  begin
    Next;
    Exit;
  end;
  Origin := Header(Req, 'Origin');
  if (Origin <> '') and IsApiPath(Path) then
  begin
    if not OriginAllowed(Req, Origin, CrossOrigin) then
      raise EApiForbidden.Create('browser_integration_not_enabled');
    // Autoatendimento (cookie do terminal): somente a mesma origem, nunca AllowedOrigins.
    if CrossOrigin and Path.StartsWith('/v1/tablet/') then
      raise EApiForbidden.Create('cross_origin_not_allowed');
    if CrossOrigin then
    begin
      Res.AddHeader('Access-Control-Allow-Origin', Origin);
      Res.AddHeader('Vary', 'Origin');
      Res.AddHeader('Access-Control-Expose-Headers', 'ETag, Location, X-Request-ID, Retry-After');
      if SameText(Req.RawWebRequest.Method, 'OPTIONS') and
        (Header(Req, 'Access-Control-Request-Method') <> '') then
      begin
        Res.AddHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE');
        Res.AddHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type, If-Match');
        Res.AddHeader('Access-Control-Max-Age', '600');
        WriteNoContent(Res);
        Exit;
      end;
    end;
  end;
  if not HostAllowed(Header(Req, 'Host')) then
    raise EApiBadRequest.Create('invalid_host');
  Next;
end;

procedure TApiPipeline.StaticFiles(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Path, Relative, FullPath, Name, Ip, Target: string;
  Method: string;
  Separator: Integer;
begin
  Path := Req.RawWebRequest.PathInfo;
  Method := Req.RawWebRequest.Method;
  if IsApiPath(Path) or not (SameText(Method, 'GET') or SameText(Method, 'HEAD')) then
  begin
    Next;
    Exit;
  end;
  // Certificado público da CA interna (Fase 9.6): o tablet o baixa por HTTP para instalar e
  // passar a confiar no HTTPS. Nunca é o certificado fiscal; não contém chave privada.
  if SameText(Path, CaCertificatePath) and (FPolicy.CaCertificateFile <> '') and
    TFile.Exists(FPolicy.CaCertificateFile) then
  begin
    Res.AddHeader('Cache-Control', 'no-cache');
    Res.AddHeader('X-Content-Type-Options', 'nosniff');
    Res.AddHeader('Content-Disposition', 'attachment; filename="rhemalice-food-ca.crt"');
    Res.SendFile(FPolicy.CaCertificateFile, StaticMediaType('.crt'));
    Exit;
  end;
  if FPolicy.WebRoot = '' then
  begin
    Next;
    Exit;
  end;
  // Com HTTPS ligado, páginas pedidas por HTTP de outro dispositivo vão para a porta HTTPS
  // (Service Worker, instalação da PWA e cookie Secure só funcionam em HTTPS). O próprio
  // servidor (loopback) continua com HTTP.
  Ip := TApiRequestContext.Current(Req).RemoteIp;
  if (FPolicy.HttpsPort <> 0) and not TApiRequestContext.Current(Req).Secure and
    (Ip <> '127.0.0.1') and (Ip <> '::1') then
  begin
    Name := Header(Req, 'Host');
    Separator := Name.LastIndexOf(':');
    if (Separator >= 0) and not Name.EndsWith(']') then
      Name := Name.Substring(0, Separator);
    Target := Format('https://%s:%d%s', [Name, FPolicy.HttpsPort, Path]);
    if Req.RawWebRequest.Query <> '' then
      Target := Target + '?' + Req.RawWebRequest.Query;
    Res.AddHeader('Location', Target);
    Res.AddHeader('Cache-Control', 'no-cache');
    Res.Status(308).Send('');
    Exit;
  end;
  Relative := Path.Substring(1).Replace('/', PathDelim);
  // Sem travessia de diretório, fluxos alternativos (:) nem caminhos absolutos.
  if (Pos('..', Relative) > 0) or (Pos(':', Relative) > 0) or (Pos(#0, Relative) > 0) or
    Relative.StartsWith(PathDelim) or (Pos(PathDelim + PathDelim, Relative) > 0) then
    raise EApiNotFound.Create('not_found');
  FullPath := TPath.GetFullPath(TPath.Combine(FPolicy.WebRoot, Relative));
  if not FullPath.StartsWith(FPolicy.WebRoot, True) then
    raise EApiNotFound.Create('not_found');
  if (Relative = '') or not TFile.Exists(FullPath) then
  begin
    // Arquivo com extensão inexistente é 404; demais rotas são da SPA (index.html).
    if (Relative <> '') and (TPath.GetExtension(Relative) <> '') then
      raise EApiNotFound.Create('not_found');
    FullPath := TPath.Combine(FPolicy.WebRoot, 'index.html');
    if not TFile.Exists(FullPath) then
      raise EApiNotFound.Create('not_found');
    Res.AddHeader('Cache-Control', 'no-cache');
  end
  else if Relative.StartsWith('assets' + PathDelim) then
    // Vite gera nomes com hash: conteúdo imutável.
    Res.AddHeader('Cache-Control', 'public, max-age=31536000, immutable')
  else
    Res.AddHeader('Cache-Control', 'no-cache');
  Res.AddHeader('X-Content-Type-Options', 'nosniff');
  // Tabela própria: a do Horse não conhece .webmanifest e mapeia .json para o formato do FireDAC.
  Res.SendFile(FullPath, StaticMediaType(TPath.GetExtension(FullPath)));
end;

procedure TApiPipeline.Scope(Req: THorseRequest; Res: THorseResponse; Next: TProc);
begin
  FScope(Req);
  Next;
end;

end.
