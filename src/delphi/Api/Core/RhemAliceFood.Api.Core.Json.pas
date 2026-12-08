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
// - Forma (Application.Core.Dto): [JsonInline] escreve/lê o record no nível do pai;
//   [JsonOmitEmpty] omite texto vazio; TOptionalInt/TOptionalInt64 (domínio): zero <-> null (0 explícito no corpo é inválido);
//   TNullableInt64: sem valor <-> null; TFlagOn ausente = True.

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
  System.SysUtils, System.Generics.Collections, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Entity, RhemAliceFood.Application.Core.Dto;

type
  // Campo efetivo de um record (os [JsonInline] já abertos) e o record que o contém.
  TSlot = record
    Field: TRttiField;
    Base: Pointer;
    Name: string;
  end;

function HasAttribute(const AField: TRttiField; const AClass: TClass): Boolean;
var
  Attribute: TCustomAttribute;
begin
  for Attribute in AField.GetAttributes do
    if Attribute is AClass then
      Exit(True);
  Result := False;
end;

function SlotsOf(const AData: Pointer; const AType: PTypeInfo): TArray<TSlot>;
var
  Context: TRttiContext;
  Field: TRttiField;
  Slot: TSlot;
begin
  Result := [];
  for Field in Context.GetType(AType).GetFields do
    if HasAttribute(Field, JsonInlineAttribute) then
      Result := Result + SlotsOf(PByte(AData) + Field.Offset, Field.FieldType.Handle)
    else
    begin
      Slot.Field := Field;
      Slot.Base := AData;
      Slot.Name := TJson.JsonName(Field.Name);
      Result := Result + [Slot];
    end;
end;

procedure Fail(const ACode: string);
begin
  raise EDomainValidation.Create(ACode);
end;

function ValueOf(const AValue: TValue): TJSONValue; forward;

function ObjectOf(const AData: Pointer; const AType: PTypeInfo): TJSONObject;
var
  Slot: TSlot;
  Value: TValue;
begin
  Result := TJSONObject.Create;
  try
    for Slot in SlotsOf(AData, AType) do
    begin
      Value := Slot.Field.GetValue(Slot.Base);
      if HasAttribute(Slot.Field, JsonOmitEmptyAttribute) and (Value.Kind in [tkUString, tkString, tkLString,
        tkWString]) and (Value.AsString = '') then
        Continue;
      Result.AddPair(Slot.Name, ValueOf(Value));
    end;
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
var
  Nullable: TNullableInt64;
begin
  if ((AValue.TypeInfo = TypeInfo(TOptionalInt)) or (AValue.TypeInfo = TypeInfo(TOptionalInt64))) and
    (AValue.AsInt64 = 0) then
    Exit(TJSONNull.Create);
  if AValue.TypeInfo = TypeInfo(TNullableInt64) then
  begin
    Nullable := AValue.AsType<TNullableInt64>;
    if Nullable.HasValue then
      Exit(TJSONNumber.Create(Nullable.Value));
    Exit(TJSONNull.Create);
  end;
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
        if (AValue.TypeInfo <> TypeInfo(Boolean)) and (AValue.TypeInfo <> TypeInfo(TFlagOn)) then
          raise EInvalidOpException.Create('json_unsupported_type');
        Result := TJSONBool.Create(AValue.AsOrdinal <> 0);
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
begin
  Result := SnakeCase(AFieldName);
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

function MakeNumber(const AValue: Int64; const AType: PTypeInfo): TValue;
var
  Small: Integer;
  Large: Int64;
begin
  if AType.Kind = tkInt64 then
  begin
    Large := AValue;
    TValue.Make(@Large, AType, Result);
  end
  else
  begin
    Small := Integer(AValue);
    TValue.Make(@Small, AType, Result);
  end;
end;

// Lista de records (TArray<record>); ausente/null fica vazia.
procedure ReadRecords(const AFound: TJSONValue; const ASlot: TSlot);
var
  Element: PTypeInfo;
  Items: Pointer;
  Count: NativeInt;
  I, Size: Integer;
  Value: TValue;
