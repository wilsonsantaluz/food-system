unit RhemAliceFood.Api.Core.Http;

// Utilitários de transporte dos controllers sobre o Horse: token Bearer, leitura de JSON com
// limite de tamanho, If-Match, paginação, envelopes de resposta e ETag. Não contêm regra de
// negócio; erros são exceções convertidas em respostas pelo middleware de erros.

interface

uses
  System.SysUtils, System.JSON, Horse, RhemAliceFood.Domain.Core.Formats;

type
  EApiBadRequest = class(Exception);
  EApiPreconditionRequired = class(Exception);
  EApiUnsupportedMedia = class(Exception);
  EApiMethodNotAllowed = class(Exception);
  EApiForbidden = class(Exception);
  EApiPayloadTooLarge = class(Exception);
  EApiNotFound = class(Exception);

  // Valor do corpo antes da leitura tipada.
  TRawValue = record
    Name: string;
    IsNull, IsString, IsNumber, IsBoolean: Boolean;
    Text: string;
    Number: Int64;
    IsInteger: Boolean;
    Flag: Boolean;
  end;

const
  MaxJsonBytes = 16384;
  MaxCertificateUploadBytes = 65536;
  MaxSupportBytes = 12 * 1024 * 1024; // anexos do chamado em base64
  MaxImageUploadBytes = 720000; // base64 de até 512 KiB + campos

function Header(const ARequest: THorseRequest; const AName: string): string;
function QueryValue(const ARequest: THorseRequest; const AName: string): string;
function BodyBytes(const ARequest: THorseRequest): TBytes;
function IsJsonContentType(const ARequest: THorseRequest): Boolean;
function BearerToken(const ARequest: THorseRequest): string;
function ReadJsonObject(const ARequest: THorseRequest; const AMaxBytes: Integer = MaxJsonBytes): TJSONObject;
function ReadIfMatch(const ARequest: THorseRequest): Integer;
function ToRawValues(const AObject: TJSONObject): TArray<TRawValue>;
function TextField(const AObject: TJSONObject; const AName: string; const AOptional: Boolean = False): string;
function BoolField(const AObject: TJSONObject; const AName: string): Boolean;
procedure RequireOnlyFields(const AObject: TJSONObject; const AAllowed: array of string);
procedure ReadPaging(const ARequest: THorseRequest; out APage, APageSize, AActive: Integer);
function ListEnvelope(const AData: TJSONArray; const APage, APageSize: Integer; const ATotal: Int64): TJSONObject;
// Escreve o JSON e libera ABody.
procedure WriteJson(const AResponse: THorseResponse; const AStatus: Integer; const ABody: TJSONValue);
procedure WriteNoContent(const AResponse: THorseResponse);
procedure WriteEtag(const AResponse: THorseResponse; const AVersion: Integer);
procedure WriteError(const AResponse: THorseResponse; const AStatus: Integer; const ACode, ARequestId: string);

implementation

uses
  System.StrUtils;

function Header(const ARequest: THorseRequest; const AName: string): string;
begin
  Result := ARequest.RawWebRequest.GetFieldByName(AName);
end;

function QueryValue(const ARequest: THorseRequest; const AName: string): string;
var
  Value: string;
begin
  if ARequest.Query.TryGetValue(AName, Value) then
    Result := Value
  else
    Result := '';
end;

function BodyBytes(const ARequest: THorseRequest): TBytes;
begin
  Result := ARequest.RawWebRequest.RawContent;
end;

function IsJsonContentType(const ARequest: THorseRequest): Boolean;
var
  ContentType: string;
  Separator: Integer;
begin
  ContentType := Header(ARequest, 'Content-Type');
  Separator := Pos(';', ContentType);
  if Separator > 0 then
    ContentType := Copy(ContentType, 1, Separator - 1);
  Result := SameText(Trim(ContentType), 'application/json');
end;

function BearerToken(const ARequest: THorseRequest): string;
var
  Authorization: string;
begin
  Authorization := Header(ARequest, 'Authorization');
  Result := '';
  if SameText(Copy(Authorization, 1, 7), 'Bearer ') then
    Result := Copy(Authorization, 8, MaxInt);
end;

function ReadJsonObject(const ARequest: THorseRequest; const AMaxBytes: Integer): TJSONObject;
var
  Bytes: TBytes;
  Value: TJSONValue;
begin
  if not IsJsonContentType(ARequest) then
    raise EApiUnsupportedMedia.Create('json_required');
  Bytes := BodyBytes(ARequest);
  if (Length(Bytes) = 0) or (Length(Bytes) > AMaxBytes) then
    raise EApiBadRequest.Create('invalid_body');
  Value := TJSONObject.ParseJSONValue(Bytes, 0, Length(Bytes));
  if not (Value is TJSONObject) then
  begin
    Value.Free;
    raise EApiBadRequest.Create('invalid_json');
  end;
  Result := TJSONObject(Value);
end;

function ReadIfMatch(const ARequest: THorseRequest): Integer;
var
  Etag, Digits: string;
  C: Char;
