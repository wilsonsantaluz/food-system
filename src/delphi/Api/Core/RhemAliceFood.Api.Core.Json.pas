unit RhemAliceFood.Api.Core.Json;

// Serialização centralizada dos DTOs (records da Application) por RTTI. Controllers não montam
// JSON campo a campo.
// - Nome JSON = nome do campo em snake_case (CreditLimitCents -> credit_limit_cents).
// - Tipos: string, Integer, Int64, Boolean, record e TArray<record>.
// - Resposta: texto vazio sai como null; a ordem das chaves é a ordem dos campos.
// - Corpo (Read): campo desconhecido ou repetido -> invalid_fields; texto aparado e, se informado,
//   não pode ficar em branco; campo terminado em "Id" é referência (minúsculas); números só
//   inteiros exatos (centavos); "active" é sempre aceito e obrigatório quando ARequireActive.
//   Ausente/null: '' , 0 ou False. Regras de negócio ficam no domínio.

interface

uses
  System.JSON, System.Rtti, System.TypInfo;

type
  TJson = class
  public
    class function JsonName(const AFieldName: string): string; static;
    // Não genéricos: o trabalho por RTTI (os genéricos abaixo só os chamam).
    class function ToObject(const AData: Pointer; const AType: PTypeInfo): TJSONObject; static;
    class function ToArray(const AValue: TValue): TJSONArray; static;
    class procedure ReadInto(const ABody: TJSONObject; const AData: Pointer; const AType: PTypeInfo;
      const ARequireActive: Boolean); static;
    class function From<T: record>(const AValue: T): TJSONObject; static;
    class function FromArray<T: record>(const AItems: TArray<T>): TJSONArray; static;
    class function Read<T: record>(const ABody: TJSONObject; const ARequireActive: Boolean): T; static;
  end;

implementation

uses
  System.SysUtils, System.Generics.Collections, RhemAliceFood.Domain.Core.Exceptions;

procedure Fail(const ACode: string);
begin
  raise EDomainValidation.Create(ACode);
end;

function ValueOf(const AValue: TValue): TJSONValue; forward;

function ObjectOf(const AData: Pointer; const AType: PTypeInfo): TJSONObject;
var
  Context: TRttiContext;
  Field: TRttiField;
begin
  Result := TJSONObject.Create;
  try
    for Field in Context.GetType(AType).GetFields do
      Result.AddPair(TJson.JsonName(Field.Name), ValueOf(Field.GetValue(AData)));
  except
    Result.Free;
    raise;
  end;
end;

function ArrayOf(const AValue: TValue): TJSONArray;
var
  I: Integer;
begin
  Result := TJSONArray.Create;
  try
    for I := 0 to AValue.GetArrayLength - 1 do
      Result.AddElement(ValueOf(AValue.GetArrayElement(I)));
  except
    Result.Free;
    raise;
  end;
end;

function ValueOf(const AValue: TValue): TJSONValue;
begin
  case AValue.Kind of
    tkUString, tkString, tkLString, tkWString:
      if AValue.AsString = '' then
        Result := TJSONNull.Create
      else
        Result := TJSONString.Create(AValue.AsString);
    tkInteger:
      Result := TJSONNumber.Create(AValue.AsInteger);
    tkInt64:
      Result := TJSONNumber.Create(AValue.AsInt64);
    tkEnumeration:
      begin
        if AValue.TypeInfo <> TypeInfo(Boolean) then
          raise EInvalidOpException.Create('json_unsupported_type');
        Result := TJSONBool.Create(AValue.AsBoolean);
      end;
    tkRecord:
      Result := ObjectOf(AValue.GetReferenceToRawData, AValue.TypeInfo);
    tkDynArray:
      Result := ArrayOf(AValue);
  else
    raise EInvalidOpException.Create('json_unsupported_type');
  end;
end;

