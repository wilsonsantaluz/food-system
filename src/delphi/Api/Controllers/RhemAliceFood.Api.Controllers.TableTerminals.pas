unit RhemAliceFood.Api.Controllers.TableTerminals;

// Terminais de autoatendimento (Fase 9.2).
//
// Administração (token Bearer; terminals.read / terminals.write, escopo filial):
//   GET  /v1/establishments/{e}/table-terminals[?q=&active=&room_id=&table_id=&page=&page_size=]
//   POST /v1/establishments/{e}/table-terminals              {name, table_id, active?}
//   GET  /v1/establishments/{e}/table-terminals/{id}         (ETag = versão)
//   PUT  /v1/establishments/{e}/table-terminals/{id}         If-Match {name, table_id, active}
//   POST .../table-terminals/{id}/pairing-code               código de uso único (10 min)
//   POST .../table-terminals/{id}/revoke                     revoga a credencial do aparelho
//
// Tablet (cookie HttpOnly rf_terminal, Path=/v1/tablet; sem token, sem ids do cliente):
//   POST /v1/tablet/pairing   {code}   consome o código e grava o cookie   (exige X-RhemAlice-Terminal)
//   GET  /v1/tablet/terminal           empresa, filial e mesa autorizadas (401 = parear de novo)
//   GET  /v1/tablet/logo               logotipo da empresa do terminal
//
// Transporte: Secure no cookie quando a requisição chegou por HTTPS (proxy confiável com
// X-Forwarded-Proto=https). HTTP simples só do próprio servidor (loopback, inclusive o proxy do
// Vite) ou com TabletAllowHttp=true explícito (rede local antes da Fase 9.6).
// CSRF: SameSite=Strict, escrita só com o cabeçalho X-RhemAlice-Terminal (formulário de outro
// site não envia; fetch de outra origem exige preflight que a API recusa nessas rotas) e
// Sec-Fetch-Site, quando enviado pelo navegador, diferente de cross-site.

interface

uses
  Horse, RhemAliceFood.Api.Controllers.Base;

type
  TTabletTransport = record
    TrustProxy, AllowHttp: Boolean;
  end;

  TTableTerminalsController = class(TApiController)
  private
    procedure ListTerminals(Req: THorseRequest; Res: THorseResponse);
    procedure CreateTerminal(Req: THorseRequest; Res: THorseResponse);
    procedure ReadTerminal(Req: THorseRequest; Res: THorseResponse);
    procedure UpdateTerminal(Req: THorseRequest; Res: THorseResponse);
    procedure PairingCode(Req: THorseRequest; Res: THorseResponse);
    procedure RevokeTerminal(Req: THorseRequest; Res: THorseResponse);
    procedure TabletPair(Req: THorseRequest; Res: THorseResponse);
    procedure TabletTerminal(Req: THorseRequest; Res: THorseResponse);
    procedure TabletLogo(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

var
  // Definido pelo Composition Root a partir das configurações do servidor.
  TabletTransport: TTabletTransport;

// Set-Cookie que apaga a credencial (resposta 401 invalid_terminal).
procedure ClearTerminalCookie(const ARequest: THorseRequest; const AResponse: THorseResponse);

implementation

uses
  System.SysUtils, System.JSON, RhemAliceFood.Domain.Rules.Resources, RhemAliceFood.Domain.Rules.Terminals,
  RhemAliceFood.Application.Services.TableTerminals, RhemAliceFood.Api.Common, RhemAliceFood.Api.RequestContext;

const
  Base = '/v1/establishments/:establishment_id/table-terminals';
  CookieMaxAge = 34560000; // 400 dias (limite do Chrome); renovado a cada consulta da identidade

function Service(const ARequest: THorseRequest): TTableTerminalService;
begin
  Result := TApiScope.Resolve<TTableTerminalService>(ARequest);
end;

function Nullable(const AText: string): TJSONValue;
begin
  if AText = '' then Result := TJSONNull.Create else Result := TJSONString.Create(AText);
end;

function IsHttps(const ARequest: THorseRequest): Boolean;
begin
  Result := TabletTransport.TrustProxy and SameText(Header(ARequest, 'X-Forwarded-Proto'), 'https');
end;

procedure RequireTransport(const ARequest: THorseRequest);
var
  Ip: string;
begin
  if IsHttps(ARequest) or TabletTransport.AllowHttp then
    Exit;
  Ip := TApiRequestContext.Current(ARequest).RemoteIp;
  if (Ip <> '127.0.0.1') and (Ip <> '::1') then
    raise EApiForbidden.Create('https_required');
end;

procedure RequireCsrf(const ARequest: THorseRequest);
begin
  if Header(ARequest, TerminalCsrfHeader) <> '1' then
    raise EApiForbidden.Create('csrf_check_failed');
  if SameText(Header(ARequest, 'Sec-Fetch-Site'), 'cross-site') or
    SameText(Header(ARequest, 'Sec-Fetch-Site'), 'same-site') then
    raise EApiForbidden.Create('csrf_check_failed');
end;

function CookieText(const ARequest: THorseRequest; const AValue: string; const AMaxAge: Integer): string;
begin
  Result := Format('%s=%s; Path=%s; Max-Age=%d; HttpOnly; SameSite=Strict',
    [TerminalCookieName, AValue, TerminalCookiePath, AMaxAge]);
  if IsHttps(ARequest) then
    Result := Result + '; Secure';
end;

procedure ClearTerminalCookie(const ARequest: THorseRequest; const AResponse: THorseResponse);
begin
  AResponse.AddHeader('Set-Cookie', CookieText(ARequest, '', 0));
end;

function TerminalSecret(const ARequest: THorseRequest): string;
begin
  Result := TTerminalRules.CookieValue(Header(ARequest, 'Cookie'), TerminalCookieName);
end;

function TerminalJson(const ATerminal: TTableTerminal): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ATerminal.Id);
  Result.AddPair('name', ATerminal.Name);
  Result.AddPair('table_id', ATerminal.TableId);
  Result.AddPair('table_identification', ATerminal.TableIdentification);
  Result.AddPair('room_id', ATerminal.RoomId);
  Result.AddPair('room_name', ATerminal.RoomName);
  Result.AddPair('table_active', TJSONBool.Create(ATerminal.TableActive));
  Result.AddPair('active', TJSONBool.Create(ATerminal.Active));
  Result.AddPair('status', TTerminalRules.StateName(ATerminal.State));
  Result.AddPair('paired_at', Nullable(ATerminal.PairedAt));
  Result.AddPair('last_seen_at', Nullable(ATerminal.LastSeenAt));
  Result.AddPair('code_expires_at', Nullable(ATerminal.CodeExpiresAt));
  Result.AddPair('created_at', ATerminal.CreatedAt);
  Result.AddPair('updated_at', ATerminal.UpdatedAt);
  Result.AddPair('version', TJSONNumber.Create(ATerminal.Version));