begin
  Etag := Trim(Header(ARequest, 'If-Match'));
  if Etag = '' then
    raise EApiPreconditionRequired.Create('if_match_required');
  if (Length(Etag) < 3) or (Etag[1] <> '"') or (Etag[Length(Etag)] <> '"') then
    raise EApiBadRequest.Create('invalid_if_match');
  Digits := Copy(Etag, 2, Length(Etag) - 2);
  if not CharInSet(Digits[1], ['1'..'9']) then
    raise EApiBadRequest.Create('invalid_if_match');
  for C in Digits do
    if not CharInSet(C, ['0'..'9']) then
      raise EApiBadRequest.Create('invalid_if_match');
  if not TryStrToInt(Digits, Result) then
    raise EApiBadRequest.Create('invalid_if_match');
end;

function ToRawValues(const AObject: TJSONObject): TArray<TRawValue>;
var
  I: Integer;
  Value: TJSONValue;
  Raw: TRawValue;
  Text: string;
begin
  SetLength(Result, AObject.Count);
  for I := 0 to AObject.Count - 1 do
  begin
    Raw := Default(TRawValue);
    Raw.Name := AObject.Pairs[I].JsonString.Value;
    Value := AObject.Pairs[I].JsonValue;
    if Value is TJSONNull then
      Raw.IsNull := True
    else if Value is TJSONBool then
    begin
      Raw.IsBoolean := True;
      Raw.Flag := TJSONBool(Value).AsBoolean;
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
      Raw.IsString := True;
      Raw.Text := Value.Value;
    end;
    Result[I] := Raw;
  end;
end;

function TextField(const AObject: TJSONObject; const AName: string; const AOptional: Boolean): string;
var
  Value: TJSONValue;
begin
  Value := AObject.GetValue(AName);
  if AOptional and ((Value = nil) or (Value is TJSONNull)) then
    Exit('');
  if not (Value is TJSONString) then
    raise EResourceValidation.Create('invalid_field:' + AName);
  Result := Value.Value;
end;

function BoolField(const AObject: TJSONObject; const AName: string): Boolean;
var
  Value: TJSONValue;
begin
  Value := AObject.GetValue(AName);
  if not (Value is TJSONBool) then
    raise EResourceValidation.Create('invalid_field:' + AName);
  Result := TJSONBool(Value).AsBoolean;
end;

procedure RequireOnlyFields(const AObject: TJSONObject; const AAllowed: array of string);
var
  I, J: Integer;
  Name: string;
begin
  for I := 0 to AObject.Count - 1 do
  begin
    Name := AObject.Pairs[I].JsonString.Value;
    if not MatchStr(Name, AAllowed) then
      raise EApiBadRequest.Create('invalid_fields');
    for J := 0 to I - 1 do
      if AObject.Pairs[J].JsonString.Value = Name then
        raise EApiBadRequest.Create('invalid_fields');
  end;
end;

procedure ReadPaging(const ARequest: THorseRequest; out APage, APageSize, AActive: Integer);
var
  Active: string;
begin
  APage := 1;
  APageSize := 25;
  AActive := -1;
  if (QueryValue(ARequest, 'page') <> '') and not TryStrToInt(QueryValue(ARequest, 'page'), APage) then
    raise EApiBadRequest.Create('invalid_page');
  if (QueryValue(ARequest, 'page_size') <> '') and
    not TryStrToInt(QueryValue(ARequest, 'page_size'), APageSize) then
    raise EApiBadRequest.Create('invalid_page_size');
  Active := QueryValue(ARequest, 'active');
  if Active = 'true' then
    AActive := 1
  else if Active = 'false' then
    AActive := 0
  else if Active <> '' then
    raise EApiBadRequest.Create('invalid_active_filter');
end;

function ListEnvelope(const AData: TJSONArray; const APage, APageSize: Integer; const ATotal: Int64): TJSONObject;
var
  Meta: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('data', AData);
  Meta := TJSONObject.Create;
  Meta.AddPair('page', TJSONNumber.Create(APage));
  Meta.AddPair('page_size', TJSONNumber.Create(APageSize));
  Meta.AddPair('total', TJSONNumber.Create(ATotal));
  Result.AddPair('meta', Meta);
end;

procedure WriteJson(const AResponse: THorseResponse; const AStatus: Integer; const ABody: TJSONValue);
begin
  try
    AResponse.ContentType('application/json; charset=utf-8');
    AResponse.Status(AStatus).Send(ABody.ToJSON);
  finally
    ABody.Free;
  end;
end;

procedure WriteNoContent(const AResponse: THorseResponse);
begin
  AResponse.Status(204).Send('');
end;

procedure WriteEtag(const AResponse: THorseResponse; const AVersion: Integer);
begin
  AResponse.AddHeader('ETag', '"' + IntToStr(AVersion) + '"');
end;

procedure WriteError(const AResponse: THorseResponse; const AStatus: Integer; const ACode, ARequestId: string);
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create;
  Body.AddPair('error', ACode);
  Body.AddPair('request_id', ARequestId);
  WriteJson(AResponse, AStatus, Body);
end;

end.
