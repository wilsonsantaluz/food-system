unit RhemAliceFood.Domain.Rules.Resources;

// Regras de negócio dos cadastros das fatias 3.2 a 3.4 (catálogo, cardápios,
// preços, ambientes e mesas). Cada cadastro é descrito por um TResourceRule:
// campos, tipos, limites, obrigatoriedade, referências e permissão.
// A validação aqui é pura (sem banco nem HTTP). Unicidade, integridade
// referencial e sobreposição de vigências são garantidas também pelo SQLite.

interface

uses
  System.SysUtils;

type
  EResourceValidation = class(Exception);

  TResourceScope = (rsCompany, rsEstablishment);
  // fkDigits: texto só com dígitos, comprimento entre MinValue e MaxValue (NCM, CFOP, CST...).
  TFieldKind = (fkText, fkCode, fkInteger, fkMoney, fkBoolean, fkReference, fkInstant, fkChoice, fkDigits);

  TFieldRule = record
    Name: string;
    Kind: TFieldKind;
    Required: Boolean;
    MaxLength: Integer;
    MinValue, MaxValue: Int64;
    DefaultNumber: Int64;
    Reference: string;      // rota referenciada (mesma empresa / estabelecimento)
    Choices: string;        // valores aceitos separados por vírgula
    Filter: Boolean;        // pode ser usado como filtro exato na listagem
  end;

  TResourceRule = record
    Route, Table, Permission, Label_: string;
    Scope: TResourceScope;
    // Campos da busca textual (?q=), separados por vírgula: a busca procura em qualquer um.
    SearchField, OrderBy: string;
    Fields: TArray<TFieldRule>;
    function FieldIndex(const AName: string): Integer;
  end;

  // Valor recebido do cliente antes da validação (independente de JSON).
  TRawValue = record
    Name: string;
    IsNull, IsString, IsNumber, IsBoolean: Boolean;
    Text: string;
    Number: Int64;
    IsInteger: Boolean;
    Flag: Boolean;
  end;

  // Valor validado e normalizado, pronto para persistir.
  TFieldValue = record
    Name: string;
    Kind: TFieldKind;
    IsNull: Boolean;
    Text: string;
    Number: Int64;
  end;

  TResourceValues = TArray<TFieldValue>;

  TResourceCatalog = class
  public
    class function All: TArray<TResourceRule>; static;
    class function Find(const AScope: TResourceScope; const ARoute: string;
      out ARule: TResourceRule): Boolean; static;
    class function ByRoute(const ARoute: string): TResourceRule; static;
  end;

  TResourceValidator = class
  public
    // Valida todos os campos do cadastro. Campos ausentes recebem o padrão
    // (somente na criação); campos desconhecidos são rejeitados.
    class function Normalize(const ARule: TResourceRule; const AInput: TArray<TRawValue>;
      out AActive: Boolean; const ARequireActive: Boolean): TResourceValues; static;
    class function NormalizeInstant(const AText: string): string; static;
    class function ValueOf(const AValues: TResourceValues; const AName: string): TFieldValue; static;
  end;

function IsCanonicalId(const AText: string): Boolean;

implementation

uses
  System.DateUtils, System.StrUtils;

function F(const AName: string; const AKind: TFieldKind; const ARequired: Boolean;
  const AMaxLength: Integer = 0; const AMin: Int64 = 0; const AMax: Int64 = 0;
  const ADefault: Int64 = 0; const AReference: string = ''; const AChoices: string = '';
  const AFilter: Boolean = False): TFieldRule;
begin
  Result.Name := AName; Result.Kind := AKind; Result.Required := ARequired;
  Result.MaxLength := AMaxLength; Result.MinValue := AMin; Result.MaxValue := AMax;
  Result.DefaultNumber := ADefault; Result.Reference := AReference;
  Result.Choices := AChoices; Result.Filter := AFilter;
end;

function R(const ARoute, ATable, APermission, ALabel: string; const AScope: TResourceScope;
  const ASearch, AOrder: string; const AFields: array of TFieldRule): TResourceRule;
var I: Integer;
begin
  Result.Route := ARoute; Result.Table := ATable; Result.Permission := APermission;
  Result.Label_ := ALabel; Result.Scope := AScope; Result.SearchField := ASearch;
  Result.OrderBy := AOrder;
  SetLength(Result.Fields, Length(AFields));
  for I := 0 to High(AFields) do Result.Fields[I] := AFields[I];
end;

