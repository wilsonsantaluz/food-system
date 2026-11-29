unit RhemAliceFood.Api.Organization;

interface

uses
  System.SysUtils, IdCustomHTTPServer,
  RhemAliceFood.Application.Organization, RhemAliceFood.Application.Security;

type
  EOrganizationBadRequest = class(Exception);
  EOrganizationPreconditionRequired = class(Exception);

  TOrganizationHttpAdapter = class
  private
    FFactory: IOrganizationServiceFactory;
    FSecurity: ISecurityServiceFactory;
    FPort: Word;
  public
    constructor Create(const AFactory: IOrganizationServiceFactory;
      const ASecurity: ISecurityServiceFactory; const APort: Word);
    function Handle(ARequest: TIdHTTPRequestInfo; AResponse: TIdHTTPResponseInfo;
      const ARequestId: string): Boolean;
  end;

implementation

uses
  System.Classes, System.JSON, RhemAliceFood.Domain.Organization;

function JsonView(const AView: TOrganizationView): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AView.Entity.Id); Result.AddPair('name', AView.Entity.Name);
  Result.AddPair('active', TJSONBool.Create(AView.Entity.Active));
  Result.AddPair('version', TJSONNumber.Create(AView.Entity.Version));
  Result.AddPair('created_at', AView.CreatedAt); Result.AddPair('updated_at', AView.UpdatedAt);
  case AView.Entity.Kind of
    okCompany: Result.AddPair('economic_group_id', AView.Entity.ParentId);
    okEstablishment:
      begin
        Result.AddPair('company_id', AView.Entity.ParentId);
        if AView.Entity.Cnpj.Value = '' then Result.AddPair('cnpj', TJSONNull.Create)
        else Result.AddPair('cnpj', AView.Entity.Cnpj.Value);
      end;
  end;
end;

function TextField(const AObject: TJSONObject; const AName: string; const AOptional: Boolean = False): string;
var Value: TJSONValue;
begin
  Value := AObject.GetValue(AName);
  if AOptional and ((Value = nil) or (Value is TJSONNull)) then Exit('');
  if not (Value is TJSONString) then raise EOrganizationBadRequest.Create('invalid_field');
  Result := Value.Value;
end;

constructor TOrganizationHttpAdapter.Create(const AFactory: IOrganizationServiceFactory;
  const ASecurity: ISecurityServiceFactory; const APort: Word);
begin inherited Create; FFactory := AFactory; FSecurity := ASecurity; FPort := APort; end;

function TOrganizationHttpAdapter.Handle(ARequest: TIdHTTPRequestInfo; AResponse: TIdHTTPResponseInfo;
  const ARequestId: string): Boolean;
var
  Segments: TArray<string>;
  Kind: TOrganizationKind;
  Id, Token, Authorization, Name, Parent, Cnpj, ContentType, Etag, Digits, ParentName: string;
  Service: TOrganizationService;
  Security: TSecurityService;
  View: TOrganizationView;
  Page: TOrganizationPage;
  Filter: TOrganizationFilter;
  Body, Meta: TJSONObject;
  Data: TJSONArray;
  Json, Value: TJSONValue;
  Stream: TStringStream;
  Seen: TStringList;
  I, Expected, Separator: Integer;
  Active, Updating, Allowed: Boolean;
  C: Char;
