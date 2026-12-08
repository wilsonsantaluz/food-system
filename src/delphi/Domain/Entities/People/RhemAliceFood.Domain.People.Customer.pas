unit RhemAliceFood.Domain.People.Customer;

// Cliente da empresa e seus endereços, com as regras de validação. Texto vazio = não informado.
// Entidades do contexto de persistência da requisição: nunca liberar manualmente.

interface

uses
  RhemAliceFood.Domain.Core.Entity;

const
  MaxCreditLimitCents = Int64(99999999999);

type
  TCustomerData = record
    Name, Phone, Phone2, Document, Email, Note: string;
    CreditLimitCents: Int64;
  end;

  TCustomerAddressData = record
    CustomerId, ZipCode, Street, Number, Complement, District, City, State, Reference: string;
    IsPrimary: Boolean;
  end;

  TCustomer = class(TScopedEntity)
  strict private
    FData: TCustomerData;
  public
    // Novo cliente na empresa; EDomainValidation com o código do campo quando inválido.
    procedure Define(const ACompanyId: string; const AData: TCustomerData; const AActive: Boolean);
    // Alteração com a versão esperada pelo cliente HTTP (If-Match); substitui todos os campos.
    procedure Change(const AData: TCustomerData; const AActive: Boolean; const AExpectedVersion: Integer);
    // Reconstituição do que está gravado (somente a persistência chama).
    procedure Restore(const AData: TCustomerData);
    property Data: TCustomerData read FData;
  end;

  TCustomerAddress = class(TScopedEntity)
  strict private
    FData: TCustomerAddressData;
  public
    procedure Define(const ACompanyId: string; const AData: TCustomerAddressData; const AActive: Boolean);
    procedure Change(const AData: TCustomerAddressData; const AActive: Boolean; const AExpectedVersion: Integer);
    procedure Restore(const AData: TCustomerAddressData);
    property Data: TCustomerAddressData read FData;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateCustomer(const AData: TCustomerData);
procedure ValidateCustomerAddress(const AData: TCustomerAddressData);

implementation

uses
  System.SysUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Orders.Rules,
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

procedure ValidateCustomer(const AData: TCustomerData);
begin
  Required(AData.Name, 'name');
  CheckText(AData.Name, 'name', 160);
  CheckDigits(AData.Phone, 'phone', 8, 13);
  CheckDigits(AData.Phone2, 'phone2', 8, 13);
  CheckDigits(AData.Document, 'document', 11, 14);
  CheckText(AData.Email, 'email', 120);
  CheckText(AData.Note, 'note', 250);
  if (AData.CreditLimitCents < 0) or (AData.CreditLimitCents > MaxCreditLimitCents) then
    Invalid('credit_limit_cents');
  // CPF (11) ou CNPJ (14) com dígitos verificadores.
  if (AData.Document <> '') and not TOrderRules.ValidCustomerDocument(AData.Document) then
    Invalid('document');
  if (AData.Email <> '') and not ValidEmail(AData.Email) then
    Invalid('email');
end;

procedure ValidateCustomerAddress(const AData: TCustomerAddressData);
const
  States: array[0..26] of string = ('AC', 'AL', 'AM', 'AP', 'BA', 'CE', 'DF', 'ES', 'GO', 'MA', 'MG', 'MS',
    'MT', 'PA', 'PB', 'PE', 'PI', 'PR', 'RJ', 'RN', 'RO', 'RR', 'RS', 'SC', 'SE', 'SP', 'TO');
begin
  Required(AData.CustomerId, 'customer_id');
  if not IsCanonicalId(AData.CustomerId) then
    Invalid('customer_id');
  CheckDigits(AData.ZipCode, 'zip_code', 8, 8);
  Required(AData.Street, 'street');
  CheckText(AData.Street, 'street', 120);
  CheckText(AData.Number, 'number', 10);
  CheckText(AData.Complement, 'complement', 60);
  CheckText(AData.District, 'district', 60);
  Required(AData.City, 'city');
  CheckText(AData.City, 'city', 60);
  Required(AData.State, 'state');
  if not MatchStr(AData.State, States) then
    Invalid('state');
  CheckText(AData.Reference, 'reference', 120);
end;

{ TCustomer }

procedure TCustomer.Define(const ACompanyId: string; const AData: TCustomerData; const AActive: Boolean);
begin
  ValidateCustomer(AData);
  Identify(ACompanyId, AActive);
  FData := AData;
end;

procedure TCustomer.Change(const AData: TCustomerData; const AActive: Boolean; const AExpectedVersion: Integer);
begin
  CheckVersion(AExpectedVersion);
  ValidateCustomer(AData);
  Revise(AActive, AExpectedVersion);
  FData := AData;
end;

procedure TCustomer.Restore(const AData: TCustomerData);
begin
  FData := AData;
end;

{ TCustomerAddress }

procedure TCustomerAddress.Define(const ACompanyId: string; const AData: TCustomerAddressData;
  const AActive: Boolean);
begin
  ValidateCustomerAddress(AData);
  Identify(ACompanyId, AActive);
  FData := AData;
end;

procedure TCustomerAddress.Change(const AData: TCustomerAddressData; const AActive: Boolean;
  const AExpectedVersion: Integer);
begin
  CheckVersion(AExpectedVersion);
  ValidateCustomerAddress(AData);
  Revise(AActive, AExpectedVersion);
  FData := AData;
end;

procedure TCustomerAddress.Restore(const AData: TCustomerAddressData);
begin
  FData := AData;
end;

end.