function IsCanonicalId(const AText: string): Boolean;
var I: Integer;
begin
  Result := (Length(AText) = 36) and (AText <> '00000000-0000-0000-0000-000000000000');
  if not Result then Exit;
  for I := 1 to 36 do
    if I in [9, 14, 19, 24] then Result := Result and (AText[I] = '-')
    else Result := Result and CharInSet(AText[I], ['0'..'9', 'a'..'f']);
end;

function TResourceRule.FieldIndex(const AName: string): Integer;
var I: Integer;
begin
  for I := 0 to High(Fields) do
    if Fields[I].Name = AName then Exit(I);
  Result := -1;
end;

class function TResourceCatalog.All: TArray<TResourceRule>;
begin
  Result := [
    // Formas de pagamento (Fase 2): pré-cadastradas por empresa; fiscal_code = tPag da NFC-e.
    // A forma 01 (dinheiro, única por empresa) é a gaveta do caixa; on_account = fiado.
    R('payment-methods', 'payment_methods', 'payment_methods', 'forma de pagamento', rsCompany, 'description',
      'position, description', [
      F('code', fkCode, True, 10),
      F('description', fkText, True, 60),
      F('fiscal_code', fkChoice, True, 0, 0, 0, 0, '', '01,02,03,04,05,10,11,12,13,15,16,17,18,19,20,21,22,90,99', True),
      F('requires_reference', fkBoolean, False, 0, 0, 0, 0),
      F('allows_change', fkBoolean, False, 0, 0, 0, 0),
      F('on_account', fkBoolean, False, 0, 0, 0, 0),
      F('position', fkInteger, False, 0, 0, 9999, 0)]),
    // Fornecedores (empresa): cadastro administrativo das compras. Telefone e CPF/CNPJ só com
    // dígitos; o documento é único na empresa quando informado. Sem BranchWrite: é cadastro da
    // gestão (a filial consulta, não mantém).
    R('suppliers', 'suppliers', 'suppliers', 'fornecedor', rsCompany, 'name,document,email', 'name', [
      F('name', fkText, True, 160),
      F('document', fkDigits, False, 0, 11, 14, 0, '', '', True),
      F('email', fkText, False, 120),
      F('phone', fkDigits, False, 0, 8, 13),
      F('contact_name', fkText, False, 160),
      F('notes', fkText, False, 250)]),
    // Regiões de entrega da filial (Fase 4): taxa (até R$ 9.999,99) e tempo estimado em minutos.
    R('delivery-zones', 'delivery_zones', 'delivery_zones', 'região de entrega', rsEstablishment, 'description',
      'description', [
      F('description', fkText, True, 80),
      F('fee_cents', fkMoney, True, 0, 0, 999999),
      F('estimated_minutes', fkInteger, False, 0, 0, 1440, 0)]),
    // Fase 6: setores de produção da filial, com impressora opcional (nome no Windows ou IP e porta),
    // e o destino de cada categoria (PR-02).
    R('production-sectors', 'production_sectors', 'production_sectors', 'setor de produção', rsEstablishment,
      'name', 'name', [
      F('name', fkText, True, 60),
      F('printer_name', fkText, False, 120),
      F('printer_host', fkText, False, 120),
      F('printer_port', fkInteger, False, 0, 0, 65535, 0),
      F('paper_columns', fkInteger, False, 0, 32, 64, 48),
      // Fase D: limites de atenção/atraso do KDS, configuráveis por setor.
      F('attention_minutes', fkInteger, False, 0, 1, 1440, 15),
      F('critical_minutes', fkInteger, False, 0, 1, 1440, 25)]),
    R('sector-categories', 'sector_categories', 'production_sectors', 'categoria do setor', rsEstablishment, '',
      'production_sector_id, category_id', [
      F('category_id', fkReference, True, 0, 0, 0, 0, 'categories', '', True),
      F('production_sector_id', fkReference, True, 0, 0, 0, 0, 'production-sectors', '', True)]),
    // Estoque (Frente B): cadastros simples por filial. Movimentos e saldos NÃO são CRUD
    // declarativo — passam pelos comandos do serviço de estoque para preservar o razão.
    R('stock-warehouses', 'stock_warehouses', 'stock', 'depósito', rsEstablishment, 'code,name',
      'is_default DESC, code', [
      F('code', fkCode, True, 20),
      F('name', fkText, True, 80),
      F('is_default', fkBoolean, False, 0, 0, 0, 0)]),
    R('stock-policies', 'stock_policies', 'stock', 'política de estoque', rsEstablishment, '',
      'product_id', [
      F('product_id', fkReference, True, 0, 0, 0, 0, 'products', '', True),
      F('mode', fkChoice, True, 0, 0, 0, 0, '', 'none,direct,recipe,batch'),
      F('base_unit_id', fkReference, True, 0, 0, 0, 0, 'units', '', True),
      F('minimum_milli', fkInteger, False, 0, 0, 1000000000, 0),
      F('allow_negative', fkBoolean, False, 0, 0, 0, 0)]),
    R('stock-conversions', 'stock_conversions', 'stock', 'conversão de unidade', rsEstablishment, '',
      'product_id, unit_id', [
      F('product_id', fkReference, True, 0, 0, 0, 0, 'products', '', True),
      F('unit_id', fkReference, True, 0, 0, 0, 0, 'units', '', True),
      F('factor_milli', fkInteger, True, 0, 1, 1000000000)]),
    R('stock-recipes', 'stock_recipes', 'stock', 'ficha técnica', rsEstablishment, 'name', 'name', [
      F('product_id', fkReference, True, 0, 0, 0, 0, 'products', '', True),
      F('name', fkText, True, 80),
      F('yield_milli', fkInteger, False, 0, 1, 1000000000, 1000),
      F('notes', fkText, False, 255)]),
    R('stock-recipe-lines', 'stock_recipe_lines', 'stock', 'insumo da ficha', rsEstablishment, '',
      'recipe_id', [
      F('recipe_id', fkReference, True, 0, 0, 0, 0, 'stock-recipes', '', True),
      F('component_product_id', fkReference, True, 0, 0, 0, 0, 'products', '', True),
      F('quantity_milli', fkInteger, True, 0, 1, 1000000000),
      F('loss_milli', fkInteger, False, 0, 0, 1000000000, 0)])];
