unit RhemAliceFood.Api.Records.Controller;

// Rotas dos cadastros ainda no motor declarativo (ADR-0008/0011), registradas a partir do
// TResourceCatalog: /v1/{companies|establishments}/{id}/{recurso}[/{id}]. Saem nos próximos lotes.

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller, RhemAliceFood.Domain.Rules.Resources;

type
  TRecordsController = class(TApiController)
  private
    procedure RegisterResource(const ARule: TResourceRule);
    procedure List(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
    procedure CreateRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
    procedure ReadRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
    procedure UpdateRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
    procedure DeleteRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.Errors,
  System.SysUtils, System.Classes, System.JSON,
  RhemAliceFood.Application.Services.Records, RhemAliceFood.Api.Common,
  RhemAliceFood.Api.Core.RequestContext;

function RowJson(const ARule: TResourceRule; const ARow: TRecordRow): TJSONObject;
var
  Value: TFieldValue;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ARow.Id);
  Result.AddPair('company_id', ARow.Scope.CompanyId);
  if ARule.Scope = rsEstablishment then
    Result.AddPair('establishment_id', ARow.Scope.EstablishmentId);
  for Value in ARow.Values do
    if Value.IsNull then
      Result.AddPair(Value.Name, TJSONNull.Create)
    else
      case Value.Kind of
        fkBoolean: Result.AddPair(Value.Name, TJSONBool.Create(Value.Number = 1));
        fkInteger, fkMoney: Result.AddPair(Value.Name, TJSONNumber.Create(Value.Number));
      else
        Result.AddPair(Value.Name, Value.Text);
      end;
  Result.AddPair('active', TJSONBool.Create(ARow.Active));
  Result.AddPair('version', TJSONNumber.Create(ARow.Version));
  Result.AddPair('created_at', ARow.CreatedAt);
  Result.AddPair('updated_at', ARow.UpdatedAt);
end;

function ReadFilters(const ARequest: THorseRequest; const ARule: TResourceRule): TResourceValues;
var
  Field: TFieldRule;
  Value: TFieldValue;
  Text: string;
begin
  Result := nil;
  for Field in ARule.Fields do
  begin
    if not Field.Filter then
      Continue;
    Text := QueryValue(ARequest, Field.Name);
    if Text = '' then
      Continue;
    Value := Default(TFieldValue);
    Value.Name := Field.Name;
    Value.Kind := Field.Kind;
    Value.Text := LowerCase(Text);
    if (Field.Kind = fkReference) and not IsCanonicalId(Value.Text) then
      raise EResourceValidation.Create('invalid_filter:' + Field.Name);
    if (Field.Kind = fkChoice) and (Pos(',' + Value.Text + ',', ',' + Field.Choices + ',') = 0) then
      raise EResourceValidation.Create('invalid_filter:' + Field.Name);
    Result := Result + [Value];
  end;
end;

// Escopo (empresa ou estabelecimento) do primeiro parâmetro da rota; ID não canônico é 404.
function ScopeOf(const ARequest: THorseRequest; const AScope: TResourceScope): TRecordScope;
var
  Id: string;
begin
  Result := Default(TRecordScope);
  if AScope = rsCompany then
    Id := ARequest.Params['company_id']
  else
    Id := ARequest.Params['establishment_id'];
  if not IsCanonicalId(Id) then
    raise ERecordNotFound.Create('not_found');
  if AScope = rsCompany then
    Result.CompanyId := LowerCase(Id)
  else
    Result.EstablishmentId := LowerCase(Id);
end;

function Service(const ARequest: THorseRequest): TRecordService;
begin
  Result := TApiScope.Resolve<TRecordService>(ARequest);
end;

procedure TRecordsController.RegisterRoutes;
var
  Rule: TResourceRule;
begin
  for Rule in TResourceCatalog.All do
    RegisterResource(Rule);
end;

procedure TRecordsController.RegisterResource(const ARule: TResourceRule);
var
  Base: string;