end;

procedure WriteTerminal(const AResponse: THorseResponse; const ATerminal: TTableTerminal; const AStatus: Integer = 200);
begin
  WriteEtag(AResponse, ATerminal.Version);
  WriteJson(AResponse, AStatus, TerminalJson(ATerminal));
end;

function IdentityJson(const AIdentity: TTerminalIdentity): TJSONObject;
var
  Company, Establishment, Table: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('terminal_id', AIdentity.TerminalId);
  Result.AddPair('name', AIdentity.TerminalName);
  Company := TJSONObject.Create;
  Company.AddPair('id', AIdentity.CompanyId);
  Company.AddPair('name', AIdentity.CompanyName);
  if AIdentity.HasLogo then
    Company.AddPair('logo_url', '/v1/tablet/logo')
  else
    Company.AddPair('logo_url', TJSONNull.Create);
  Result.AddPair('company', Company);
  Establishment := TJSONObject.Create;
  Establishment.AddPair('id', AIdentity.EstablishmentId);
  Establishment.AddPair('name', AIdentity.EstablishmentName);
  Result.AddPair('establishment', Establishment);
  Table := TJSONObject.Create;
  Table.AddPair('id', AIdentity.TableId);
  Table.AddPair('identification', AIdentity.TableIdentification);
  Table.AddPair('room_name', AIdentity.RoomName);
  Result.AddPair('table', Table);
end;

function OptionalBool(const ABody: TJSONObject; const AName: string; const ADefault: Boolean): Boolean;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then
    Exit(ADefault);
  if not (Value is TJSONBool) then
    raise EResourceValidation.Create('invalid_field:' + AName);
  Result := TJSONBool(Value).AsBoolean;
end;

procedure TTableTerminalsController.RegisterRoutes;
begin
  THorse.Get(Base, ListTerminals);
  THorse.Post(Base, CreateTerminal);
  THorse.Get(Base + '/:terminal_id', ReadTerminal);
  THorse.Put(Base + '/:terminal_id', UpdateTerminal);
  THorse.Post(Base + '/:terminal_id/pairing-code', PairingCode);
  THorse.Post(Base + '/:terminal_id/revoke', RevokeTerminal);
  THorse.Post('/v1/tablet/pairing', TabletPair);
  THorse.Get('/v1/tablet/terminal', TabletTerminal);
  THorse.Get('/v1/tablet/logo', TabletLogo);
end;

