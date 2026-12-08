unit RhemAliceFood.Api.Core.Resources;

// Transporte dos cadastros: leitura tipada do corpo, consulta da listagem, escopo da rota e
// pares comuns da resposta. Só formato; as regras ficam no domínio.

interface

uses
  System.JSON, Horse, RhemAliceFood.Domain.Core.Listing;

type
  TBodyReader = record
  private
    FBody: TJSONObject;
    function Value(const AName: string; const ARequired: Boolean): TJSONValue;
  public
    // Recusa campos desconhecidos ou repetidos ("active" é sempre aceito).
    constructor Create(const ABody: TJSONObject; const AFields: array of string);
    // Texto aparado; ausente = ''. Informado em branco é inválido.
    function Text(const AName: string; const ARequired: Boolean): string;
    function Choice(const AName: string; const ARequired: Boolean): string;
    function Reference(const AName: string; const ARequired: Boolean): string;
    function Instant(const AName: string; const ARequired: Boolean): string;
    function Number(const AName: string; const ARequired: Boolean; const ADefault: Int64): Int64;
    // Ausente = 0; informado precisa estar no intervalo.
    function OptionalNumber(const AName: string; const AMin, AMax: Int64): Int64;
    function Flag(const AName: string; const ARequired, ADefault: Boolean): Boolean;
    // Na alteração (PUT) o campo "active" é obrigatório.
    function Active(const ARequired: Boolean): Boolean;
  end;

// Filtros exatos aceitos: referências (AReferences) e escolhas ("campo=a,b").
function ReadListQuery(const ARequest: THorseRequest; const AReferences, AChoices: array of string): TListQuery;
// Parâmetro de escopo da rota; ID não canônico é 404.
function RouteScope(const ARequest: THorseRequest; const AName: string): string;
procedure AddText(const ATarget: TJSONObject; const AName, AValue: string);
procedure AddNumber(const ATarget: TJSONObject; const AName: string; const AValue: Int64);
procedure AddOptionalNumber(const ATarget: TJSONObject; const AName: string; const AValue: Int64);
procedure AddFlag(const ATarget: TJSONObject; const AName: string; const AValue: Boolean);
procedure AddStamp(const ATarget: TJSONObject; const AActive: Boolean; const AVersion: Integer;
  const ACreatedAt, AUpdatedAt: string);

implementation

uses
  System.SysUtils, System.StrUtils, System.Generics.Collections, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Api.Core.Http;

procedure Fail(const ACode: string);
begin
  raise EDomainValidation.Create(ACode);
end;

constructor TBodyReader.Create(const ABody: TJSONObject; const AFields: array of string);
var
  I, J: Integer;
  Name: string;
begin
  FBody := ABody;
  for I := 0 to ABody.Count - 1 do
  begin
    Name := ABody.Pairs[I].JsonString.Value;
    if (Name <> 'active') and not MatchStr(Name, AFields) then
      Fail('invalid_fields');
    for J := 0 to I - 1 do
      if ABody.Pairs[J].JsonString.Value = Name then
        Fail('invalid_fields');
  end;
end;

function TBodyReader.Value(const AName: string; const ARequired: Boolean): TJSONValue;
begin
  Result := FBody.GetValue(AName);
  if Result is TJSONNull then
    Result := nil;
  if (Result = nil) and ARequired then
    Fail('required_field:' + AName);
end;

function TBodyReader.Text(const AName: string; const ARequired: Boolean): string;
var
  Found: TJSONValue;
begin
  Found := Value(AName, ARequired);
  if Found = nil then
    Exit('');
  // TJSONNumber herda de TJSONString.
  if not (Found is TJSONString) or (Found is TJSONNumber) then
    Fail('invalid_field:' + AName);
  Result := Trim(Found.Value);
  if Result = '' then
    Fail('invalid_field:' + AName);
end;

function TBodyReader.Choice(const AName: string; const ARequired: Boolean): string;
var
  Found: TJSONValue;
begin
  Result := Text(AName, ARequired);
  // Escolhas são comparadas sem aparar.
  Found := Value(AName, False);
  if (Found <> nil) and (Found.Value <> Result) then
    Fail('invalid_field:' + AName);
end;

function TBodyReader.Reference(const AName: string; const ARequired: Boolean): string;
begin
  Result := LowerCase(Choice(AName, ARequired));
end;

function TBodyReader.Instant(const AName: string; const ARequired: Boolean): string;
begin
  Result := Choice(AName, ARequired);
  if Result = '' then
    Exit;
  try
    Result := TResourceValidator.NormalizeInstant(Result);
  except
    on EResourceValidation do
      Fail('invalid_field:' + AName);
  end;
end;

function TBodyReader.Number(const AName: string; const ARequired: Boolean; const ADefault: Int64): Int64;
var
  Found: TJSONValue;
  Raw: string;
