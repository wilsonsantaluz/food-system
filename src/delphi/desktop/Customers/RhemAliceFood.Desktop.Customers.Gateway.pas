unit RhemAliceFood.Desktop.Customers.Gateway;

// Contrato HTTP/JSON da tela Clientes: caminhos, leitura e montagem dos registros.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  TCustomerRow = record
    Id, Name, Document, Phone, Phone2, Email, Note: string;
    CreditLimitCents: Int64;
    Active: Boolean;
    Version: Integer;
  end;

  TAddressRow = record
    Id, CustomerId, ZipCode, Street, Number, Complement, District, City, State, Reference: string;
    IsPrimary: Boolean;
    Version: Integer;
  end;

  ICustomersGateway = interface
    ['{2C84F1A9-6D35-4E0B-A7C2-91B0D4E85F36}']
    // JSON { data: [...] } para o grid; o chamador é dono do resultado.
    function ListAddresses(const ACustomerId: string): TJSONObject;
    // Inclui (Id vazio) ou altera; devolve o Id gravado.
    function SaveAddress(const ARow: TAddressRow): string;
    procedure DeleteAddress(const AId: string; const AVersion: Integer);
  end;

  THttpCustomersGateway = class(TInterfacedObject, ICustomersGateway)
  private
    FClient: TApiClient;
    FToken, FBasePath: string;
  public
    // Fotografia da sessão no momento da operação (segura na thread de trabalho).
    constructor Create(const AClient: TApiClient; const AToken, ACompanyId: string);
    function ListAddresses(const ACustomerId: string): TJSONObject;
    function SaveAddress(const ARow: TAddressRow): string;
    procedure DeleteAddress(const AId: string; const AVersion: Integer);
  end;

function CustomersPath(const ACompanyId: string): string;
function ParseCustomer(const AJson: TJSONObject): TCustomerRow;
function ParseAddress(const AJson: TJSONObject): TAddressRow;
function CustomerBody(const ARow: TCustomerRow): TJSONObject;
function AddressBody(const ARow: TAddressRow): TJSONObject;

implementation

// Opcionais vão como null quando vazios: o contrato recusa string vazia.
procedure AddOptional(const AObject: TJSONObject; const AName, AValue: string);
begin
  if Trim(AValue) = '' then
    AObject.AddPair(AName, TJSONNull.Create)
  else
    AObject.AddPair(AName, Trim(AValue));
end;

function CustomersPath(const ACompanyId: string): string;
begin
  if ACompanyId = '' then
    Exit('');
  Result := '/v1/companies/' + ACompanyId + '/customers';
end;

function ParseCustomer(const AJson: TJSONObject): TCustomerRow;
begin
  Result.Id := JsonText(AJson, 'id');
  Result.Name := JsonText(AJson, 'name');
  Result.Document := JsonText(AJson, 'document');
  Result.Phone := JsonText(AJson, 'phone');
  Result.Phone2 := JsonText(AJson, 'phone2');
  Result.Email := JsonText(AJson, 'email');
  Result.Note := JsonText(AJson, 'note');
  Result.CreditLimitCents := JsonInt(AJson, 'credit_limit_cents');
  Result.Active := JsonBool(AJson, 'active');
  Result.Version := JsonInt(AJson, 'version');
end;

function ParseAddress(const AJson: TJSONObject): TAddressRow;
begin
  Result.Id := JsonText(AJson, 'id');
  Result.CustomerId := JsonText(AJson, 'customer_id');
  Result.ZipCode := JsonText(AJson, 'zip_code');
  Result.Street := JsonText(AJson, 'street');
  Result.Number := JsonText(AJson, 'number');
  Result.Complement := JsonText(AJson, 'complement');
  Result.District := JsonText(AJson, 'district');
  Result.City := JsonText(AJson, 'city');
  Result.State := JsonText(AJson, 'state');
  Result.Reference := JsonText(AJson, 'reference');
  Result.IsPrimary := JsonBool(AJson, 'is_primary');
  Result.Version := JsonInt(AJson, 'version');
end;

function CustomerBody(const ARow: TCustomerRow): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', Trim(ARow.Name));
  AddOptional(Result, 'document', ARow.Document);
  AddOptional(Result, 'phone', ARow.Phone);
  AddOptional(Result, 'phone2', ARow.Phone2);
  AddOptional(Result, 'email', ARow.Email);
  AddOptional(Result, 'note', ARow.Note);
  Result.AddPair('credit_limit_cents', TJSONNumber.Create(ARow.CreditLimitCents));
  Result.AddPair('active', TJSONBool.Create(ARow.Active));
end;

function AddressBody(const ARow: TAddressRow): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('customer_id', ARow.CustomerId);
  AddOptional(Result, 'zip_code', ARow.ZipCode);
  Result.AddPair('street', Trim(ARow.Street));
  AddOptional(Result, 'number', ARow.Number);
  AddOptional(Result, 'complement', ARow.Complement);
  AddOptional(Result, 'district', ARow.District);
  Result.AddPair('city', Trim(ARow.City));
  Result.AddPair('state', ARow.State);
  AddOptional(Result, 'reference', ARow.Reference);
  Result.AddPair('is_primary', TJSONBool.Create(ARow.IsPrimary));
end;

constructor THttpCustomersGateway.Create(const AClient: TApiClient; const AToken, ACompanyId: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
  FBasePath := '/v1/companies/' + ACompanyId + '/customer-addresses';
end;

function THttpCustomersGateway.ListAddresses(const ACustomerId: string): TJSONObject;
begin
  Result := FClient.Get(FToken, FBasePath + '?page_size=100&customer_id=' + ACustomerId);
end;

function THttpCustomersGateway.SaveAddress(const ARow: TAddressRow): string;
var
  Body, Saved: TJSONObject;
  Json: string;
begin
  Body := AddressBody(ARow);
  try
    Json := Body.ToJSON;
  finally
    Body.Free;
  end;
  if ARow.Id = '' then
    Saved := FClient.Post(FToken, FBasePath, Json)
  else
    Saved := FClient.Put(FToken, FBasePath + '/' + ARow.Id, Json, ARow.Version);
  try
    Result := JsonText(Saved, 'id');
  finally
    Saved.Free;
  end;
end;

procedure THttpCustomersGateway.DeleteAddress(const AId: string; const AVersion: Integer);
begin
  FClient.DeleteWithVersion(FToken, FBasePath + '/' + AId, AVersion);
end;

end.