end;

class function TResourceCatalog.Find(const AScope: TResourceScope; const ARoute: string;
  out ARule: TResourceRule): Boolean;
var Rule: TResourceRule;
begin
  for Rule in All do
    if (Rule.Scope = AScope) and (Rule.Route = ARoute) then
    begin
      ARule := Rule;
      Exit(True);
    end;
  Result := False;
end;

class function TResourceCatalog.ByRoute(const ARoute: string): TResourceRule;
var Rule: TResourceRule;
begin
  for Rule in All do
    if Rule.Route = ARoute then Exit(Rule);
  raise EArgumentException.Create('unknown_resource');
end;

class function TResourceValidator.NormalizeInstant(const AText: string): string;
var Value: TDateTime; I: Integer;
begin
  // Aceita ISO-8601 com Z ou deslocamento; grava sempre UTC com segundos.
  if (Length(AText) < 20) or (Length(AText) > 30) or (AText[5] <> '-') or (AText[11] <> 'T') then
    raise EResourceValidation.Create('invalid_instant');
  for I := 1 to Length(AText) do
    if not CharInSet(AText[I], ['0'..'9', '-', ':', 'T', 'Z', '+', '.']) then
      raise EResourceValidation.Create('invalid_instant');
  if not TryISO8601ToDate(AText, Value, True) then
    raise EResourceValidation.Create('invalid_instant');
  if (YearOf(Value) < 2000) or (YearOf(Value) > 2999) then
    raise EResourceValidation.Create('invalid_instant');
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', Value);
end;

class function TResourceValidator.ValueOf(const AValues: TResourceValues; const AName: string): TFieldValue;
var Value: TFieldValue;
begin
  for Value in AValues do
    if Value.Name = AName then Exit(Value);
  raise EArgumentException.Create('unknown_field');
end;

function HasControl(const AText: string): Boolean;
var C: Char;
begin
  for C in AText do
    if Ord(C) < 32 then Exit(True);
  Result := False;
end;

class function TResourceValidator.Normalize(const ARule: TResourceRule;
  const AInput: TArray<TRawValue>; out AActive: Boolean; const ARequireActive: Boolean): TResourceValues;
var
  Raw: TRawValue;
  Field: TFieldRule;
  Value: TFieldValue;
  Seen: TArray<Boolean>;
  I, Index: Integer;
  ActiveSeen: Boolean;
  C: Char;