begin
  Found := Value(AName, ARequired);
  if Found = nil then
    Exit(ADefault);
  // Somente inteiros exatos (dinheiro em centavos); nunca ponto flutuante.
  Raw := Found.ToString;
  if not (Found is TJSONNumber) or (Pos('.', Raw) > 0) or (Pos('e', LowerCase(Raw)) > 0) or
    not TryStrToInt64(Raw, Result) then
    Fail('invalid_field:' + AName);
end;

function TBodyReader.OptionalNumber(const AName: string; const AMin, AMax: Int64): Int64;
begin
  if Value(AName, False) = nil then
    Exit(0);
  Result := Number(AName, True, 0);
  if (Result < AMin) or (Result > AMax) then
    Fail('invalid_field:' + AName);
end;

function TBodyReader.Flag(const AName: string; const ARequired, ADefault: Boolean): Boolean;
var
  Found: TJSONValue;
begin
  Found := Value(AName, ARequired);
  if Found = nil then
    Exit(ADefault);
  if not (Found is TJSONBool) then
    Fail('invalid_field:' + AName);
  Result := TJSONBool(Found).AsBoolean;
end;

function TBodyReader.Active(const ARequired: Boolean): Boolean;
var
  Found: TJSONValue;
begin
  Found := FBody.GetValue('active');
  if Found = nil then
  begin
    if ARequired then
      Fail('required_field:active');
    Exit(True);
  end;
  if not (Found is TJSONBool) then
    Fail('invalid_field:active');
  Result := TJSONBool(Found).AsBoolean;
end;

procedure AddFilter(var AQuery: TListQuery; const AName, AValue: string);
var
  Filter: TFieldFilter;
begin
  Filter.Name := AName;
  Filter.Value := AValue;
  AQuery.Filters := AQuery.Filters + [Filter];
end;

function ReadListQuery(const ARequest: THorseRequest; const AReferences, AChoices: array of string): TListQuery;
var
  Name, Value, Spec: string;
  Parts: TArray<string>;
begin
  Result := Default(TListQuery);
  ReadPaging(ARequest, Result.Page, Result.PageSize, Result.Active);
  Result.Search := QueryValue(ARequest, 'q');
  for Name in AReferences do
  begin
    Value := LowerCase(QueryValue(ARequest, Name));
    if Value = '' then
      Continue;
    if not IsCanonicalId(Value) then
      Fail('invalid_filter:' + Name);
    AddFilter(Result, Name, Value);
  end;
  for Spec in AChoices do
  begin
    Parts := Spec.Split(['=']);
    Value := LowerCase(QueryValue(ARequest, Parts[0]));
    if Value = '' then
      Continue;
    // Sem lista: filtro exato de texto.
    if (Length(Parts) > 1) and (Pos(',' + Value + ',', ',' + Parts[1] + ',') = 0) then
      Fail('invalid_filter:' + Parts[0]);
    AddFilter(Result, Parts[0], Value);
  end;
  // sort=campo (ascendente) ou sort=-campo (descendente).
  Result.SortField := QueryValue(ARequest, 'sort');
  if Result.SortField.StartsWith('-') then
  begin
    Result.SortDescending := True;
    Result.SortField := Result.SortField.Substring(1);
  end;
end;

function RouteScope(const ARequest: THorseRequest; const AName: string): string;
begin
  Result := ARequest.Params[AName];
  if not IsCanonicalId(Result) then
    raise ERecordNotFound.Create('not_found');
  Result := LowerCase(Result);
end;

procedure AddText(const ATarget: TJSONObject; const AName, AValue: string);
begin
  if AValue = '' then
    ATarget.AddPair(AName, TJSONNull.Create)
  else
    ATarget.AddPair(AName, AValue);
end;

procedure AddNumber(const ATarget: TJSONObject; const AName: string; const AValue: Int64);
begin
  ATarget.AddPair(AName, TJSONNumber.Create(AValue));
end;

procedure AddOptionalNumber(const ATarget: TJSONObject; const AName: string; const AValue: Int64);
begin
  if AValue = 0 then
    ATarget.AddPair(AName, TJSONNull.Create)
  else
    AddNumber(ATarget, AName, AValue);
end;

procedure AddFlag(const ATarget: TJSONObject; const AName: string; const AValue: Boolean);
begin
  ATarget.AddPair(AName, TJSONBool.Create(AValue));
end;

procedure AddStamp(const ATarget: TJSONObject; const AActive: Boolean; const AVersion: Integer;
  const ACreatedAt, AUpdatedAt: string);
begin
  AddFlag(ATarget, 'active', AActive);
  AddNumber(ATarget, 'version', AVersion);
  ATarget.AddPair('created_at', ACreatedAt);
  ATarget.AddPair('updated_at', AUpdatedAt);
end;

end.
