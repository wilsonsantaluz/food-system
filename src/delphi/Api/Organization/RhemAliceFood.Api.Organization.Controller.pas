unit RhemAliceFood.Api.Organization.Controller;

// Base dos controllers de grupos, empresas e estabelecimentos (ADR-0004):
//   GET  /v1/<recurso>            listagem paginada (page, page_size, q, active, filtro do pai)
//   POST /v1/<recurso>            criação (201, Location, ETag)
//   GET  /v1/<recurso>/{id}       leitura (ETag)
//   PUT  /v1/<recurso>/{id}       alteração com If-Match (ETag)
// Autenticação antes de ler corpo ou parâmetros: 401 tem precedência sobre 400 (ADR-0013).
// Os códigos de erro deste módulo são preservados (ex.: json_required = 400, invalid_field).

interface

uses
  System.SysUtils, System.JSON, Horse,
  RhemAliceFood.Api.Core.Controller,
  RhemAliceFood.Application.Organization.Types;

type
  EOrganizationBadRequest = class(Exception);
  EOrganizationPreconditionRequired = class(Exception);

  TOrganizationController = class abstract(TApiController)
  private
    function ToJson(const AView: TOrganizationView): TJSONObject;
    function ReadExpectedVersion(const ARequest: THorseRequest): Integer;
    function ReadBody(const ARequest: THorseRequest): TJSONObject;
    function TextField(const AObject: TJSONObject; const AName: string; const AOptional: Boolean = False): string;
    function Authenticate(const ARequest: THorseRequest): string;
    procedure WriteView(const AResponse: THorseResponse; const AStatus: Integer; const AView: TOrganizationView);
    procedure List(Req: THorseRequest; Res: THorseResponse);
    procedure ReadRow(Req: THorseRequest; Res: THorseResponse);
    procedure CreateRow(Req: THorseRequest; Res: THorseResponse);
    procedure UpdateRow(Req: THorseRequest; Res: THorseResponse);
    procedure Save(const ARequest: THorseRequest; const AResponse: THorseResponse; const AId: string);
  protected
    // Recurso atendido: segmento da rota, tipo e nome do campo do pai ('' para grupo).
    function Kind: TOrganizationKind; virtual; abstract;
    function Resource: string; virtual; abstract;
    function ParentField: string; virtual; abstract;
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.Classes,
  RhemAliceFood.Application.Identity.AuthenticateSession,
  RhemAliceFood.Application.Organization.GetOrganization,
  RhemAliceFood.Application.Organization.ListOrganizations,
  RhemAliceFood.Application.Organization.CreateOrganization,
  RhemAliceFood.Application.Organization.UpdateOrganization,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext;

procedure TOrganizationController.RegisterRoutes;
begin
  THorse.Get('/v1/' + Resource, List);
  THorse.Post('/v1/' + Resource, CreateRow);
  THorse.Get('/v1/' + Resource + '/:id', ReadRow);
  THorse.Put('/v1/' + Resource + '/:id', UpdateRow);
end;

function TOrganizationController.ToJson(const AView: TOrganizationView): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AView.Id);
  Result.AddPair('name', AView.Name);
  Result.AddPair('active', TJSONBool.Create(AView.Active));
  Result.AddPair('version', TJSONNumber.Create(AView.Version));
  Result.AddPair('created_at', AView.CreatedAt);
  Result.AddPair('updated_at', AView.UpdatedAt);
  case AView.Kind of
    okCompany:
      Result.AddPair('economic_group_id', AView.ParentId);
    okEstablishment:
      begin
        Result.AddPair('company_id', AView.ParentId);
        if AView.Cnpj = '' then
          Result.AddPair('cnpj', TJSONNull.Create)
        else
          Result.AddPair('cnpj', AView.Cnpj);
      end;
  end;
end;

function TOrganizationController.TextField(const AObject: TJSONObject; const AName: string;
  const AOptional: Boolean): string;
var
  Value: TJSONValue;
begin
  Value := AObject.GetValue(AName);
  if AOptional and ((Value = nil) or (Value is TJSONNull)) then
    Exit('');
  if not (Value is TJSONString) then
    raise EOrganizationBadRequest.Create('invalid_field');
  Result := Value.Value;
end;

function TOrganizationController.ReadExpectedVersion(const ARequest: THorseRequest): Integer;
begin
  // Mesmo formato do contrato comum, com os códigos próprios do módulo.
  try
    Result := ReadIfMatch(ARequest);
  except
    on E: EApiPreconditionRequired do
      raise EOrganizationPreconditionRequired.Create(E.Message);
    on E: EApiBadRequest do
      raise EOrganizationBadRequest.Create(E.Message);
  end;
end;

function TOrganizationController.ReadBody(const ARequest: THorseRequest): TJSONObject;
begin
  try
    Result := ReadJsonObject(ARequest);
  except
    on E: EApiUnsupportedMedia do
      raise EOrganizationBadRequest.Create('json_required');
    on E: EApiBadRequest do
      raise EOrganizationBadRequest.Create(E.Message);
  end;
end;