begin
  SetLength(Seen, Length(ARule.Fields));
  SetLength(Result, Length(ARule.Fields));
  AActive := True; ActiveSeen := False;
  for I := 0 to High(ARule.Fields) do
  begin
    Result[I].Name := ARule.Fields[I].Name; Result[I].Kind := ARule.Fields[I].Kind;
    Result[I].IsNull := True;
  end;
  for Raw in AInput do
  begin
    if Raw.Name = 'active' then
    begin
      if ActiveSeen or not Raw.IsBoolean then raise EResourceValidation.Create('invalid_field:active');
      AActive := Raw.Flag; ActiveSeen := True; Continue;
    end;
    Index := ARule.FieldIndex(Raw.Name);
    if (Index < 0) or Seen[Index] then raise EResourceValidation.Create('invalid_fields');
    Seen[Index] := True;
    Field := ARule.Fields[Index];
    Value := Result[Index];
    if Raw.IsNull then
    begin
      if Field.Required then raise EResourceValidation.Create('required_field:' + Field.Name);
      Continue;
    end;
    case Field.Kind of
      fkText, fkCode:
        begin
          if not Raw.IsString then raise EResourceValidation.Create('invalid_field:' + Field.Name);
          Value.Text := Trim(Raw.Text);
          if (Value.Text = '') or (Length(Value.Text) > Field.MaxLength) or HasControl(Value.Text) then
            raise EResourceValidation.Create('invalid_field:' + Field.Name);
          if Field.Kind = fkCode then
            for C in Value.Text do
              if CharInSet(C, [' ', '/', '\']) then raise EResourceValidation.Create('invalid_field:' + Field.Name);
        end;
      fkDigits:
        begin
          if not Raw.IsString then raise EResourceValidation.Create('invalid_field:' + Field.Name);
          Value.Text := Trim(Raw.Text);
          if (Length(Value.Text) < Field.MinValue) or (Length(Value.Text) > Field.MaxValue) then
            raise EResourceValidation.Create('invalid_field:' + Field.Name);
          for C in Value.Text do
            if not CharInSet(C, ['0'..'9']) then raise EResourceValidation.Create('invalid_field:' + Field.Name);
        end;
      fkInteger, fkMoney:
        begin
          // Dinheiro sempre em centavos inteiros: nunca ponto flutuante.
          if not Raw.IsNumber or not Raw.IsInteger or (Raw.Number < Field.MinValue) or
            (Raw.Number > Field.MaxValue) then
            raise EResourceValidation.Create('invalid_field:' + Field.Name);
          Value.Number := Raw.Number;
        end;
      fkBoolean:
        begin
          if not Raw.IsBoolean then raise EResourceValidation.Create('invalid_field:' + Field.Name);
          Value.Number := Ord(Raw.Flag);
        end;
      fkReference:
        begin
          if not Raw.IsString or not IsCanonicalId(LowerCase(Raw.Text)) then
            raise EResourceValidation.Create('invalid_field:' + Field.Name);
          Value.Text := LowerCase(Raw.Text);
        end;
      fkInstant:
        begin
          if not Raw.IsString then raise EResourceValidation.Create('invalid_field:' + Field.Name);
          try
            Value.Text := NormalizeInstant(Raw.Text);
          except
            on EResourceValidation do raise EResourceValidation.Create('invalid_field:' + Field.Name);
          end;
        end;
      fkChoice:
        begin
          if not Raw.IsString or not MatchStr(Raw.Text, SplitString(Field.Choices, ',')) then
            raise EResourceValidation.Create('invalid_field:' + Field.Name);
          Value.Text := Raw.Text;
        end;
    end;
    Value.IsNull := False;
    Result[Index] := Value;
  end;
  if ARequireActive and not ActiveSeen then raise EResourceValidation.Create('required_field:active');
  for I := 0 to High(ARule.Fields) do
    if Result[I].IsNull then
    begin
      Field := ARule.Fields[I];
      if Field.Required then raise EResourceValidation.Create('required_field:' + Field.Name);
      // Inteiros/booleanos opcionais com padrão; capacidade e fim de vigência podem ficar nulos.
      if (Field.Kind in [fkInteger, fkMoney, fkBoolean]) and (Field.MinValue <= Field.DefaultNumber) and
        ((Field.Kind = fkBoolean) or (Field.MaxValue >= Field.DefaultNumber)) and
        (Field.Name <> 'capacity') then
      begin
        Result[I].IsNull := False;
        Result[I].Number := Field.DefaultNumber;
      end;
    end;
  if (ARule.Route = 'payment-methods') and (ValueOf(Result, 'on_account').Number = 1) and
    (ValueOf(Result, 'allows_change').Number = 1) then
    raise EResourceValidation.Create('invalid_field:allows_change');
end;

end.
