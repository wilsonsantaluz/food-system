unit RhemAliceFood.Api.SelfService.Controller;

// Terminais de autoatendimento (Fase 9.2).
//
// Administração (token Bearer; terminals.read / terminals.write, escopo filial):
//   GET  /v1/establishments/{e}/table-terminals[?q=&active=&room_id=&table_id=&page=&page_size=]
//   POST /v1/establishments/{e}/table-terminals              {name, table_id, active?}
//   GET  /v1/establishments/{e}/table-terminals/{id}         (ETag = versão)
//   PUT  /v1/establishments/{e}/table-terminals/{id}         If-Match {name, table_id, active}
//   POST .../table-terminals/{id}/pairing-code               código de uso único (10 min)
//   POST .../table-terminals/{id}/revoke                     revoga a credencial do aparelho
//   POST /v1/establishments/{e}/tables/{id}/access-code      consulta o código da mesa (identification)
//
// Tablet (cookie HttpOnly rf_terminal, Path=/v1/tablet; sem token, sem ids do cliente):
//   POST /v1/tablet/session            {pin, table_code}  o garçom inicia/assume o atendimento (9.7)
//   GET  /v1/tablet/session            sessão ativa e se o garçom precisa iniciá-la (9.7)
//   POST /v1/tablet/pairing   {code}   consome o código e grava o cookie   (exige X-RhemAlice-Terminal)
//   GET  /v1/tablet/terminal           empresa, filial e mesa autorizadas (401 = parear de novo)
//   GET  /v1/tablet/logo               logotipo da empresa do terminal
//   GET  /v1/tablet/menu               cardápio do salão vigente da filial (Fase 9.3)
//   GET  /v1/tablet/products/{id}/options   perguntas/complementos de produto do cardápio
//   GET  /v1/tablet/product-images/{id}     imagem de produto do cardápio vigente (ETag/304)
//   GET  /v1/tablet/tabs               comandas abertas da mesa (nome e número) e self_open
//   POST /v1/tablet/tabs {name, pin?}  abre outra comanda e passa a usá-la (pin sem self_open)
//   POST /v1/tablet/tabs/{id}/select   troca a comanda em uso no tablet
//   GET  /v1/tablet/attendance         comanda aberta da mesa (9.4) com itens, totais e chamados (9.5)
//   POST /v1/tablet/service-requests   {kind: waiter|bill|help, attendance_id|null, tab_code?}  chamado da mesa (9.5);
//        com cartões cadastrados a conta (bill) exige tab_code, o código do cartão-comanda
//   POST /v1/tablet/tab-cards/check    {code}  confere o código digitado: state free|in_use|inactive|unknown + suggestions
//   POST /v1/tablet/service-requests/{id}/cancel   o consumidor desiste do chamado pendente
//   GET  /v1/establishments/{e}/service-requests[?status=open|all]   chamados (funcionário)
//   POST /v1/establishments/{e}/service-requests/{id}/acknowledge|resolve
//   POST /v1/tablet/orders/submissions {idempotency_key, attendance_id|tab_code, items[]} envio do carrinho;
//        com cartões cadastrados o tab_code (código do cartão-comanda) é obrigatório e a comanda segue o cartão
//   GET  /v1/tablet/attendance[?tab_code=]   com cartões cadastrados a conta é a do código informado
//   GET  /v1/tablet/orders/submissions/{key}  resultado de um envio (recuperação após timeout)
//
// Transporte: Secure no cookie quando a requisição chegou por HTTPS (TLS nativo do HTTP.sys,
// Fase 9.6, ou proxy confiável com X-Forwarded-Proto=https). HTTP simples só do próprio servidor
// (loopback, inclusive o proxy do Vite) ou com TabletAllowHttp=true explícito (homologação).
// CSRF: SameSite=Strict, escrita só com o cabeçalho X-RhemAlice-Terminal (formulário de outro
// site não envia; fetch de outra origem exige preflight que a API recusa nessas rotas) e
// Sec-Fetch-Site, quando enviado pelo navegador, diferente de cross-site.

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TTabletTransport = record
    AllowHttp: Boolean;
  end;

  TTableTerminalsController = class(TApiController)
  private
    procedure ListTerminals(Req: THorseRequest; Res: THorseResponse);
    procedure CreateTerminal(Req: THorseRequest; Res: THorseResponse);
    procedure ReadTerminal(Req: THorseRequest; Res: THorseResponse);
    procedure UpdateTerminal(Req: THorseRequest; Res: THorseResponse);
    procedure PairingCode(Req: THorseRequest; Res: THorseResponse);
    procedure RevokeTerminal(Req: THorseRequest; Res: THorseResponse);
    procedure DeleteTerminal(Req: THorseRequest; Res: THorseResponse);
    procedure TabletIdentifyCustomer(Req: THorseRequest; Res: THorseResponse);
    procedure TabletSkipCustomer(Req: THorseRequest; Res: THorseResponse);
    // Fase 9.7: código curto da mesa e sessão temporária iniciada pelo garçom.
    procedure TableAccessCode(Req: THorseRequest; Res: THorseResponse);
    procedure TabletSession(Req: THorseRequest; Res: THorseResponse);
    procedure TabletStartSession(Req: THorseRequest; Res: THorseResponse);
    procedure TabletPair(Req: THorseRequest; Res: THorseResponse);
    procedure TabletTerminal(Req: THorseRequest; Res: THorseResponse);
    procedure TabletLogo(Req: THorseRequest; Res: THorseResponse);
    procedure TabletMenu(Req: THorseRequest; Res: THorseResponse);
    procedure TabletOptions(Req: THorseRequest; Res: THorseResponse);
    procedure TabletImage(Req: THorseRequest; Res: THorseResponse);
    procedure TabletAttendance(Req: THorseRequest; Res: THorseResponse);
    procedure ReadTabletSettings(Req: THorseRequest; Res: THorseResponse);
    procedure SaveTabletSettings(Req: THorseRequest; Res: THorseResponse);
    procedure TabletSubmit(Req: THorseRequest; Res: THorseResponse);
    procedure TabletSubmission(Req: THorseRequest; Res: THorseResponse);
    procedure TabletCreateRequest(Req: THorseRequest; Res: THorseResponse);
    procedure TabletCheckTabCard(Req: THorseRequest; Res: THorseResponse);
    procedure TabletTabs(Req: THorseRequest; Res: THorseResponse);
    procedure TabletOpenTab(Req: THorseRequest; Res: THorseResponse);
    procedure TabletSelectTab(Req: THorseRequest; Res: THorseResponse);
    procedure TabletCancelRequest(Req: THorseRequest; Res: THorseResponse);
    procedure ListRequests(Req: THorseRequest; Res: THorseResponse);
    procedure AcknowledgeRequest(Req: THorseRequest; Res: THorseResponse);
    procedure ResolveRequest(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

var
  // Definido pelo Composition Root a partir das configurações do servidor.
  TabletTransport: TTabletTransport;

// Set-Cookie que apaga a credencial (resposta 401 invalid_terminal).
procedure ClearTerminalCookie(const ARequest: THorseRequest; const AResponse: THorseResponse);
// 422 de uma linha do carrinho recusada no envio (Fase 9.4): {error, item_index, request_id}.
procedure WriteTabletLineError(const AResponse: THorseResponse; const ACode: string; const AIndex: Integer;
  const ARequestId: string);

implementation

uses
  RhemAliceFood.Application.Orders.Services,
  RhemAliceFood.Application.SelfService.Services,
  System.SysUtils, System.JSON, RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Domain.Catalog.OptionRules, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Errors, RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Api.Orders.Controller, RhemAliceFood.Domain.Floor.Entities;

const
  Base = '/v1/establishments/:establishment_id/table-terminals';
  CookieMaxAge = 34560000; // 400 dias (limite do Chrome); renovado a cada consulta da identidade

function Nullable(const AText: string): TJSONValue;
begin
  if AText = '' then Result := TJSONNull.Create else Result := TJSONString.Create(AText);
end;

function IsHttps(const ARequest: THorseRequest): Boolean;
begin
  Result := TApiRequestContext.Current(ARequest).Secure;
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

procedure WriteTabletLineError(const AResponse: THorseResponse; const ACode: string; const AIndex: Integer;
  const ARequestId: string);
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create;
  Body.AddPair('error', ACode);
  Body.AddPair('item_index', TJSONNumber.Create(AIndex));
  Body.AddPair('request_id', ARequestId);
  WriteJson(AResponse, 422, Body);
end;

// Código do cartão-comanda recusado: o tablet mostra o motivo e, se houver, "você quis dizer…".
procedure WriteTabCardError(const AResponse: THorseResponse; const ACode: string;
  const ASuggestions: TArray<string>; const ARequestId: string);
var
  Body: TJSONObject;
  Suggestions: TJSONArray;
  Code: string;
begin
  Body := TJSONObject.Create;
  Body.AddPair('error', ACode);
  Suggestions := TJSONArray.Create;
  for Code in ASuggestions do
    Suggestions.Add(Code);
  Body.AddPair('suggestions', Suggestions);
  Body.AddPair('request_id', ARequestId);
  WriteJson(AResponse, 422, Body);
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
  Result.AddPair('kind', ATerminal.Kind);
  Result.AddPair('nickname', Nullable(ATerminal.Nickname));
  Result.AddPair('auto_name', TJSONBool.Create(ATerminal.AutoName));
  Result.AddPair('device_platform', Nullable(ATerminal.DevicePlatform));
  Result.AddPair('device_model', Nullable(ATerminal.DeviceModel));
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
  if AIdentity.TableId = '' then
    // Fase 9.7: terminal da filial sem atendimento iniciado: o garçom informa PIN e mesa.
    Result.AddPair('table', TJSONNull.Create)
  else
  begin
    Table := TJSONObject.Create;
    Table.AddPair('id', AIdentity.TableId);
    Table.AddPair('identification', AIdentity.TableIdentification);
    Table.AddPair('room_name', AIdentity.RoomName);
    Result.AddPair('table', Table);
  end;
  if AIdentity.EmployeeName <> '' then
    Result.AddPair('employee_name', AIdentity.EmployeeName);
end;

function SessionJson(const ASession: TAttendanceSession): TJSONObject;
var
  Employee, Table: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ASession.Id);
  Result.AddPair('attendance_id', ASession.OrderId);
  Result.AddPair('order_number', TJSONNumber.Create(ASession.OrderNumber));
  Result.AddPair('status', ASession.Status);
  Result.AddPair('opened_at', ASession.OpenedAt);
  // Fase 9.9: o tablet pergunta o CPF uma vez por atendimento (identificado ou pulado).
  Result.AddPair('customer_identified', TJSONBool.Create(ASession.CustomerIdentified));
  Result.AddPair('customer_skipped', TJSONBool.Create(ASession.CustomerSkipped));
  Employee := TJSONObject.Create;
  Employee.AddPair('id', ASession.EmployeeId);
  Employee.AddPair('name', ASession.EmployeeName);
  Result.AddPair('employee', Employee);
  Table := TJSONObject.Create;
  Table.AddPair('id', ASession.TableId);
  Table.AddPair('identification', ASession.TableIdentification);
  Table.AddPair('room_name', ASession.RoomName);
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
  THorse.Delete(Base + '/:terminal_id', DeleteTerminal);
  THorse.Post('/v1/tablet/customer', TabletIdentifyCustomer);
  THorse.Post('/v1/tablet/customer/skip', TabletSkipCustomer);
  THorse.Post('/v1/establishments/:establishment_id/tables/:table_id/access-code', TableAccessCode);
  THorse.Get('/v1/tablet/session', TabletSession);
  THorse.Post('/v1/tablet/session', TabletStartSession);
  THorse.Post('/v1/tablet/pairing', TabletPair);
  THorse.Get('/v1/tablet/terminal', TabletTerminal);
  THorse.Get('/v1/tablet/logo', TabletLogo);
  THorse.Get('/v1/tablet/menu', TabletMenu);
  THorse.Get('/v1/tablet/products/:product_id/options', TabletOptions);
  THorse.Get('/v1/tablet/product-images/:image_id', TabletImage);
  THorse.Get('/v1/tablet/attendance', TabletAttendance);
  THorse.Get('/v1/tablet/tabs', TabletTabs);
  THorse.Post('/v1/tablet/tabs', TabletOpenTab);
  THorse.Post('/v1/tablet/tabs/:order_id/select', TabletSelectTab);
  THorse.Post('/v1/tablet/orders/submissions', TabletSubmit);
  THorse.Get('/v1/tablet/orders/submissions/:key', TabletSubmission);
  THorse.Post('/v1/tablet/service-requests', TabletCreateRequest);
  THorse.Post('/v1/tablet/tab-cards/check', TabletCheckTabCard);
  THorse.Post('/v1/tablet/service-requests/:request_id/cancel', TabletCancelRequest);
  THorse.Get('/v1/establishments/:establishment_id/service-requests', ListRequests);
  THorse.Post('/v1/establishments/:establishment_id/service-requests/:request_id/acknowledge', AcknowledgeRequest);
  THorse.Post('/v1/establishments/:establishment_id/service-requests/:request_id/resolve', ResolveRequest);
  THorse.Get('/v1/establishments/:establishment_id/tablet-settings', ReadTabletSettings);
  THorse.Put('/v1/establishments/:establishment_id/tablet-settings', SaveTabletSettings);
