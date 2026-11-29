unit RhemAliceFood.Api.Common;

// Utilitários dos adaptadores HTTP Indy: validação de origem local, token Bearer,
// leitura de JSON com limite de tamanho, If-Match e envelopes de resposta.

interface

uses
  System.SysUtils, System.JSON, IdCustomHTTPServer, RhemAliceFood.Domain.Rules.Resources;

type
  EApiBadRequest = class(Exception);
  EApiPreconditionRequired = class(Exception);
  EApiUnsupportedMedia = class(Exception);
  EApiMethodNotAllowed = class(Exception);
  EApiForbidden = class(Exception);

const
  MaxJsonBytes = 16384;
  MaxImageUploadBytes = 720000; // base64 de até 512 KiB + campos

// Rejeita navegador (Origin) e Host diferente do loopback configurado.
procedure CheckLocalRequest(const ARequest: TIdHTTPRequestInfo; const APort: Word);
function BearerToken(const ARequest: TIdHTTPRequestInfo): string;
function ReadJsonObject(const ARequest: TIdHTTPRequestInfo; const AMaxBytes: Integer = MaxJsonBytes): TJSONObject;
function ReadIfMatch(const ARequest: TIdHTTPRequestInfo): Integer;
function ToRawValues(const AObject: TJSONObject): TArray<TRawValue>;
function TextField(const AObject: TJSONObject; const AName: string; const AOptional: Boolean = False): string;
function BoolField(const AObject: TJSONObject; const AName: string): Boolean;
procedure RequireOnlyFields(const AObject: TJSONObject; const AAllowed: array of string);
procedure ReadPaging(const ARequest: TIdHTTPRequestInfo; out APage, APageSize, AActive: Integer);
function ListEnvelope(const AData: TJSONArray; const APage, APageSize: Integer; const ATotal: Int64): TJSONObject;
procedure WriteJson(const AResponse: TIdHTTPResponseInfo; const AStatus: Integer; const ABody: TJSONValue);
procedure WriteEtag(const AResponse: TIdHTTPResponseInfo; const AVersion: Integer);
procedure MethodNotAllowed(const AResponse: TIdHTTPResponseInfo; const AAllow: string);

implementation

uses
  System.Classes, System.StrUtils;

procedure CheckLocalRequest(const ARequest: TIdHTTPRequestInfo; const APort: Word);
begin
  if ARequest.RawHeaders.Values['Origin'] <> '' then
    raise EApiForbidden.Create('browser_integration_not_enabled');
  if not SameText(ARequest.Host, Format('127.0.0.1:%d', [APort])) and
    not ((APort = 80) and SameText(ARequest.Host, '127.0.0.1')) then
    raise EApiBadRequest.Create('invalid_host');
end;

function BearerToken(const ARequest: TIdHTTPRequestInfo): string;
var Authorization: string;
begin
  Authorization := ARequest.RawHeaders.Values['Authorization'];
  Result := '';
  if SameText(Copy(Authorization, 1, 7), 'Bearer ') then Result := Copy(Authorization, 8, MaxInt);
end;

function ReadJsonObject(const ARequest: TIdHTTPRequestInfo; const AMaxBytes: Integer): TJSONObject;
var ContentType: string; Separator: Integer; Stream: TStringStream; Value: TJSONValue;
begin
  ContentType := ARequest.ContentType; Separator := Pos(';', ContentType);
  if Separator > 0 then ContentType := Copy(ContentType, 1, Separator - 1);
  if not SameText(Trim(ContentType), 'application/json') then raise EApiUnsupportedMedia.Create('json_required');
  if (ARequest.PostStream = nil) or (ARequest.PostStream.Size > AMaxBytes) then
    raise EApiBadRequest.Create('invalid_body');
  Stream := TStringStream.Create('', TEncoding.UTF8);
  try
    ARequest.PostStream.Position := 0;
    Stream.CopyFrom(ARequest.PostStream, 0);
    Value := TJSONObject.ParseJSONValue(Stream.DataString);
  finally Stream.Free; end;
  if not (Value is TJSONObject) then
  begin
    Value.Free;
    raise EApiBadRequest.Create('invalid_json');
  end;
  Result := TJSONObject(Value);
end;

function ReadIfMatch(const ARequest: TIdHTTPRequestInfo): Integer;
var Etag, Digits: string; C: Char;
begin
  Etag := Trim(ARequest.RawHeaders.Values['If-Match']);
  if Etag = '' then raise EApiPreconditionRequired.Create('if_match_required');
  if (Length(Etag) < 3) or (Etag[1] <> '"') or (Etag[Length(Etag)] <> '"') then
    raise EApiBadRequest.Create('invalid_if_match');
  Digits := Copy(Etag, 2, Length(Etag) - 2);
  if not CharInSet(Digits[1], ['1'..'9']) then raise EApiBadRequest.Create('invalid_if_match');
  for C in Digits do
    if not CharInSet(C, ['0'..'9']) then raise EApiBadRequest.Create('invalid_if_match');
  if not TryStrToInt(Digits, Result) then raise EApiBadRequest.Create('invalid_if_match');
