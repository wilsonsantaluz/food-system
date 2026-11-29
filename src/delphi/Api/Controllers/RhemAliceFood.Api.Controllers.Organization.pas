unit RhemAliceFood.Api.Controllers.Organization;

// Base dos controllers de grupos, empresas e estabelecimentos (ADR-0004):
//   GET  /v1/<recurso>            listagem paginada (page, page_size, q, active, filtro do pai)
//   POST /v1/<recurso>            criação (201, Location, ETag)
//   GET  /v1/<recurso>/{id}       leitura (ETag)
//   PUT  /v1/<recurso>/{id}       alteração com If-Match (ETag)
// Ordem das verificações (contrato): caminho → Origin → Host → autenticação (401) →
// método/corpo. Os códigos de erro deste módulo são preservados (ex.: json_required = 400).

interface

uses
  System.SysUtils, System.JSON, IdCustomHTTPServer,
  RhemAliceFood.Api.Controllers.Base,
  RhemAliceFood.Application.DTOs.Organization,
  RhemAliceFood.Application.Services.Organization,
  RhemAliceFood.Application.Services.Security;

type
  EOrganizationBadRequest = class(Exception);
  EOrganizationPreconditionRequired = class(Exception);

  TOrganizationController = class abstract(TApiController)
  private
    FFactory: IOrganizationServiceFactory;
    FSecurity: ISecurityServiceFactory;
    FPort: Word;
    function ToJson(const AView: TOrganizationView): TJSONObject;
    function ReadExpectedVersion(ARequest: TIdHTTPRequestInfo): Integer;
    function ReadBody(ARequest: TIdHTTPRequestInfo): TJSONObject;
    function TextField(const AObject: TJSONObject; const AName: string; const AOptional: Boolean = False): string;
    procedure WriteList(AResponse: TIdHTTPResponseInfo; const APage: TOrganizationPage);
  protected
    // Recurso atendido: segmento da rota, tipo e nome do campo do pai ('' para grupo).
    function Kind: TOrganizationKind; virtual; abstract;
    function Resource: string; virtual; abstract;
    function ParentField: string; virtual; abstract;
  public
    constructor Create(const AFactory: IOrganizationServiceFactory;
      const ASecurity: ISecurityServiceFactory; const APort: Word);
    function Handle(ARequest: TIdHTTPRequestInfo; AResponse: TIdHTTPResponseInfo;
      const ARequestId: string): Boolean; override;
  end;

implementation

uses
  System.Classes;

constructor TOrganizationController.Create(const AFactory: IOrganizationServiceFactory;
  const ASecurity: ISecurityServiceFactory; const APort: Word);
begin
  inherited Create;
  FFactory := AFactory;
  FSecurity := ASecurity;
  FPort := APort;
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

function TOrganizationController.ReadExpectedVersion(ARequest: TIdHTTPRequestInfo): Integer;
var
  Etag, Digits: string;
  C: Char;
begin
  Etag := Trim(ARequest.RawHeaders.Values['If-Match']);
  if Etag = '' then
    raise EOrganizationPreconditionRequired.Create('if_match_required');
  if (Length(Etag) < 3) or (Etag[1] <> '"') or (Etag[Length(Etag)] <> '"') then
    raise EOrganizationBadRequest.Create('invalid_if_match');
  Digits := Copy(Etag, 2, Length(Etag) - 2);
  if not CharInSet(Digits[1], ['1'..'9']) then
    raise EOrganizationBadRequest.Create('invalid_if_match');
  for C in Digits do
    if not CharInSet(C, ['0'..'9']) then
      raise EOrganizationBadRequest.Create('invalid_if_match');
  if not TryStrToInt(Digits, Result) then
    raise EOrganizationBadRequest.Create('invalid_if_match');
end;

function TOrganizationController.ReadBody(ARequest: TIdHTTPRequestInfo): TJSONObject;
var
  ContentType: string;
  Separator: Integer;
  Stream: TStringStream;
  Json: TJSONValue;
begin
  ContentType := ARequest.ContentType;
  Separator := Pos(';', ContentType);
  if Separator > 0 then
    ContentType := Copy(ContentType, 1, Separator - 1);
  if not SameText(Trim(ContentType), 'application/json') then
    raise EOrganizationBadRequest.Create('json_required');
  if (ARequest.PostStream = nil) or (ARequest.PostStream.Size > 16384) then
    raise EOrganizationBadRequest.Create('invalid_body');
  Stream := TStringStream.Create('', TEncoding.UTF8);
  try
    ARequest.PostStream.Position := 0;
    Stream.CopyFrom(ARequest.PostStream, 0);
    Json := TJSONObject.ParseJSONValue(Stream.DataString);
  finally
    Stream.Free;
  end;
  if not (Json is TJSONObject) then
  begin
    Json.Free;
    raise EOrganizationBadRequest.Create('invalid_json');
  end;
  Result := TJSONObject(Json);
end;

procedure TOrganizationController.WriteList(AResponse: TIdHTTPResponseInfo; const APage: TOrganizationPage);
var
  Body, Meta: TJSONObject;
  Data: TJSONArray;
  I: Integer;