begin
  if (AFound = nil) or (AFound is TJSONNull) then
    Exit;
  Element := TRttiDynamicArrayType(ASlot.Field.FieldType).ElementType.Handle;
  if not (AFound is TJSONArray) or (TJSONArray(AFound).Count > 200) or (Element.Kind <> tkRecord) then
    Fail('invalid_field:' + ASlot.Name);
  Size := TRttiDynamicArrayType(ASlot.Field.FieldType).ElementType.TypeSize;
  Items := nil;
  Count := TJSONArray(AFound).Count;
  DynArraySetLength(Items, ASlot.Field.FieldType.Handle, 1, @Count);
  try
    for I := 0 to Count - 1 do
    begin
      if not (TJSONArray(AFound).Items[I] is TJSONObject) then
        Fail('invalid_field:' + ASlot.Name);
      TJson.ReadInto(TJSONObject(TJSONArray(AFound).Items[I]), PByte(Items) + I * Size, Element, False);
    end;
    TValue.Make(@Items, ASlot.Field.FieldType.Handle, Value);
    ASlot.Field.SetValue(ASlot.Base, Value);
  finally
    DynArrayClear(Items, ASlot.Field.FieldType.Handle);
  end;
end;

class procedure TJson.ReadInto(const ABody: TJSONObject; const AData: Pointer; const AType: PTypeInfo;
  const ARequireActive: Boolean);
var
  Slots: TArray<TSlot>;
  Slot: TSlot;
  Name: string;
  Found: TJSONValue;
  Number: Int64;
  I, J: Integer;
  Known: Boolean;
begin
  Slots := SlotsOf(AData, AType);
  for I := 0 to ABody.Count - 1 do
  begin
    Name := ABody.Pairs[I].JsonString.Value;
    Known := False;
    for J := 0 to High(Slots) do
      Known := Known or (Slots[J].Name = Name);
    if not Known then
      Fail('invalid_fields');
    for J := 0 to I - 1 do
      if ABody.Pairs[J].JsonString.Value = Name then
        Fail('invalid_fields');
  end;
  // A situação primeiro, como nos demais recursos.
  for Slot in Slots do
    if Slot.Name = 'active' then
      Slot.Field.SetValue(Slot.Base, TValue.From<Boolean>(ReadActive(ABody.GetValue('active'), ARequireActive)));
  for Slot in Slots do
  begin
    Name := Slot.Name;
    if Name = 'active' then
      Continue;
    Found := ABody.GetValue(Name);
    // Opcional numérico: ausente/null é "não informado"; um zero enviado não pode virar null.
    if ((Slot.Field.FieldType.Handle = TypeInfo(TOptionalInt)) or
      (Slot.Field.FieldType.Handle = TypeInfo(TOptionalInt64))) and (Found <> nil) and
      not (Found is TJSONNull) and (ReadNumber(Found, Name) = 0) then
      Fail('invalid_field:' + Name);
    case Slot.Field.FieldType.TypeKind of
      tkUString, tkString, tkLString, tkWString:
        Slot.Field.SetValue(Slot.Base, ReadText(Found, Name, Slot.Field.Name.EndsWith('Id')));
      tkInt64:
        Slot.Field.SetValue(Slot.Base, MakeNumber(ReadNumber(Found, Name), Slot.Field.FieldType.Handle));
      tkInteger:
        begin
          Number := ReadNumber(Found, Name);
          if (Number < Low(Integer)) or (Number > High(Integer)) then
            Fail('invalid_field:' + Name);
          Slot.Field.SetValue(Slot.Base, MakeNumber(Number, Slot.Field.FieldType.Handle));
        end;
      tkEnumeration:
        if Slot.Field.FieldType.Handle = TypeInfo(Boolean) then
          Slot.Field.SetValue(Slot.Base, TValue.From<Boolean>(ReadFlag(Found, Name)))
        else if Slot.Field.FieldType.Handle = TypeInfo(TFlagOn) then
        begin
          if (Found = nil) or (Found is TJSONNull) then
            Slot.Field.SetValue(Slot.Base, TValue.From<TFlagOn>(True))
          else
            Slot.Field.SetValue(Slot.Base, TValue.From<TFlagOn>(ReadFlag(Found, Name)));
        end
        else
          raise EInvalidOpException.Create('json_unsupported_type');
      tkDynArray:
        ReadRecords(Found, Slot);
    else
      raise EInvalidOpException.Create('json_unsupported_type');
    end;
  end;
end;

end.
