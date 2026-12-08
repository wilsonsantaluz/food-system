unit RhemAliceFood.Api.Customers.RegistryContracts;

// JSON do cadastro de clientes e endereços. Campo desconhecido ou repetido é recusado; na
// alteração "active" é obrigatório.

interface

uses
  System.JSON, RhemAliceFood.Domain.Customers.Customer;

function ParseCustomer(const ABody: TJSONObject; const ARequireActive: Boolean): TCustomer;
function ParseCustomerAddress(const ABody: TJSONObject; const ARequireActive: Boolean): TCustomerAddress;
function CustomerResponse(const ACustomer: TCustomer): TJSONObject;
function CustomerAddressResponse(const AAddress: TCustomerAddress): TJSONObject;

implementation

uses
  System.SysUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Api.Core.Http;

type
  TFields = record
    Values: TArray<TRawValue>;
    class function Read(const ABody: TJSONObject; const AAllowed: array of string): TFields; static;
    function Find(const AName: string; out AValue: TRawValue): Boolean;
    // '' quando ausente ou nulo; texto em branco é inválido.
    function Text(const AName: string): string;
    function Money(const AName: string): Int64;
    function Flag(const AName: string): Boolean;
    function Active(const ARequired: Boolean): Boolean;
  end;

procedure Invalid(const AField: string);
begin
  raise EDomainValidation.Create('invalid_field:' + AField);
end;

class function TFields.Read(const ABody: TJSONObject; const AAllowed: array of string): TFields;
var
  I, J: Integer;
begin
  Result.Values := ToRawValues(ABody);
  for I := 0 to High(Result.Values) do
  begin
    if (Result.Values[I].Name <> 'active') and not MatchStr(Result.Values[I].Name, AAllowed) then
      raise EDomainValidation.Create('invalid_fields');
    for J := 0 to I - 1 do
      if Result.Values[J].Name = Result.Values[I].Name then
        raise EDomainValidation.Create('invalid_fields');
  end;
end;

function TFields.Find(const AName: string; out AValue: TRawValue): Boolean;
var
  Value: TRawValue;
begin
  for Value in Values do
    if Value.Name = AName then
    begin
      AValue := Value;
      Exit(True);
    end;
  Result := False;
end;

function TFields.Text(const AName: string): string;
var
  Value: TRawValue;
begin
  if not Find(AName, Value) or Value.IsNull then
    Exit('');
  if not Value.IsString then
    Invalid(AName);
  Result := Trim(Value.Text);
  if Result = '' then
    Invalid(AName);
end;

function TFields.Money(const AName: string): Int64;
var
  Value: TRawValue;
begin
  if not Find(AName, Value) or Value.IsNull then
    Exit(0);
  // Centavos inteiros: nunca ponto flutuante.
  if not Value.IsNumber or not Value.IsInteger then
    Invalid(AName);
  Result := Value.Number;
end;

function TFields.Flag(const AName: string): Boolean;
var
  Value: TRawValue;
begin
  if not Find(AName, Value) or Value.IsNull then
    Exit(False);
  if not Value.IsBoolean then
    Invalid(AName);
  Result := Value.Flag;
end;

function TFields.Active(const ARequired: Boolean): Boolean;
var
  Value: TRawValue;
begin
  if not Find('active', Value) then
  begin
    if ARequired then
      raise EDomainValidation.Create('required_field:active');
    Exit(True);
  end;
  if not Value.IsBoolean then
    Invalid('active');
  Result := Value.Flag;
end;

function ParseCustomer(const ABody: TJSONObject; const ARequireActive: Boolean): TCustomer;
var
  Fields: TFields;
begin
  Fields := TFields.Read(ABody, ['name', 'phone', 'phone2', 'document', 'email', 'note', 'credit_limit_cents']);
  Result := Default(TCustomer);
  Result.Name := Fields.Text('name');
  Result.Phone := Fields.Text('phone');
  Result.Phone2 := Fields.Text('phone2');
  Result.Document := Fields.Text('document');
  Result.Email := Fields.Text('email');
  Result.Note := Fields.Text('note');
  Result.CreditLimitCents := Fields.Money('credit_limit_cents');
  Result.Active := Fields.Active(ARequireActive);
end;

function ParseCustomerAddress(const ABody: TJSONObject; const ARequireActive: Boolean): TCustomerAddress;
var
  Fields: TFields;
begin
  Fields := TFields.Read(ABody, ['customer_id', 'zip_code', 'street', 'number', 'complement', 'district', 'city',
    'state', 'reference', 'is_primary']);
  Result := Default(TCustomerAddress);
  Result.CustomerId := LowerCase(Fields.Text('customer_id'));
  Result.ZipCode := Fields.Text('zip_code');
  Result.Street := Fields.Text('street');
  Result.Number := Fields.Text('number');
  Result.Complement := Fields.Text('complement');
  Result.District := Fields.Text('district');
  Result.City := Fields.Text('city');
  Result.State := Fields.Text('state');
  Result.Reference := Fields.Text('reference');
  Result.IsPrimary := Fields.Flag('is_primary');
  Result.Active := Fields.Active(ARequireActive);
end;

procedure AddText(const ATarget: TJSONObject; const AName, AValue: string);
begin
  if AValue = '' then
    ATarget.AddPair(AName, TJSONNull.Create)
  else
    ATarget.AddPair(AName, AValue);
end;

procedure AddStamp(const ATarget: TJSONObject; const AActive: Boolean; const AVersion: Integer;
  const ACreatedAt, AUpdatedAt: string);
begin
  ATarget.AddPair('active', TJSONBool.Create(AActive));
  ATarget.AddPair('version', TJSONNumber.Create(AVersion));
  ATarget.AddPair('created_at', ACreatedAt);
  ATarget.AddPair('updated_at', AUpdatedAt);
end;

function CustomerResponse(const ACustomer: TCustomer): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ACustomer.Id);
  Result.AddPair('company_id', ACustomer.CompanyId);
  AddText(Result, 'name', ACustomer.Name);
  AddText(Result, 'phone', ACustomer.Phone);
  AddText(Result, 'phone2', ACustomer.Phone2);
  AddText(Result, 'document', ACustomer.Document);
  AddText(Result, 'email', ACustomer.Email);
  AddText(Result, 'note', ACustomer.Note);
  Result.AddPair('credit_limit_cents', TJSONNumber.Create(ACustomer.CreditLimitCents));
  AddStamp(Result, ACustomer.Active, ACustomer.Version, ACustomer.CreatedAt, ACustomer.UpdatedAt);
end;

function CustomerAddressResponse(const AAddress: TCustomerAddress): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AAddress.Id);
  Result.AddPair('company_id', AAddress.CompanyId);
  AddText(Result, 'customer_id', AAddress.CustomerId);
  AddText(Result, 'zip_code', AAddress.ZipCode);
  AddText(Result, 'street', AAddress.Street);
  AddText(Result, 'number', AAddress.Number);
  AddText(Result, 'complement', AAddress.Complement);
  AddText(Result, 'district', AAddress.District);
  AddText(Result, 'city', AAddress.City);
  AddText(Result, 'state', AAddress.State);
  AddText(Result, 'reference', AAddress.Reference);
  Result.AddPair('is_primary', TJSONBool.Create(AAddress.IsPrimary));
  AddStamp(Result, AAddress.Active, AAddress.Version, AAddress.CreatedAt, AAddress.UpdatedAt);
end;

end.