begin
  Body := TJSONObject.Create;
  try
    Data := TJSONArray.Create;
    Body.AddPair('data', Data);
    for I := 0 to High(APage.Items) do
      Data.AddElement(ToJson(APage.Items[I]));
    Meta := TJSONObject.Create;
    Body.AddPair('meta', Meta);
    Meta.AddPair('page', TJSONNumber.Create(APage.Page));
    Meta.AddPair('page_size', TJSONNumber.Create(APage.PageSize));
    Meta.AddPair('total', TJSONNumber.Create(APage.Total));
    AResponse.ResponseNo := 200;
    AResponse.ContentText := Body.ToJSON;
  finally
    Body.Free;
  end;
end;

function TOrganizationController.Handle(ARequest: TIdHTTPRequestInfo; AResponse: TIdHTTPResponseInfo;
  const ARequestId: string): Boolean;
var
  Segments: TArray<string>;
  Id, Token, Authorization, Name, Parent, Cnpj: string;
  Service: TOrganizationService;
  Security: TSecurityService;
  View: TOrganizationView;
  Filter: TOrganizationFilter;
  Body, Output: TJSONObject;
  Value: TJSONValue;
  Seen: TStringList;
  I, Expected: Integer;
  Active, Updating, Allowed: Boolean;
begin
  Result := False;
  Segments := ARequest.Document.Split(['/']);
  if (Length(Segments) < 3) or (Length(Segments) > 4) or (Segments[0] <> '') or
    (Segments[1] <> 'v1') or (Segments[2] <> Resource) then
    Exit;
  Result := True;
  Id := '';
  if Length(Segments) = 4 then
  begin
    Id := Segments[3];
    if Id = '' then
      raise EOrganizationBadRequest.Create('invalid_path');
  end;
  if ARequest.RawHeaders.Values['Origin'] <> '' then
    raise EOrganizationForbidden.Create('browser_integration_not_enabled');
  if not SameText(ARequest.Host, Format('127.0.0.1:%d', [FPort])) and
    not ((FPort = 80) and SameText(ARequest.Host, '127.0.0.1')) then
    raise EOrganizationBadRequest.Create('invalid_host');
  Authorization := ARequest.RawHeaders.Values['Authorization'];
  Token := '';
  if SameText(Copy(Authorization, 1, 7), 'Bearer ') then
    Token := Copy(Authorization, 8, MaxInt);

  // Autenticação antes de ler corpo ou parâmetros: 401 tem precedência sobre 400 (ADR-0013).
  Security := FSecurity.CreateService;
  try
    Security.Authenticate(Token, ARequest.RemoteIP, ARequestId);
  finally
    Security.Free;
  end;

  Service := FFactory.CreateOrganizationService;
  try
    if ARequest.Command = 'GET' then
    begin
      if Id = '' then
      begin
        Filter := TOrganizationFilter.Default;
        if (ARequest.Params.Values['page'] <> '') and
          not TryStrToInt(ARequest.Params.Values['page'], Filter.Page) then
          raise EOrganizationBadRequest.Create('invalid_page');
        if (ARequest.Params.Values['page_size'] <> '') and
          not TryStrToInt(ARequest.Params.Values['page_size'], Filter.PageSize) then
          raise EOrganizationBadRequest.Create('invalid_page_size');
        Filter.Query := ARequest.Params.Values['q'];
        if ARequest.Params.Values['active'] = 'true' then
          Filter.Active := 1
        else if ARequest.Params.Values['active'] = 'false' then
          Filter.Active := 0
        else if ARequest.Params.Values['active'] <> '' then
          raise EOrganizationBadRequest.Create('invalid_active_filter');
        if ParentField <> '' then
          Filter.ParentId := ARequest.Params.Values[ParentField];
        WriteList(AResponse, Service.List(Token, Kind, Filter, ARequestId, ARequest.RemoteIP));
        Exit;
      end;
      View := Service.Read(Token, Kind, Id, ARequestId, ARequest.RemoteIP);
    end
    else if ((ARequest.Command = 'POST') and (Id = '')) or ((ARequest.Command = 'PUT') and (Id <> '')) then
    begin
      Updating := ARequest.Command = 'PUT';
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
        if Updating then
          View := Service.UpdateRow(Token, Kind, Id, Name, Cnpj, Active, Expected, ARequestId, ARequest.RemoteIP)
        else
          View := Service.CreateRow(Token, Kind, Name, Parent, Cnpj, ARequestId, ARequest.RemoteIP);
      finally
        Seen.Free;
        Body.Free;
      end;
    end
    else
    begin
      AResponse.ResponseNo := 405;
      AResponse.CustomHeaders.Values['Allow'] := 'GET, POST, PUT';
      AResponse.ContentText := '{"error":"method_not_allowed","request_id":"' + ARequestId + '"}';
      Exit;
    end;

    if ARequest.Command = 'POST' then
    begin
      AResponse.ResponseNo := 201;
      AResponse.CustomHeaders.Values['Location'] := ARequest.Document + '/' + View.Id;
    end
    else
      AResponse.ResponseNo := 200;
    AResponse.CustomHeaders.Values['ETag'] := '"' + IntToStr(View.Version) + '"';
    Output := ToJson(View);
    try
      AResponse.ContentText := Output.ToJSON;
    finally
      Output.Free;
    end;
  finally
    Service.Free;
  end;
end;

end.