class function TJson.JsonName(const AFieldName: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(AFieldName) do
  begin
    if (I > 1) and CharInSet(AFieldName[I], ['A'..'Z']) then
      Result := Result + '_';
    Result := Result + LowerCase(AFieldName[I]);
  end;
end;

class function TJson.ToObject(const AData: Pointer; const AType: PTypeInfo): TJSONObject;
begin
  Result := ObjectOf(AData, AType);
end;

class function TJson.ToArray(const AValue: TValue): TJSONArray;
begin
  Result := ArrayOf(AValue);
end;

class function TJson.From<T>(const AValue: T): TJSONObject;
begin
  Result := ToObject(@AValue, TypeInfo(T));
end;

class function TJson.FromArray<T>(const AItems: TArray<T>): TJSONArray;
begin
  Result := ToArray(TValue.From<TArray<T>>(AItems));
end;

class function TJson.Read<T>(const ABody: TJSONObject; const ARequireActive: Boolean): T;
begin
  Result := Default(T);
  ReadInto(ABody, @Result, TypeInfo(T), ARequireActive);
end;

function ReadText(const AFound: TJSONValue; const AName: string; const AReference: Boolean): string;
begin
  if (AFound = nil) or (AFound is TJSONNull) then
    Exit('');
  // TJSONNumber herda de TJSONString.
  if not (AFound is TJSONString) or (AFound is TJSONNumber) then
    Fail('invalid_field:' + AName);
  Result := Trim(AFound.Value);
  if Result = '' then
    Fail('invalid_field:' + AName);
  if AReference then
    Result := LowerCase(Result);
end;

function ReadNumber(const AFound: TJSONValue; const AName: string): Int64;
var
  Raw: string;
begin
  if (AFound = nil) or (AFound is TJSONNull) then
    Exit(0);
  // Somente inteiros exatos (dinheiro em centavos); nunca ponto flutuante.
  Raw := AFound.ToString;
  if not (AFound is TJSONNumber) or (Pos('.', Raw) > 0) or (Pos('e', LowerCase(Raw)) > 0) or
    not TryStrToInt64(Raw, Result) then
    Fail('invalid_field:' + AName);
end;

function ReadFlag(const AFound: TJSONValue; const AName: string): Boolean;
begin
  if (AFound = nil) or (AFound is TJSONNull) then
    Exit(False);
  if not (AFound is TJSONBool) then
    Fail('invalid_field:' + AName);
  Result := TJSONBool(AFound).AsBoolean;
end;

function ReadActive(const AFound: TJSONValue; const ARequired: Boolean): Boolean;
begin
  if AFound = nil then
  begin
    if ARequired then
      Fail('required_field:active');
    Exit(True);
  end;
  if not (AFound is TJSONBool) then
    Fail('invalid_field:active');
  Result := TJSONBool(AFound).AsBoolean;
end;

class procedure TJson.ReadInto(const ABody: TJSONObject; const AData: Pointer; const AType: PTypeInfo;
  const ARequireActive: Boolean);
var
  Context: TRttiContext;
  Fields: TArray<TRttiField>;
  Field: TRttiField;
  Names: TArray<string>;
  Name: string;
  Found: TJSONValue;
  Number: Int64;
  I, J: Integer;
  Known: Boolean;
begin
  Fields := Context.GetType(AType).GetFields;
  SetLength(Names, Length(Fields));
  for I := 0 to High(Fields) do
    Names[I] := JsonName(Fields[I].Name);
  for I := 0 to ABody.Count - 1 do
  begin
    Name := ABody.Pairs[I].JsonString.Value;
    Known := False;
    for J := 0 to High(Names) do
      Known := Known or (Names[J] = Name);
    if not Known then
      Fail('invalid_fields');
    for J := 0 to I - 1 do
      if ABody.Pairs[J].JsonString.Value = Name then
        Fail('invalid_fields');
  end;
  // A situação primeiro, como nos demais recursos.
  for I := 0 to High(Fields) do
    if Names[I] = 'active' then
      Fields[I].SetValue(AData, TValue.From<Boolean>(ReadActive(ABody.GetValue('active'), ARequireActive)));
  for I := 0 to High(Fields) do
  begin
    Field := Fields[I];
    Name := Names[I];
    if Name = 'active' then
      Continue;
    Found := ABody.GetValue(Name);
    case Field.FieldType.TypeKind of
      tkUString, tkString, tkLString, tkWString:
        Field.SetValue(AData, ReadText(Found, Name, Field.Name.EndsWith('Id')));
      tkInt64:
        Field.SetValue(AData, TValue.From<Int64>(ReadNumber(Found, Name)));
      tkInteger:
        begin
          Number := ReadNumber(Found, Name);
          if (Number < Low(Integer)) or (Number > High(Integer)) then
            Fail('invalid_field:' + Name);
          Field.SetValue(AData, TValue.From<Integer>(Integer(Number)));
        end;
      tkEnumeration:
        begin
          if Field.FieldType.Handle <> TypeInfo(Boolean) then
            raise EInvalidOpException.Create('json_unsupported_type');
          Field.SetValue(AData, TValue.From<Boolean>(ReadFlag(Found, Name)));
        end;
    else
      raise EInvalidOpException.Create('json_unsupported_type');
    end;
  end;
end;

end.