end;

procedure TTableTerminalsController.ReadTabletSettings(Req: THorseRequest; Res: THorseResponse);
var
  Value: Boolean;
begin
  Value := TApiScope.Resolve<TSelfServiceService>(Req).GetTabletSettings(RequestCaller(Req), Req.Params['establishment_id']);
  WriteJson(Res, 200, TJSONObject.Create.AddPair('self_open', TJSONBool.Create(Value)));
end;

procedure TTableTerminalsController.SaveTabletSettings(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Value: Boolean;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['self_open']);
    Value := BoolField(Body, 'self_open');
  finally
    Body.Free;
  end;
  Value := TApiScope.Resolve<TSelfServiceService>(Req).SaveTabletSettings(RequestCaller(Req), Req.Params['establishment_id'], Value);
  WriteJson(Res, 200, TJSONObject.Create.AddPair('self_open', TJSONBool.Create(Value)));
end;

procedure TTableTerminalsController.ListTerminals(Req: THorseRequest; Res: THorseResponse);
var
  Query: TTerminalListQuery;
  Terminals: TArray<TTableTerminal>;
  Terminal: TTableTerminal;
  Data: TJSONArray;
  Total: Int64;
begin
  Query := Default(TTerminalListQuery);
  ReadPaging(Req, Query.Page, Query.PageSize, Query.Active);
  Query.Search := Trim(QueryValue(Req, 'q'));
  if Length(Query.Search) > 60 then
    raise EApiBadRequest.Create('invalid_search');
  Query.RoomId := LowerCase(QueryValue(Req, 'room_id'));
  Query.TableId := LowerCase(QueryValue(Req, 'table_id'));
  Terminals := TApiScope.Resolve<TSelfServiceService>(Req).ListTerminals(RequestCaller(Req), Req.Params['establishment_id'], Query, Total);
  Data := TJSONArray.Create;
  for Terminal in Terminals do
    Data.AddElement(TerminalJson(Terminal));
  WriteJson(Res, 200, ListEnvelope(Data, Query.Page, Query.PageSize, Total));