begin
  Result := False;
  Segments := ARequest.Document.Split(['/']);
  if (Length(Segments) < 3) or (Length(Segments) > 4) or (Segments[0] <> '') or (Segments[1] <> 'v1') then Exit;
  if Segments[2] = 'economic-groups' then Kind := okEconomicGroup
  else if Segments[2] = 'companies' then Kind := okCompany
  else if Segments[2] = 'establishments' then Kind := okEstablishment
  else Exit;
  Result := True; Id := '';
  if Length(Segments) = 4 then
  begin Id := Segments[3]; if Id = '' then raise EOrganizationBadRequest.Create('invalid_path'); end;
  if ARequest.RawHeaders.Values['Origin'] <> '' then raise EOrganizationForbidden.Create('browser_integration_not_enabled');
  if not SameText(ARequest.Host, Format('127.0.0.1:%d', [FPort])) and
    not ((FPort = 80) and SameText(ARequest.Host, '127.0.0.1')) then
    raise EOrganizationBadRequest.Create('invalid_host');
  Authorization := ARequest.RawHeaders.Values['Authorization']; Token := '';
  if SameText(Copy(Authorization, 1, 7), 'Bearer ') then Token := Copy(Authorization, 8, MaxInt);
  Security := FSecurity.CreateService;
  try Security.Authenticate(Token, ARequest.RemoteIP, ARequestId); finally Security.Free; end;
  Service := FFactory.CreateOrganizationService;
  try
    if ARequest.Command = 'GET' then
    begin
      if Id <> '' then View := Service.Read(Token, Kind, Id, ARequestId, ARequest.RemoteIP)
      else
      begin
        Filter := TOrganizationFilter.Default;
        if ARequest.Params.Values['page'] <> '' then
          if not TryStrToInt(ARequest.Params.Values['page'], Filter.Page) then raise EOrganizationBadRequest.Create('invalid_page');
        if ARequest.Params.Values['page_size'] <> '' then
          if not TryStrToInt(ARequest.Params.Values['page_size'], Filter.PageSize) then raise EOrganizationBadRequest.Create('invalid_page_size');
        Filter.Query := ARequest.Params.Values['q'];
        if ARequest.Params.Values['active'] = 'true' then Filter.Active := 1
        else if ARequest.Params.Values['active'] = 'false' then Filter.Active := 0
        else if ARequest.Params.Values['active'] <> '' then raise EOrganizationBadRequest.Create('invalid_active_filter');
        if Kind = okCompany then Filter.ParentId := ARequest.Params.Values['economic_group_id'];
        if Kind = okEstablishment then Filter.ParentId := ARequest.Params.Values['company_id'];
        Page := Service.List(Token, Kind, Filter, ARequestId, ARequest.RemoteIP);
        Body := TJSONObject.Create;
        try
          Data := TJSONArray.Create; Body.AddPair('data', Data);
          for I := 0 to High(Page.Items) do Data.AddElement(JsonView(Page.Items[I]));
          Meta := TJSONObject.Create; Body.AddPair('meta', Meta);
          Meta.AddPair('page', TJSONNumber.Create(Page.Page)); Meta.AddPair('page_size', TJSONNumber.Create(Page.PageSize));
          Meta.AddPair('total', TJSONNumber.Create(Page.Total));
          AResponse.ResponseNo := 200; AResponse.ContentText := Body.ToJSON;
        finally Body.Free; end;
        Exit;
      end;
    end
    else if ((ARequest.Command = 'POST') and (Id = '')) or ((ARequest.Command = 'PUT') and (Id <> '')) then
    begin
      Updating := ARequest.Command = 'PUT'; Expected := 0;
      if Updating then
      begin
        Etag := Trim(ARequest.RawHeaders.Values['If-Match']);
        if Etag = '' then raise EOrganizationPreconditionRequired.Create('if_match_required');
        if (Length(Etag) < 3) or (Etag[1] <> '"') or (Etag[Length(Etag)] <> '"') then
          raise EOrganizationBadRequest.Create('invalid_if_match');
        Digits := Copy(Etag, 2, Length(Etag) - 2);
        if not CharInSet(Digits[1], ['1'..'9']) then raise EOrganizationBadRequest.Create('invalid_if_match');
        for C in Digits do if not CharInSet(C, ['0'..'9']) then raise EOrganizationBadRequest.Create('invalid_if_match');
        if not TryStrToInt(Digits, Expected) then raise EOrganizationBadRequest.Create('invalid_if_match');
      end;
      ContentType := ARequest.ContentType; Separator := Pos(';', ContentType);
      if Separator > 0 then ContentType := Copy(ContentType, 1, Separator - 1);
      if not SameText(Trim(ContentType), 'application/json') then raise EOrganizationBadRequest.Create('json_required');
      if (ARequest.PostStream = nil) or (ARequest.PostStream.Size > 16384) then raise EOrganizationBadRequest.Create('invalid_body');
      Stream := TStringStream.Create('', TEncoding.UTF8);
      try ARequest.PostStream.Position := 0; Stream.CopyFrom(ARequest.PostStream, 0); Json := TJSONObject.ParseJSONValue(Stream.DataString);
      finally Stream.Free; end;
      try
        if not (Json is TJSONObject) then raise EOrganizationBadRequest.Create('invalid_json');
        Body := TJSONObject(Json); Seen := TStringList.Create;
        try
          Seen.CaseSensitive := True; ParentName := '';
          if Kind = okCompany then ParentName := 'economic_group_id';
          if Kind = okEstablishment then ParentName := 'company_id';
          for I := 0 to Body.Count - 1 do
          begin
            Name := Body.Pairs[I].JsonString.Value;
            Allowed := (Name = 'name') or (Updating and (Name = 'active')) or
              ((Kind = okEstablishment) and (Name = 'cnpj')) or (not Updating and (ParentName <> '') and (Name = ParentName));
            if not Allowed or (Seen.IndexOf(Name) >= 0) then raise EOrganizationBadRequest.Create('invalid_fields');
            Seen.Add(Name);
          end;
          Name := TextField(Body, 'name'); Parent := ''; Cnpj := ''; Active := True;
          if not Updating and (ParentName <> '') then Parent := TextField(Body, ParentName);
          if Kind = okEstablishment then Cnpj := TextField(Body, 'cnpj', True);
          if Updating then
          begin
            Value := Body.GetValue('active');
            if not (Value is TJSONBool) then raise EOrganizationBadRequest.Create('invalid_active');
            Active := TJSONBool(Value).AsBoolean;
          end;
          if Updating then View := Service.UpdateRow(Token, Kind, Id, Name, Cnpj, Active, Expected, ARequestId, ARequest.RemoteIP)
          else View := Service.CreateRow(Token, Kind, Name, Parent, Cnpj, ARequestId, ARequest.RemoteIP);
        finally Seen.Free; end;
      finally Json.Free; end;
    end
    else
    begin
      AResponse.ResponseNo := 405; AResponse.CustomHeaders.Values['Allow'] := 'GET, POST, PUT';
      AResponse.ContentText := '{"error":"method_not_allowed","request_id":"' + ARequestId + '"}'; Exit;
    end;
    if (ARequest.Command = 'POST') then
    begin
      AResponse.ResponseNo := 201;
      AResponse.CustomHeaders.Values['Location'] := ARequest.Document + '/' + View.Entity.Id;
    end
    else AResponse.ResponseNo := 200;
    AResponse.CustomHeaders.Values['ETag'] := '"' + IntToStr(View.Entity.Version) + '"';
    Body := JsonView(View); try AResponse.ContentText := Body.ToJSON; finally Body.Free; end;
  finally Service.Free; end;
end;

end.