begin
  // ARule é parâmetro: cada closure captura a sua própria regra.
  if ARule.Scope = rsCompany then
    Base := '/v1/companies/:company_id/' + ARule.Route
  else
    Base := '/v1/establishments/:establishment_id/' + ARule.Route;
  THorse.Get(Base,
    procedure(Req: THorseRequest; Res: THorseResponse)
    begin
      List(ARule, Req, Res);
    end);
  THorse.Post(Base,
    procedure(Req: THorseRequest; Res: THorseResponse)
    begin
      CreateRow(ARule, Req, Res);
    end);
  THorse.Get(Base + '/:id',
    procedure(Req: THorseRequest; Res: THorseResponse)
    begin
      ReadRow(ARule, Req, Res);
    end);
  THorse.Put(Base + '/:id',
    procedure(Req: THorseRequest; Res: THorseResponse)
    begin
      UpdateRow(ARule, Req, Res);
    end);
  // Fase 9.9: exclusão definitiva; 409 record_in_use para registros com dependências.
  THorse.Delete(Base + '/:id',
    procedure(Req: THorseRequest; Res: THorseResponse)
    begin
      DeleteRow(ARule, Req, Res);
    end);
end;

procedure TRecordsController.List(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Query: TRecordQuery;
  Page: TRecordPage;
  Row: TRecordRow;
  Items: TJSONArray;
begin
  Scope := ScopeOf(Req, ARule.Scope);
  Context := TApiRequestContext.Current(Req);
  Query := TRecordQuery.Default;
  ReadPaging(Req, Query.Page, Query.PageSize, Query.Active);
  Query.Search := QueryValue(Req, 'q');
  Query.Filters := ReadFilters(Req, ARule);
  // sort=campo (ascendente) ou sort=-campo (descendente); validado contra a regra do recurso.
  Query.SortField := QueryValue(Req, 'sort');
  if Query.SortField.StartsWith('-') then
  begin
    Query.SortDescending := True;
    Query.SortField := Query.SortField.Substring(1);
  end;
  Page := Service(Req).List(BearerToken(Req), ARule, Scope, Query, Context.RequestId, Context.RemoteIp);
  Items := TJSONArray.Create;
  for Row in Page.Items do
    Items.AddElement(RowJson(ARule, Row));
  WriteJson(Res, 200, ListEnvelope(Items, Page.Page, Page.PageSize, Page.Total));
end;

procedure TRecordsController.CreateRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Body: TJSONObject;
  Row: TRecordRow;
begin
  Scope := ScopeOf(Req, ARule.Scope);
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Row := Service(Req).CreateRow(BearerToken(Req), ARule, Scope, ToRawValues(Body), Context.RequestId,
      Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Row.Id);
  WriteEtag(Res, Row.Version);
  WriteJson(Res, 201, RowJson(ARule, Row));
end;

procedure TRecordsController.ReadRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Row: TRecordRow;
begin
  Scope := ScopeOf(Req, ARule.Scope);
  Context := TApiRequestContext.Current(Req);
  Row := Service(Req).Read(BearerToken(Req), ARule, Scope, Req.Params['id'], Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Row.Version);
  WriteJson(Res, 200, RowJson(ARule, Row));
end;

procedure TRecordsController.UpdateRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Expected: Integer;
  Body: TJSONObject;
  Row: TRecordRow;
begin
  Scope := ScopeOf(Req, ARule.Scope);
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Row := Service(Req).UpdateRow(BearerToken(Req), ARule, Scope, Req.Params['id'], ToRawValues(Body), Expected,
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Row.Version);
  WriteJson(Res, 200, RowJson(ARule, Row));
end;

procedure TRecordsController.DeleteRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Expected: Integer;
begin
  Scope := ScopeOf(Req, ARule.Scope);
  Context := TApiRequestContext.Current(Req);
  // Exclusão usa o mesmo controle de concorrência das demais alterações.
  Expected := ReadIfMatch(Req);
  Service(Req).DeleteRow(BearerToken(Req), ARule, Scope, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