end;

procedure TTableTerminalsController.CreateTerminal(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Terminal: TTableTerminal;
  Kind: string;
begin
  Body := ReadJsonObject(Req);
  try
    // Nome obrigatório validado pelo serviço; a mesa não faz parte do cadastro do terminal.
    // table_id é aceito apenas por compatibilidade e ignorado: a mesa vem da sessão.
    RequireOnlyFields(Body, ['name', 'table_id', 'active', 'kind']);
    Kind := OptionalText(Body, 'kind');
    if Kind = '' then Kind := 'tablet';
    Terminal := TApiScope.Resolve<TSelfServiceService>(Req).AddTerminal(RequestCaller(Req), Req.Params['establishment_id'], TextField(Body, 'name', True), OptionalBool(Body, 'active', True), Kind);
  finally
    Body.Free;
  end;
  WriteTerminal(Res, Terminal, 201);
end;

procedure TTableTerminalsController.ReadTerminal(Req: THorseRequest; Res: THorseResponse);
begin
  WriteTerminal(Res, TApiScope.Resolve<TSelfServiceService>(Req).GetTerminal(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['terminal_id']));
end;

procedure TTableTerminalsController.UpdateTerminal(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Terminal: TTableTerminal;
  Expected: Integer;
begin
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['name', 'table_id', 'active']);
    Terminal := TApiScope.Resolve<TSelfServiceService>(Req).UpdateTerminal(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['terminal_id'], TextField(Body, 'name', True), OptionalBool(Body, 'active', True), Expected);
  finally
    Body.Free;
  end;
  WriteTerminal(Res, Terminal);
end;

procedure TTableTerminalsController.PairingCode(Req: THorseRequest; Res: THorseResponse);
var
  Code: TPairingCode;
  Body: TJSONObject;
begin
  Code := TApiScope.Resolve<TSelfServiceService>(Req).GeneratePairingCode(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['terminal_id']);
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
begin
  WriteTerminal(Res, TApiScope.Resolve<TSelfServiceService>(Req).RevokeTerminal(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['terminal_id']));
end;

procedure TTableTerminalsController.DeleteTerminal(Req: THorseRequest; Res: THorseResponse);
var
  Expected: Integer;
begin
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TSelfServiceService>(Req).RemoveTerminal(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['terminal_id'], Expected);
  WriteNoContent(Res);
end;

procedure TTableTerminalsController.TabletIdentifyCustomer(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Identified: Boolean;
begin
  RequireTransport(Req);
  RequireCsrf(Req);
  Body := ReadJsonObject(Req);
  try
    // O CPF viaja apenas no corpo; nunca em URL, log, cache ou armazenamento do tablet.
    RequireOnlyFields(Body, ['cpf']);
    Identified := TApiScope.Resolve<TSelfServiceService>(Req).IdentifyTabletCustomer(RequestCaller(Req), TerminalSecret(Req), TextField(Body, 'cpf'));
  finally
    Body.Free;
  end;
  WriteJson(Res, 200, TJSONObject.Create.AddPair('identified', TJSONBool.Create(Identified)));
end;

procedure TTableTerminalsController.TabletSkipCustomer(Req: THorseRequest; Res: THorseResponse);
begin
  RequireTransport(Req);
  RequireCsrf(Req);
  TApiScope.Resolve<TSelfServiceService>(Req).SkipTabletCustomer(RequestCaller(Req), TerminalSecret(Req));
  WriteNoContent(Res);
end;

procedure TTableTerminalsController.TableAccessCode(Req: THorseRequest; Res: THorseResponse);
var
  Code: TTableCode;
  Body: TJSONObject;
begin
  Code := TApiScope.Resolve<TSelfServiceService>(Req).GenerateTableCode(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['table_id']);
  // O código é o identificador já cadastrado da mesa; a rota permanece por compatibilidade.
  Body := TJSONObject.Create;
  Body.AddPair('code', Code.Code);
  Body.AddPair('code_display', TTerminalRules.FormatTableCode(Code.Code));
  Body.AddPair('table_id', Code.TableId);
  Body.AddPair('table_identification', Code.TableIdentification);
  Body.AddPair('room_name', Code.RoomName);
  Body.AddPair('created_at', Code.CreatedAt);
  WriteJson(Res, 201, Body);
end;

procedure TTableTerminalsController.TabletSession(Req: THorseRequest; Res: THorseResponse);
var
  State: TTabletSessionState;
  Body: TJSONObject;
begin
  RequireTransport(Req);
  State := TApiScope.Resolve<TSelfServiceService>(Req).GetTableSession(RequestCaller(Req), TerminalSecret(Req));
  Body := TJSONObject.Create;
  if State.Session.Id = '' then
    Body.AddPair('session', TJSONNull.Create)
  else
    Body.AddPair('session', SessionJson(State.Session));
  // true: o garçom precisa informar PIN e código da mesa para liberar o cardápio.
  Body.AddPair('required', TJSONBool.Create(State.Required));
  WriteJson(Res, 200, Body);
end;

procedure TTableTerminalsController.TabletStartSession(Req: THorseRequest; Res: THorseResponse);
var
  Body, Response: TJSONObject;
  Session: TAttendanceSession;
  Created: Boolean;
begin
  RequireTransport(Req);
  RequireCsrf(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['pin', 'table_code']);
    Session := TApiScope.Resolve<TSelfServiceService>(Req).StartTableSession(RequestCaller(Req), TerminalSecret(Req), TextField(Body, 'pin'), TextField(Body, 'table_code'), Created);
  finally
    Body.Free;
  end;
  Response := TJSONObject.Create;
  Response.AddPair('session', SessionJson(Session));
  // 201 na abertura; 200 no reenvio do mesmo garçom na mesma mesa.
  if Created then
    WriteJson(Res, 201, Response)
  else
    WriteJson(Res, 200, Response);
end;

procedure TTableTerminalsController.TabletPair(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Identity: TTerminalIdentity;
  Secret: string;
begin
  RequireTransport(Req);
  RequireCsrf(Req);
  Body := ReadJsonObject(Req);
  try
    // platform/model são metadados opcionais do navegador; nunca credenciais.
    RequireOnlyFields(Body, ['code', 'platform', 'model']);
    Identity := TApiScope.Resolve<TSelfServiceService>(Req).PairTerminal(RequestCaller(Req), TextField(Body, 'code', True), TextField(Body, 'platform', True), TextField(Body, 'model', True), Secret);
  finally
    Body.Free;
  end;
  Res.AddHeader('Set-Cookie', CookieText(Req, Secret, CookieMaxAge));
  WriteJson(Res, 201, IdentityJson(Identity));
end;

procedure TTableTerminalsController.TabletTerminal(Req: THorseRequest; Res: THorseResponse);
var
  Secret: string;
  Identity: TTerminalIdentity;
begin
  RequireTransport(Req);
  Secret := TerminalSecret(Req);
  Identity := TApiScope.Resolve<TSelfServiceService>(Req).GetCurrentTerminal(RequestCaller(Req), Secret);
  // Renova a validade do cookie: o tablet fixo nunca perde o pareamento por tempo.
  Res.AddHeader('Set-Cookie', CookieText(Req, Secret, CookieMaxAge));
  WriteJson(Res, 200, IdentityJson(Identity));
end;

procedure TTableTerminalsController.TabletLogo(Req: THorseRequest; Res: THorseResponse);
var
  MediaType: string;
  Content: TBytes;
begin
  RequireTransport(Req);
  Content := TApiScope.Resolve<TSelfServiceService>(Req).GetTabletLogo(RequestCaller(Req), TerminalSecret(Req), MediaType);
  Res.AddHeader('X-Content-Type-Options', 'nosniff');
  Res.ContentType(MediaType);
  Res.Status(200).Send(Content);
end;

procedure TTableTerminalsController.TabletMenu(Req: THorseRequest; Res: THorseResponse);
var
  Menu: TTabletMenu;
  MenuItem: TMenuViewItem;
  Size: TMenuSize;
  Items, Categories, SizesJson: TJSONArray;
  Keys: TArray<string>;
  Body, Item, SizeJson: TJSONObject;
  I: Integer;
begin
  RequireTransport(Req);
  Menu := TApiScope.Resolve<TSelfServiceService>(Req).GetTabletMenu(RequestCaller(Req), TerminalSecret(Req));
  Items := TJSONArray.Create;
  SetLength(Keys, Length(Menu.Items));
  for I := 0 to High(Menu.Items) do
  begin
    MenuItem := Menu.Items[I];
    Keys[I] := MenuItem.CategoryName;
    Item := TJSONObject.Create;
    Item.AddPair('product_id', MenuItem.ProductId);
    Item.AddPair('code', MenuItem.Code);
    Item.AddPair('description', MenuItem.Description);
    Item.AddPair('composition', Nullable(MenuItem.Composition));
    Item.AddPair('category', MenuItem.CategoryName);
    Item.AddPair('unit', MenuItem.UnitCode);
    // Sem preço vigente: exibido como indisponível; o tablet não deixa pedir.
    Item.AddPair('available', TJSONBool.Create(MenuItem.HasPrice));
    if MenuItem.HasPrice then
      Item.AddPair('amount_cents', TJSONNumber.Create(MenuItem.AmountCents))
    else
      Item.AddPair('amount_cents', TJSONNull.Create);
    // Com tamanhos, amount_cents é o menor preço ("a partir de") e o pedido leva o size_id escolhido.
    Item.AddPair('has_sizes', TJSONBool.Create(MenuItem.HasSizes));
    SizesJson := TJSONArray.Create;
    for Size in MenuItem.Sizes do
    begin
      SizeJson := TJSONObject.Create;
      SizeJson.AddPair('id', Size.Id);
      SizeJson.AddPair('name', Size.Name);
      SizeJson.AddPair('code', Nullable(Size.Code));
      SizeJson.AddPair('amount_cents', TJSONNumber.Create(Size.AmountCents));
      SizesJson.AddElement(SizeJson);
    end;
    Item.AddPair('sizes', SizesJson);
    if MenuItem.ImageId <> '' then
      Item.AddPair('image_url', '/v1/tablet/product-images/' + MenuItem.ImageId)
    else
      Item.AddPair('image_url', TJSONNull.Create);
    Items.AddElement(Item);
  end;
  Categories := TJSONArray.Create;
  for I in TTerminalRules.FirstOccurrences(Keys) do
    Categories.Add(Keys[I]);
  Body := TJSONObject.Create;
  Body.AddPair('at', Menu.At);
  Body.AddPair('currency', 'BRL');
  Body.AddPair('categories', Categories);
  Body.AddPair('items', Items);
  WriteJson(Res, 200, Body);
end;

procedure TTableTerminalsController.TabletOptions(Req: THorseRequest; Res: THorseResponse);
var
  Group: TOptionGroup;
  Option: TOptionDefinition;
  Groups, Choices: TJSONArray;
  Row, Choice, Body: TJSONObject;
begin
  RequireTransport(Req);
  Groups := TJSONArray.Create;
  Body := TJSONObject.Create;
  Body.AddPair('data', Groups);
  try
    for Group in TApiScope.Resolve<TSelfServiceService>(Req).GetTabletProductOptions(RequestCaller(Req), TerminalSecret(Req), Req.Params['product_id']) do
    begin
      Row := TJSONObject.Create;
      Groups.AddElement(Row);
      Row.AddPair('id', Group.Id);
      Row.AddPair('question', Group.Question);
      Row.AddPair('pricing', Group.Pricing);
      Row.AddPair('min_answers', TJSONNumber.Create(Group.MinAnswers));
      Row.AddPair('max_answers', TJSONNumber.Create(Group.MaxAnswers));
      Row.AddPair('min_quantity', TJSONNumber.Create(Group.MinQuantity));
      Row.AddPair('max_quantity', TJSONNumber.Create(Group.MaxQuantity));
      Choices := TJSONArray.Create;
      Row.AddPair('options', Choices);
      for Option in Group.Options do
      begin
        Choice := TJSONObject.Create;
        Choices.AddElement(Choice);
        Choice.AddPair('id', Option.Id);
        Choice.AddPair('description', Option.Description);
        Choice.AddPair('additional_cents', TJSONNumber.Create(Option.AdditionalCents));
        Choice.AddPair('included', TJSONBool.Create(Option.Included));
        // Preço do sabor (grupo 'average'); null nos demais.
        if Option.HasPrice then
          Choice.AddPair('amount_cents', TJSONNumber.Create(Option.PriceCents))
        else
          Choice.AddPair('amount_cents', TJSONNull.Create);
      end;
    end;
  except
    Body.Free;
    raise;
  end;
  WriteJson(Res, 200, Body);
end;

procedure TTableTerminalsController.TabletImage(Req: THorseRequest; Res: THorseResponse);
var
  MediaType, ETag: string;
  Content: TBytes;
  NotModified: Boolean;
begin
  RequireTransport(Req);
  // A credencial e o cardápio vigente são conferidos antes de qualquer resposta, inclusive o 304.
  Content := TApiScope.Resolve<TSelfServiceService>(Req).GetTabletProductImage(RequestCaller(Req), TerminalSecret(Req), Req.Params['image_id'], Header(Req, 'If-None-Match'), MediaType, ETag, NotModified);
  // Fase 9.4: cache só no navegador do tablet (private), sempre revalidado (no-cache): o 304 evita
  // baixar a foto de novo. O Service Worker continua sem guardar /v1.
  Res.AddHeader('Cache-Control', 'private, no-cache');
  Res.AddHeader('ETag', ETag);
  if NotModified then
  begin
    Res.Status(304).Send('');
    Exit;
  end;
  Res.AddHeader('X-Content-Type-Options', 'nosniff');
  Res.ContentType(MediaType);
  Res.Status(200).Send(Content);
end;


{ Fase 9.4: atendimento e envio do carrinho }

// Fase 9.5: chamado da mesa como o tablet e o funcionário veem.
function RequestJson(const ARequest: TServiceRequest): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ARequest.Id);
  Result.AddPair('kind', ARequest.Kind);
  Result.AddPair('status', ARequest.Status);
  Result.AddPair('table_id', ARequest.TableId);
  Result.AddPair('table_identification', ARequest.TableIdentification);
  Result.AddPair('room_name', ARequest.RoomName);
  Result.AddPair('terminal_name', ARequest.TerminalName);
  Result.AddPair('attendance_id', Nullable(ARequest.OrderId));
  if ARequest.OrderNumber > 0 then
    Result.AddPair('order_number', TJSONNumber.Create(ARequest.OrderNumber))
  else
    Result.AddPair('order_number', TJSONNull.Create);
  Result.AddPair('tab_name', Nullable(ARequest.TabName));
  Result.AddPair('created_at', ARequest.CreatedAt);
  Result.AddPair('acknowledged_at', Nullable(ARequest.AcknowledgedAt));
  Result.AddPair('acknowledged_by_name', Nullable(ARequest.AcknowledgedByName));
  Result.AddPair('resolved_at', Nullable(ARequest.ResolvedAt));
  Result.AddPair('resolved_by_name', Nullable(ARequest.ResolvedByName));
  Result.AddPair('cancelled_at', Nullable(ARequest.CancelledAt));
  Result.AddPair('version', TJSONNumber.Create(ARequest.Version));
end;

function SubmissionJson(const ASubmission: TTabletSubmission): TJSONObject;
var
  Items: TJSONArray;
  Item: TOrderItem;
  Line: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ASubmission.Id);
  Result.AddPair('idempotency_key', ASubmission.IdempotencyKey);
  Result.AddPair('attendance_id', ASubmission.AttendanceId);
  Result.AddPair('order_number', TJSONNumber.Create(ASubmission.OrderNumber));
  if ASubmission.TabName <> '' then
    Result.AddPair('tab_name', ASubmission.TabName);
  Result.AddPair('total_cents', TJSONNumber.Create(ASubmission.TotalCents));
  Result.AddPair('created_at', ASubmission.CreatedAt);
  Result.AddPair('replayed', TJSONBool.Create(ASubmission.Replayed));
  Items := TJSONArray.Create;
  Result.AddPair('items', Items);
  for Item in ASubmission.Items do
  begin
    Line := TJSONObject.Create;
    Line.AddPair('id', Item.Id);
    Line.AddPair('parent_item_id', Nullable(Item.ParentItemId));
    Line.AddPair('kind', Item.Kind);
    Line.AddPair('description', Item.Description);
    Line.AddPair('quantity', TJSONNumber.Create(Item.Quantity));
    Line.AddPair('unit_price_cents', TJSONNumber.Create(Item.UnitPriceCents));
    Line.AddPair('total_cents', TJSONNumber.Create(Item.TotalCents));
    Line.AddPair('note', Nullable(Item.Note));
    Line.AddPair('status', TOrderRules.ItemStatusText(Item.Status));
    Items.AddElement(Line);
  end;
end;

// Corpo do envio. Só os campos conhecidos: preço unitário, mesa, filial ou comanda enviados pelo
// cliente são recusados (400/422); o valor esperado só serve para detectar mudança de preço.
function ReadSubmission(const ABody: TJSONObject): TTabletSubmissionRequest;
var
  Value, Entry: TJSONValue;
  Row: TJSONObject;
  Line: TTabletLine;
  Number: Int64;
begin
  RequireOnlyFields(ABody, ['idempotency_key', 'attendance_id', 'tab_code', 'items']);
  Result := Default(TTabletSubmissionRequest);
  Result.IdempotencyKey := TextField(ABody, 'idempotency_key');
  // null: sem comanda aberta (o envio abre a mesa quando a filial permite autoatendimento).
  Result.AttendanceId := TextField(ABody, 'attendance_id', True);
  // Código do cartão-comanda digitado ao confirmar; com ele a comanda vem do cartão (attendance_id = null).
  Result.TabCode := TextField(ABody, 'tab_code', True);
  Value := ABody.GetValue('items');
  if not (Value is TJSONArray) or (TJSONArray(Value).Count < 1) or (TJSONArray(Value).Count > TabletMaxLines) then
    raise EResourceValidation.Create('invalid_field:items');
  for Entry in TJSONArray(Value) do
  begin
    if not (Entry is TJSONObject) then
      raise EResourceValidation.Create('invalid_field:items');
    Row := TJSONObject(Entry);
    RequireOnlyFields(Row, ['product_id', 'quantity', 'note', 'options', 'expected_total_cents', 'size_id']);
    Line := Default(TTabletLine);
    Line.ProductId := TextField(Row, 'product_id');
    Line.SizeId := OptionalText(Row, 'size_id');
    Number := OptionalInt(Row, 'quantity', 1);
    if (Number < 1) or (Number > TabletMaxQuantity) then
      raise EResourceValidation.Create('invalid_field:quantity');
    Line.Quantity := Number;
    Line.Note := OptionalText(Row, 'note');
    Line.Options := ReadOptions(Row);
    if Row.GetValue('expected_total_cents') = nil then
      raise EResourceValidation.Create('required_field:expected_total_cents');
    Line.ExpectedTotalCents := OptionalInt(Row, 'expected_total_cents', -1);
    if Line.ExpectedTotalCents < 0 then
      raise EResourceValidation.Create('invalid_field:expected_total_cents');
    Result.Lines := Result.Lines + [Line];
  end;
end;

// Fase G: o consumidor vê o estado de preparo, nunca ator, motivo, terminal ou histórico interno.
function PublicProductionStatus(const AStatus: string; const ADelivered, AQuantity: Integer): string;
begin
  if (AStatus <> 'cancelled') and (ADelivered > 0) and (ADelivered < AQuantity) then
    Result := 'partially_delivered'
  else if AStatus = 'waiting' then Result := 'awaiting_preparation'
  else if AStatus = 'preparing' then Result := 'preparing'
  else if AStatus = 'ready' then Result := 'ready'
  else if AStatus = 'delivered' then
  begin
    if ADelivered < AQuantity then Result := 'partially_delivered'
    else Result := 'delivered';
  end
  else if AStatus = 'cancelled' then Result := 'cancelled'
  else Result := 'received';
end;

function ProductionLineFor(const AItemId: string; const ALines: TArray<TOrderProductionLine>;
  out ALine: TOrderProductionLine): Boolean;
var
  Candidate: TOrderProductionLine;
begin
  Result := False;
  ALine := Default(TOrderProductionLine);
  for Candidate in ALines do
    if Candidate.OrderItemId = AItemId then
    begin
      ALine := Candidate;
      Exit(True);
    end;
end;

procedure TTableTerminalsController.TabletAttendance(Req: THorseRequest; Res: THorseResponse);
var
  Attendance: TTabletAttendance;
  Body, Row, Line: TJSONObject;
  Items, List: TJSONArray;
  Item: TOrderItem;
  Requests: TArray<TServiceRequest>;
  Request: TServiceRequest;
  Production: TOrderProductionLine;
  Status, Aggregate: string;
  Total, Active, Cancelled, Received, Awaiting, Preparing, Ready, Delivered, Partial: Integer;
begin
  RequireTransport(Req);
  Attendance := TApiScope.Resolve<TOrderService>(Req).GetTabletAttendance(RequestCaller(Req), TerminalSecret(Req),
    QueryValue(Req, 'tab_code'));
  Requests := TApiScope.Resolve<TSelfServiceService>(Req).ListTabletRequests(RequestCaller(Req), TerminalSecret(Req));
  Body := TJSONObject.Create;
  // Com cartões cadastrados o tablet só mostra a conta de quem informa o código.
  Body.AddPair('tab_code_required', TJSONBool.Create(Attendance.TabCodeRequired));
  if Attendance.Present then
  begin
    Row := TJSONObject.Create;
    Row.AddPair('id', Attendance.Id);
    Row.AddPair('number', TJSONNumber.Create(Attendance.Number));
    Row.AddPair('status', Attendance.Status);
    Row.AddPair('opened_at', Attendance.OpenedAt);
    // Fase 9.5: totais oficiais do servidor (o tablet não calcula a conta). Pago = líquido do troco.
    Row.AddPair('subtotal_cents', TJSONNumber.Create(Attendance.Order.SubtotalCents));
    Row.AddPair('service_fee_cents', TJSONNumber.Create(Attendance.Order.ServiceFeeCents));
    Row.AddPair('discount_cents', TJSONNumber.Create(Attendance.Order.DiscountCents));
    Row.AddPair('total_cents', TJSONNumber.Create(Attendance.Order.TotalCents));
    Row.AddPair('paid_cents', TJSONNumber.Create(Attendance.Order.PaidCents - Attendance.Order.ChangeCents));
    Row.AddPair('balance_cents', TJSONNumber.Create(Attendance.Order.BalanceCents));
    Items := TJSONArray.Create;
    Row.AddPair('items', Items);
    Total := 0; Active := 0; Cancelled := 0; Received := 0; Awaiting := 0; Preparing := 0;
    Ready := 0; Delivered := 0; Partial := 0;
    // Consumo da mesa (do tablet e do atendente), sem itens cancelados e sem dados de usuários.
    for Item in Attendance.Order.Items do
      if Item.Status <> isCancelled then
      begin
        Inc(Total);
        Line := TJSONObject.Create;
        Line.AddPair('id', Item.Id);
        Line.AddPair('parent_item_id', Nullable(Item.ParentItemId));
        Line.AddPair('kind', Item.Kind);
        Line.AddPair('description', Item.Description);
        Line.AddPair('quantity', TJSONNumber.Create(Item.Quantity));
        Line.AddPair('unit_price_cents', TJSONNumber.Create(Item.UnitPriceCents));
        Line.AddPair('total_cents', TJSONNumber.Create(Item.TotalCents));
        Line.AddPair('note', Nullable(Item.Note));
        Line.AddPair('status', TOrderRules.ItemStatusText(Item.Status));
        Line.AddPair('origin', Item.Origin);
        Line.AddPair('created_at', Item.CreatedAt);
        if ProductionLineFor(Item.Id, Attendance.Production, Production) then
        begin
          Status := PublicProductionStatus(Production.Status, Production.DeliveredQuantity, Production.Quantity);
          Line.AddPair('delivered_quantity', TJSONNumber.Create(Production.DeliveredQuantity));
        end
        else
        begin
          Status := 'received';
          Line.AddPair('delivered_quantity', TJSONNumber.Create(0));
        end;
        Line.AddPair('production_status', Status);
        // Adicionais de um item principal não contam como linha de produção própria.
        if Item.Kind = 'product' then
        begin
          if Status = 'cancelled' then Inc(Cancelled)
          else
          begin
            Inc(Active);
            if Status = 'received' then Inc(Received)
            else if Status = 'awaiting_preparation' then Inc(Awaiting)
            else if Status = 'preparing' then Inc(Preparing)
            else if Status = 'ready' then Inc(Ready)
            else if Status = 'delivered' then Inc(Delivered)
            else if Status = 'partially_delivered' then Inc(Partial);
          end;
        end;
        Items.AddElement(Line);
      end;
    if (Total > 0) and (Cancelled = Total) and (Active = 0) then Aggregate := 'cancelled'
    else if Active = 0 then Aggregate := 'received'
    else if Delivered = Active then Aggregate := 'delivered'
    else if Partial > 0 then Aggregate := 'partially_delivered'
    else if Preparing > 0 then Aggregate := 'preparing'
    else if Ready > 0 then
    begin
      if Ready = Active then Aggregate := 'ready'
      else Aggregate := 'preparing';
    end
    else if Awaiting > 0 then Aggregate := 'awaiting_preparation'
    else Aggregate := 'received';
    Row.AddPair('production_status', Aggregate);
    Body.AddPair('attendance', Row);
  end
  else
    Body.AddPair('attendance', TJSONNull.Create);
  Body.AddPair('self_open', TJSONBool.Create(Attendance.SelfOpen));
  List := TJSONArray.Create;
  Body.AddPair('requests', List);
  for Request in Requests do
    List.AddElement(RequestJson(Request));
  WriteJson(Res, 200, Body);
end;

procedure TTableTerminalsController.TabletSubmit(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body, Error, Row: TJSONObject;
  Request: TTabletSubmissionRequest;
  Submission: TTabletSubmission;
  Change: TTabletPriceChange;
  Changes: TJSONArray;
begin
  Context := TApiRequestContext.Current(Req);
  RequireTransport(Req);
  RequireCsrf(Req);
  Body := ReadJsonObject(Req);
  try
    Request := ReadSubmission(Body);
  finally
    Body.Free;
  end;
  Submission := TApiScope.Resolve<TOrderService>(Req).SubmitTabletOrder(RequestCaller(Req), TerminalSecret(Req), Request);
  if Length(Submission.PriceChanges) > 0 then
  begin
    // Nada foi gravado: o tablet mostra os valores vigentes e pede nova confirmação.
    Error := TJSONObject.Create;
    Error.AddPair('error', 'price_changed');
    Error.AddPair('request_id', Context.RequestId);
    Changes := TJSONArray.Create;
    Error.AddPair('items', Changes);
    for Change in Submission.PriceChanges do
    begin
      Row := TJSONObject.Create;
      Row.AddPair('index', TJSONNumber.Create(Change.Index));
      Row.AddPair('expected_total_cents', TJSONNumber.Create(Change.ExpectedTotalCents));
      Row.AddPair('total_cents', TJSONNumber.Create(Change.TotalCents));
      Row.AddPair('unit_price_cents', TJSONNumber.Create(Change.UnitPriceCents));
      Changes.AddElement(Row);
    end;
    WriteJson(Res, 409, Error);
    Exit;
  end;
  // 201 no primeiro envio; 200 no reenvio da mesma chave (mesmo resultado, nada duplicado).
  if Submission.Replayed then
    WriteJson(Res, 200, SubmissionJson(Submission))
  else
    WriteJson(Res, 201, SubmissionJson(Submission));
end;

procedure TTableTerminalsController.TabletSubmission(Req: THorseRequest; Res: THorseResponse);
begin
  RequireTransport(Req);
  WriteJson(Res, 200, SubmissionJson(TApiScope.Resolve<TOrderService>(Req).GetTabletSubmission(RequestCaller(Req), TerminalSecret(Req), Req.Params['key'])));
end;

{ Fase 9.5: chamados da mesa }

procedure TTableTerminalsController.TabletCreateRequest(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Request: TServiceRequest;
  Created: Boolean;
begin
  RequireTransport(Req);
  RequireCsrf(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['kind', 'attendance_id', 'tab_code']);
    Request := TApiScope.Resolve<TSelfServiceService>(Req).CreateServiceRequest(RequestCaller(Req), TerminalSecret(Req), TextField(Body, 'kind'), OptionalText(Body, 'attendance_id'), OptionalText(Body, 'tab_code'), Created);
  finally
    Body.Free;
  end;
  // 201 chamado novo; 200 o aberto do mesmo tipo (toque repetido não cria outro).
  if Created then
    WriteJson(Res, 201, RequestJson(Request))
  else
    WriteJson(Res, 200, RequestJson(Request));
end;

function TabsJson(const ATabs: TTableTabs): TJSONObject;
var
  Items: TJSONArray;
  Item: TJSONObject;
  Tab: TTableTab;
begin
  Items := TJSONArray.Create;
  for Tab in ATabs.Tabs do
  begin
    Item := TJSONObject.Create;
    Item.AddPair('attendance_id', Tab.OrderId);
    Item.AddPair('order_number', TJSONNumber.Create(Tab.OrderNumber));
    Item.AddPair('name', Nullable(Tab.Name));
    Item.AddPair('current', TJSONBool.Create(Tab.Current));
    Items.AddElement(Item);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('self_open', TJSONBool.Create(ATabs.SelfOpen));
  Result.AddPair('tab_code_required', TJSONBool.Create(ATabs.CodeRequired));
  Result.AddPair('data', Items);
end;

procedure TTableTerminalsController.TabletCheckTabCard(Req: THorseRequest; Res: THorseResponse);
const
  States: array[TTabCardState] of string = ('unknown', 'inactive', 'free', 'in_use');
var
  Body, Data: TJSONObject;
  Found: TTabCardCheck;
  Suggestions: TJSONArray;
  Code: string;
begin
  RequireTransport(Req);
  RequireCsrf(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['code']);
    Found := TApiScope.Resolve<TSelfServiceService>(Req).CheckTabCard(RequestCaller(Req), TerminalSecret(Req),
      TextField(Body, 'code', True));
  finally
    Body.Free;
  end;
  Data := TJSONObject.Create;
  Data.AddPair('state', States[Found.State]);
  if Found.Code <> '' then
    Data.AddPair('code', Found.Code);
  Suggestions := TJSONArray.Create;
  for Code in Found.Suggestions do
    Suggestions.Add(Code);
  Data.AddPair('suggestions', Suggestions);
  WriteJson(Res, 200, Data);
end;

procedure TTableTerminalsController.TabletTabs(Req: THorseRequest; Res: THorseResponse);
begin
  RequireTransport(Req);
  WriteJson(Res, 200, TabsJson(TApiScope.Resolve<TSelfServiceService>(Req).ListTableTabs(RequestCaller(Req), TerminalSecret(Req))));
end;

procedure TTableTerminalsController.TabletOpenTab(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Tabs: TTableTabs;
begin
  RequireTransport(Req);
  RequireCsrf(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['name', 'pin']);
    Tabs := TApiScope.Resolve<TSelfServiceService>(Req).OpenTableTab(RequestCaller(Req), TerminalSecret(Req),
      TextField(Body, 'name'), OptionalText(Body, 'pin'));
  finally
    Body.Free;
  end;
  WriteJson(Res, 201, TabsJson(Tabs));
end;

procedure TTableTerminalsController.TabletSelectTab(Req: THorseRequest; Res: THorseResponse);
begin
  RequireTransport(Req);
  RequireCsrf(Req);
  WriteJson(Res, 200, TabsJson(TApiScope.Resolve<TSelfServiceService>(Req).SelectTableTab(RequestCaller(Req),
    TerminalSecret(Req), Req.Params['order_id'])));
end;

procedure TTableTerminalsController.TabletCancelRequest(Req: THorseRequest; Res: THorseResponse);
begin
  RequireTransport(Req);
  RequireCsrf(Req);
  WriteJson(Res, 200, RequestJson(TApiScope.Resolve<TSelfServiceService>(Req).CancelServiceRequest(RequestCaller(Req), TerminalSecret(Req), Req.Params['request_id'])));
end;

procedure TTableTerminalsController.ListRequests(Req: THorseRequest; Res: THorseResponse);
var
  Status: string;
  Data: TJSONArray;
  Request: TServiceRequest;
  Body: TJSONObject;
begin
  Status := QueryValue(Req, 'status');
  if (Status <> '') and (Status <> 'open') and (Status <> 'all') then
    raise EApiBadRequest.Create('invalid_status');
  Data := TJSONArray.Create;
  Body := TJSONObject.Create;
  Body.AddPair('data', Data);
  try
    for Request in TApiScope.Resolve<TSelfServiceService>(Req).ListServiceRequests(RequestCaller(Req), Req.Params['establishment_id'], Status <> 'all') do
      Data.AddElement(RequestJson(Request));
  except
    Body.Free;
    raise;
  end;
  WriteJson(Res, 200, Body);
end;

procedure TTableTerminalsController.AcknowledgeRequest(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, RequestJson(TApiScope.Resolve<TSelfServiceService>(Req).AcknowledgeServiceRequest(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['request_id'])));
end;

procedure TTableTerminalsController.ResolveRequest(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, RequestJson(TApiScope.Resolve<TSelfServiceService>(Req).ResolveServiceRequest(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['request_id'])));
end;

function Handle(const E: Exception; const AReply: TErrorReply): Boolean;
begin
  Result := True;
  if E is ETabCardRejected then
    WriteTabCardError(AReply.Response, E.Message, ETabCardRejected(E).Suggestions, AReply.RequestId)
  else if E is ETabletLineRejected then
    // Linha do carrinho recusada; o tablet aponta o item pelo índice.
    WriteTabletLineError(AReply.Response, E.Message, ETabletLineRejected(E).Index, AReply.RequestId)
  else if E is ETerminalDenied then
  begin
    // Credencial do tablet ausente ou revogada: apaga o cookie; o tablet volta ao pareamento.
    ClearTerminalCookie(AReply.Request, AReply.Response);
    AReply.Fail(401, 'invalid_terminal');
  end
  else if E is EPairingThrottled then
    AReply.FailAndRetry(429, 'pairing_temporarily_limited', EPairingThrottled(E).RetryAfter)
  else if E is EPairingRejected then AReply.Fail(422, E.Message)
  else if E is EAttendanceThrottled then
    AReply.FailAndRetry(429, 'attendance_temporarily_limited', EAttendanceThrottled(E).RetryAfter)
  else if E is EAttendanceRejected then AReply.Fail(422, E.Message)
  else if E is ETerminalConflict then AReply.Fail(409, E.Message)
  else
    Result := False;
end;

initialization
  RegisterErrorHandler(Handle);

end.
