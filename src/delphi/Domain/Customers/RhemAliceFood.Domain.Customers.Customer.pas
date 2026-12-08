unit RhemAliceFood.Domain.Customers.Customer;

// Cadastro do cliente e dos endereços, com as regras de validação. Texto vazio = não informado.

interface

const
  MaxCreditLimitCents = Int64(99999999999);

type
  TCustomer = record
    Id, CompanyId, Name, Phone, Phone2, Document, Email, Note: string;
    CreditLimitCents: Int64;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

  TCustomerAddress = record
    Id, CompanyId, CustomerId, ZipCode, Street, Number, Complement, District, City, State, Reference: string;
    IsPrimary, Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateCustomer(const ACustomer: TCustomer);
procedure ValidateCustomerAddress(const AAddress: TCustomerAddress);

implementation

uses
  System.SysUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Rules.Orders,
  RhemAliceFood.Domain.Core.Formats;

procedure Invalid(const AField: string);
begin
  raise EDomainValidation.Create('invalid_field:' + AField);
end;

procedure Required(const AValue, AField: string);
begin
  if AValue = '' then
    raise EDomainValidation.Create('required_field:' + AField);
end;

procedure CheckText(const AValue, AField: string; const AMax: Integer);
var
  C: Char;
begin
  if Length(AValue) > AMax then
    Invalid(AField);
  for C in AValue do
    if Ord(C) < 32 then
      Invalid(AField);
end;

procedure CheckDigits(const AValue, AField: string; const AMin, AMax: Integer);
var
  C: Char;
begin
  if AValue = '' then
    Exit;
  if (Length(AValue) < AMin) or (Length(AValue) > AMax) then
    Invalid(AField);
  for C in AValue do
    if not CharInSet(C, ['0'..'9']) then
      Invalid(AField);
end;

// Uma @, com texto dos dois lados, sem espaços.
function ValidEmail(const AValue: string): Boolean;
var
  At: Integer;
begin
  At := Pos('@', AValue);
  Result := (Pos(' ', AValue) = 0) and (At >= 2) and (At < Length(AValue)) and (PosEx('@', AValue, At + 1) = 0);
end;

procedure ValidateCustomer(const ACustomer: TCustomer);
begin
  Required(ACustomer.Name, 'name');
  CheckText(ACustomer.Name, 'name', 160);
  CheckDigits(ACustomer.Phone, 'phone', 8, 13);
  CheckDigits(ACustomer.Phone2, 'phone2', 8, 13);
  CheckDigits(ACustomer.Document, 'document', 11, 14);
  CheckText(ACustomer.Email, 'email', 120);
  CheckText(ACustomer.Note, 'note', 250);
  if (ACustomer.CreditLimitCents < 0) or (ACustomer.CreditLimitCents > MaxCreditLimitCents) then
    Invalid('credit_limit_cents');
  // CPF (11) ou CNPJ (14) com dígitos verificadores.
  if (ACustomer.Document <> '') and not TOrderRules.ValidCustomerDocument(ACustomer.Document) then
    Invalid('document');
  if (ACustomer.Email <> '') and not ValidEmail(ACustomer.Email) then
    Invalid('email');
end;

procedure ValidateCustomerAddress(const AAddress: TCustomerAddress);
const
  States: array[0..26] of string = ('AC', 'AL', 'AM', 'AP', 'BA', 'CE', 'DF', 'ES', 'GO', 'MA', 'MG', 'MS',
    'MT', 'PA', 'PB', 'PE', 'PI', 'PR', 'RJ', 'RN', 'RO', 'RR', 'RS', 'SC', 'SE', 'SP', 'TO');
begin
  Required(AAddress.CustomerId, 'customer_id');
  if not IsCanonicalId(AAddress.CustomerId) then
    Invalid('customer_id');
  CheckDigits(AAddress.ZipCode, 'zip_code', 8, 8);
  Required(AAddress.Street, 'street');
  CheckText(AAddress.Street, 'street', 120);
  CheckText(AAddress.Number, 'number', 10);
  CheckText(AAddress.Complement, 'complement', 60);
  CheckText(AAddress.District, 'district', 60);
  Required(AAddress.City, 'city');
  CheckText(AAddress.City, 'city', 60);
  Required(AAddress.State, 'state');
  if not MatchStr(AAddress.State, States) then
    Invalid('state');
  CheckText(AAddress.Reference, 'reference', 120);
end;

end.