procedure TTableTerminalsController.ListTerminals(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Query: TTerminalListQuery;
  Terminals: TArray<TTableTerminal>;
  Terminal: TTableTerminal;
  Data: TJSONArray;
  Total: Int64;
begin
  Context := TApiRequestContext.Current(Req);
  Query := Default(TTerminalListQuery);
  ReadPaging(Req, Query.Page, Query.PageSize, Query.Active);
  Query.Search := Trim(QueryValue(Req, 'q'));
  if Length(Query.Search) > 60 then
    raise EApiBadRequest.Create('invalid_search');
  Query.RoomId := LowerCase(QueryValue(Req, 'room_id'));
  Query.TableId := LowerCase(QueryValue(Req, 'table_id'));
  Terminals := Service(Req).List(BearerToken(Req), Req.Params['establishment_id'], Query, Context.RequestId,
    Context.RemoteIp, Total);
  Data := TJSONArray.Create;
  for Terminal in Terminals do
    Data.AddElement(TerminalJson(Terminal));
  WriteJson(Res, 200, ListEnvelope(Data, Query.Page, Query.PageSize, Total));
end;

procedure TTableTerminalsController.CreateTerminal(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Terminal: TTableTerminal;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['name', 'table_id', 'active']);
    Terminal := Service(Req).Add(BearerToken(Req), Req.Params['establishment_id'], TextField(Body, 'name', True),
      TextField(Body, 'table_id', True), OptionalBool(Body, 'active', True), Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteTerminal(Res, Terminal, 201);
end;

procedure TTableTerminalsController.ReadTerminal(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteTerminal(Res, Service(Req).Read(BearerToken(Req), Req.Params['establishment_id'], Req.Params['terminal_id'],
    Context.RequestId, Context.RemoteIp));
end;

procedure TTableTerminalsController.UpdateTerminal(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Terminal: TTableTerminal;
  Expected: Integer;
begin
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['name', 'table_id', 'active']);
    Terminal := Service(Req).Update(BearerToken(Req), Req.Params['establishment_id'], Req.Params['terminal_id'],
      TextField(Body, 'name', True), TextField(Body, 'table_id', True), OptionalBool(Body, 'active', True), Expected,
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteTerminal(Res, Terminal);
end;

procedure TTableTerminalsController.PairingCode(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Code: TPairingCode;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Code := Service(Req).GenerateCode(BearerToken(Req), Req.Params['establishment_id'], Req.Params['terminal_id'],
    Context.RequestId, Context.RemoteIp);
  // O código só aparece nesta resposta (no banco fica o hash).
  Body := TJSONObject.Create;
  Body.AddPair('code', Code.Code);
  Body.AddPair('code_display', TTerminalRules.FormatCode(Code.Code));
  Body.AddPair('expires_at', Code.ExpiresAt);
  Body.AddPair('expires_in', TJSONNumber.Create(PairingCodeSeconds));
  Body.AddPair('terminal', TerminalJson(Code.Terminal));
  WriteJson(Res, 201, Body);
end;

procedure TTableTerminalsController.RevokeTerminal(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteTerminal(Res, Service(Req).Revoke(BearerToken(Req), Req.Params['establishment_id'], Req.Params['terminal_id'],
    Context.RequestId, Context.RemoteIp));
end;

procedure TTableTerminalsController.TabletPair(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Identity: TTerminalIdentity;
  Secret: string;
begin
  Context := TApiRequestContext.Current(Req);
  RequireTransport(Req);
  RequireCsrf(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['code']);
    Identity := Service(Req).Pair(TextField(Body, 'code', True), Context.RequestId, Context.RemoteIp, Secret);
  finally
    Body.Free;
  end;
  Res.AddHeader('Set-Cookie', CookieText(Req, Secret, CookieMaxAge));
  WriteJson(Res, 201, IdentityJson(Identity));
end;

procedure TTableTerminalsController.TabletTerminal(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Secret: string;
  Identity: TTerminalIdentity;
begin
  Context := TApiRequestContext.Current(Req);
  RequireTransport(Req);
  Secret := TerminalSecret(Req);
  Identity := Service(Req).Current(Secret, Context.RequestId, Context.RemoteIp);
  // Renova a validade do cookie: o tablet fixo nunca perde o pareamento por tempo.
  Res.AddHeader('Set-Cookie', CookieText(Req, Secret, CookieMaxAge));
  WriteJson(Res, 200, IdentityJson(Identity));
end;

procedure TTableTerminalsController.TabletLogo(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  MediaType: string;
  Content: TBytes;
begin
  Context := TApiRequestContext.Current(Req);
  RequireTransport(Req);
  Content := Service(Req).Logo(TerminalSecret(Req), Context.RequestId, Context.RemoteIp, MediaType);
  Res.AddHeader('X-Content-Type-Options', 'nosniff');
  Res.ContentType(MediaType);
  Res.Status(200).Send(Content);
end;

end.