function TOrganizationController.Authenticate(const ARequest: THorseRequest): string;
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(ARequest);
  Result := BearerToken(ARequest);
  TApiScope.Resolve<TAuthenticateSession>(ARequest).Authenticate(Result, Context.RemoteIp, Context.RequestId);
end;

procedure TOrganizationController.WriteView(const AResponse: THorseResponse; const AStatus: Integer;
  const AView: TOrganizationView);
begin
  WriteEtag(AResponse, AView.Version);
  WriteJson(AResponse, AStatus, ToJson(AView));
end;

procedure TOrganizationController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Token, Active: string;
  Filter: TOrganizationFilter;
  Page: TOrganizationPage;
  Data: TJSONArray;
  I: Integer;
begin
  Token := Authenticate(Req);
  Context := TApiRequestContext.Current(Req);
  Filter := TOrganizationFilter.Default;
  if (QueryValue(Req, 'page') <> '') and not TryStrToInt(QueryValue(Req, 'page'), Filter.Page) then
    raise EOrganizationBadRequest.Create('invalid_page');
  if (QueryValue(Req, 'page_size') <> '') and not TryStrToInt(QueryValue(Req, 'page_size'), Filter.PageSize) then
    raise EOrganizationBadRequest.Create('invalid_page_size');
  Filter.Query := QueryValue(Req, 'q');
  Active := QueryValue(Req, 'active');
  if Active = 'true' then
    Filter.Active := 1
  else if Active = 'false' then
    Filter.Active := 0
  else if Active <> '' then
    raise EOrganizationBadRequest.Create('invalid_active_filter');
  if ParentField <> '' then
    Filter.ParentId := QueryValue(Req, ParentField);
  Page := TApiScope.Resolve<TListOrganizations>(Req).Execute(Token, Kind, Filter,
    Context.RequestId, Context.RemoteIp);
  Data := TJSONArray.Create;
  for I := 0 to High(Page.Items) do
    Data.AddElement(ToJson(Page.Items[I]));
  WriteJson(Res, 200, ListEnvelope(Data, Page.Page, Page.PageSize, Page.Total));
end;

procedure TOrganizationController.ReadRow(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Token: string;
begin
  Token := Authenticate(Req);
  Context := TApiRequestContext.Current(Req);
  WriteView(Res, 200, TApiScope.Resolve<TGetOrganization>(Req).Execute(Token, Kind, Req.Params['id'],
    Context.RequestId, Context.RemoteIp));
end;

procedure TOrganizationController.CreateRow(Req: THorseRequest; Res: THorseResponse);
begin
  Save(Req, Res, '');
end;

procedure TOrganizationController.UpdateRow(Req: THorseRequest; Res: THorseResponse);
begin
  Save(Req, Res, Req.Params['id']);
end;

procedure TOrganizationController.Save(const ARequest: THorseRequest; const AResponse: THorseResponse;
  const AId: string);
var
  Context: TApiRequestContext;
  Token, Name, Parent, Cnpj: string;
  Body: TJSONObject;
  Value: TJSONValue;
  Seen: TStringList;
  View: TOrganizationView;
  I, Expected: Integer;
  Active, Updating, Allowed: Boolean;
begin
  Token := Authenticate(ARequest);
  Context := TApiRequestContext.Current(ARequest);
  Updating := AId <> '';
  Expected := 0;
  if Updating then
    Expected := ReadExpectedVersion(ARequest);
  Body := ReadBody(ARequest);
  Seen := TStringList.Create;
  try
    Seen.CaseSensitive := True;
    for I := 0 to Body.Count - 1 do
    begin
      Name := Body.Pairs[I].JsonString.Value;
      Allowed := (Name = 'name') or (Updating and (Name = 'active')) or
        ((Kind = okEstablishment) and (Name = 'cnpj')) or
        (not Updating and (ParentField <> '') and (Name = ParentField));
      if not Allowed or (Seen.IndexOf(Name) >= 0) then
        raise EOrganizationBadRequest.Create('invalid_fields');
      Seen.Add(Name);
    end;
    Name := TextField(Body, 'name');
    Parent := '';
    Cnpj := '';
    Active := True;
    if not Updating and (ParentField <> '') then
      Parent := TextField(Body, ParentField);
    if Kind = okEstablishment then
      Cnpj := TextField(Body, 'cnpj', True);
    if Updating then
    begin
      Value := Body.GetValue('active');
      if not (Value is TJSONBool) then
        raise EOrganizationBadRequest.Create('invalid_active');
      Active := TJSONBool(Value).AsBoolean;
    end;
  finally
    Seen.Free;
    Body.Free;
  end;
  if Updating then
  begin
    View := TApiScope.Resolve<TUpdateOrganization>(ARequest).Execute(Token, Kind, AId, Name, Cnpj,
      Active, Expected, Context.RequestId, Context.RemoteIp);
    WriteView(AResponse, 200, View);
  end
  else
  begin
    View := TApiScope.Resolve<TCreateOrganization>(ARequest).Execute(Token, Kind, Name, Parent, Cnpj,
      Context.RequestId, Context.RemoteIp);
    AResponse.AddHeader('Location', '/v1/' + Resource + '/' + View.Id);
    WriteView(AResponse, 201, View);
  end;
end;

end.