end;

function ToRawValues(const AObject: TJSONObject): TArray<TRawValue>;
var I: Integer; Value: TJSONValue; Raw: TRawValue; Text: string;
begin
  SetLength(Result, AObject.Count);
  for I := 0 to AObject.Count - 1 do
  begin
    Raw := Default(TRawValue);
    Raw.Name := AObject.Pairs[I].JsonString.Value;
    Value := AObject.Pairs[I].JsonValue;
    if Value is TJSONNull then Raw.IsNull := True
    else if Value is TJSONBool then
    begin
      Raw.IsBoolean := True; Raw.Flag := TJSONBool(Value).AsBoolean;
    end
    else if Value is TJSONNumber then
    begin
      Raw.IsNumber := True;
      Text := TJSONNumber(Value).ToString;
      // Somente inteiros exatos (dinheiro em centavos); nunca ponto flutuante.
      Raw.IsInteger := (Pos('.', Text) = 0) and (Pos('e', LowerCase(Text)) = 0) and
        TryStrToInt64(Text, Raw.Number);
    end
    else if Value is TJSONString then
    begin
      Raw.IsString := True; Raw.Text := Value.Value;
    end;
    Result[I] := Raw;
  end;
end;

function TextField(const AObject: TJSONObject; const AName: string; const AOptional: Boolean): string;
var Value: TJSONValue;
begin
  Value := AObject.GetValue(AName);
  if AOptional and ((Value = nil) or (Value is TJSONNull)) then Exit('');
  if not (Value is TJSONString) then raise EResourceValidation.Create('invalid_field:' + AName);
  Result := Value.Value;
end;

function BoolField(const AObject: TJSONObject; const AName: string): Boolean;
var Value: TJSONValue;
begin
  Value := AObject.GetValue(AName);
  if not (Value is TJSONBool) then raise EResourceValidation.Create('invalid_field:' + AName);
  Result := TJSONBool(Value).AsBoolean;
end;

procedure RequireOnlyFields(const AObject: TJSONObject; const AAllowed: array of string);
var I, J: Integer; Name: string;
begin
  for I := 0 to AObject.Count - 1 do
  begin
    Name := AObject.Pairs[I].JsonString.Value;
    if not MatchStr(Name, AAllowed) then raise EApiBadRequest.Create('invalid_fields');
    for J := 0 to I - 1 do
      if AObject.Pairs[J].JsonString.Value = Name then raise EApiBadRequest.Create('invalid_fields');
  end;
end;

procedure ReadPaging(const ARequest: TIdHTTPRequestInfo; out APage, APageSize, AActive: Integer);
begin
  APage := 1; APageSize := 25; AActive := -1;
  if (ARequest.Params.Values['page'] <> '') and not TryStrToInt(ARequest.Params.Values['page'], APage) then
    raise EApiBadRequest.Create('invalid_page');
  if (ARequest.Params.Values['page_size'] <> '') and
    not TryStrToInt(ARequest.Params.Values['page_size'], APageSize) then
    raise EApiBadRequest.Create('invalid_page_size');
  if ARequest.Params.Values['active'] = 'true' then AActive := 1
  else if ARequest.Params.Values['active'] = 'false' then AActive := 0
  else if ARequest.Params.Values['active'] <> '' then raise EApiBadRequest.Create('invalid_active_filter');
end;

function ListEnvelope(const AData: TJSONArray; const APage, APageSize: Integer; const ATotal: Int64): TJSONObject;
var Meta: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('data', AData);
  Meta := TJSONObject.Create;
  Meta.AddPair('page', TJSONNumber.Create(APage));
  Meta.AddPair('page_size', TJSONNumber.Create(APageSize));
  Meta.AddPair('total', TJSONNumber.Create(ATotal));
  Result.AddPair('meta', Meta);
end;

procedure WriteJson(const AResponse: TIdHTTPResponseInfo; const AStatus: Integer; const ABody: TJSONValue);
begin
  try
    AResponse.ResponseNo := AStatus;
    AResponse.ContentText := ABody.ToJSON;
  finally
    ABody.Free;
  end;
end;

procedure WriteEtag(const AResponse: TIdHTTPResponseInfo; const AVersion: Integer);
begin
  AResponse.CustomHeaders.Values['ETag'] := '"' + IntToStr(AVersion) + '"';
end;

procedure MethodNotAllowed(const AResponse: TIdHTTPResponseInfo; const AAllow: string);
begin
  AResponse.CustomHeaders.Values['Allow'] := AAllow;
  raise EApiMethodNotAllowed.Create('method_not_allowed');
end;

end.
