unit RhemAliceFood.Application.People.CustomerService;

// Serviço de clientes: cadastro, endereços e consulta da conta-corrente, sempre no escopo da
// empresa. Quem está vinculado a uma filial também mantém clientes (o cliente é da empresa).

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.People.Customer,
  RhemAliceFood.Domain.People.Repositories, RhemAliceFood.Application.People.Dtos;

type
  TCustomerService = class(TScopedService)
  strict private
    FCustomers: ICustomerRepository;
    FAddresses: ICustomerAddressRepository;
    FLedger: ICustomerLedger;
    function LoadCustomer(const ACompanyId, AId: string): TCustomer;
    function LoadAddress(const ACompanyId, AId: string): TCustomerAddress;
    // Dono do endereço; inativo só é recusado quando a referência muda.
    procedure CheckOwner(const ACompanyId, ACustomerId: string; const AChanged: Boolean);
  public
    constructor Create(const AWork: IUnitOfWork; const ACustomers: ICustomerRepository;
      const AAddresses: ICustomerAddressRepository; const ALedger: ICustomerLedger;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;

    function ListCustomers(const ACaller: TCaller; const ACompanyId: string;
      const AQuery: TListQuery): TListResult<TCustomerDto>;
    function GetCustomer(const ACaller: TCaller; const ACompanyId, AId: string): TCustomerDto;
    function CreateCustomer(const ACaller: TCaller; const ACompanyId: string;
      const AInput: TCustomerInput): TCustomerDto;
    function UpdateCustomer(const ACaller: TCaller; const ACompanyId, AId: string; const AInput: TCustomerInput;
      const AExpectedVersion: Integer): TCustomerDto;
    procedure DeleteCustomer(const ACaller: TCaller; const ACompanyId, AId: string; const AExpectedVersion: Integer);

    function ListAddresses(const ACaller: TCaller; const ACompanyId: string;
      const AQuery: TListQuery): TListResult<TCustomerAddressDto>;
    function GetAddress(const ACaller: TCaller; const ACompanyId, AId: string): TCustomerAddressDto;
    function CreateAddress(const ACaller: TCaller; const ACompanyId: string;
      const AInput: TCustomerAddressInput): TCustomerAddressDto;
    function UpdateAddress(const ACaller: TCaller; const ACompanyId, AId: string;
      const AInput: TCustomerAddressInput; const AExpectedVersion: Integer): TCustomerAddressDto;
    procedure DeleteAddress(const ACaller: TCaller; const ACompanyId, AId: string; const AExpectedVersion: Integer);

    // Saldos do fiado da empresa e o total a receber.
    function ListBalances(const ACaller: TCaller; const ACompanyId: string): TCustomerBalancesDto;
    // Saldo e extrato (ALimit lançamentos, 1..200, mais recentes primeiro).
    function GetAccount(const ACaller: TCaller; const ACompanyId, ACustomerId: string;
      const ALimit: Integer): TCustomerAccountDto;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.People.Account, RhemAliceFood.Application.People.Mappers;

const
  ReadPermission = 'customers.read';
  WritePermission = 'customers.write';

constructor TCustomerService.Create(const AWork: IUnitOfWork; const ACustomers: ICustomerRepository;
  const AAddresses: ICustomerAddressRepository; const ALedger: ICustomerLedger; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FCustomers := ACustomers;
  FAddresses := AAddresses;
  FLedger := ALedger;
end;

destructor TCustomerService.Destroy;
begin
  // Repositórios antes do contexto de persistência (liberado pela base).
  FCustomers := nil;
  FAddresses := nil;
  FLedger := nil;
  inherited;
end;

function TCustomerService.LoadCustomer(const ACompanyId, AId: string): TCustomer;
begin
  // ID de outra empresa responde como inexistente.
  Result := FCustomers.Find(ACompanyId, RecordId(AId));
  if Result = nil then
    raise ERecordNotFound.Create('not_found');
end;

function TCustomerService.LoadAddress(const ACompanyId, AId: string): TCustomerAddress;
begin
  Result := FAddresses.Find(ACompanyId, RecordId(AId));
  if Result = nil then
    raise ERecordNotFound.Create('not_found');
end;

procedure TCustomerService.CheckOwner(const ACompanyId, ACustomerId: string; const AChanged: Boolean);
var
  Owner: TCustomer;
begin
  Owner := FCustomers.Find(ACompanyId, ACustomerId);
  if Owner = nil then
    raise EDomainValidation.Create('invalid_reference:customer_id');
  if AChanged and not Owner.Active then
    raise EDomainValidation.Create('inactive_reference:customer_id');
end;

{ Clientes }

function TCustomerService.ListCustomers(const ACaller: TCaller; const ACompanyId: string;
  const AQuery: TListQuery): TListResult<TCustomerDto>;
var
  Found: TListResult<TCustomerDto>;
  Query: TListQuery;
begin
  Query := AQuery;
  CheckQuery(Query, ['name', 'phone', 'phone2', 'document', 'email', 'note', 'credit_limit_cents']);
  RunCompany(ACaller, ACompanyId, ReadPermission, True,
    procedure(AContext: TAccessContext)
    begin
      Found := TPeopleMapper.ToDto(FCustomers.Page(AContext.Scope.CompanyId, Query));
    end);
  Result := Found;
end;

function TCustomerService.GetCustomer(const ACaller: TCaller; const ACompanyId, AId: string): TCustomerDto;
var
  Found: TCustomerDto;
begin
  RunCompany(ACaller, ACompanyId, ReadPermission, True,
    procedure(AContext: TAccessContext)
    begin
      Found := TPeopleMapper.ToDto(LoadCustomer(AContext.Scope.CompanyId, AId));
    end);
  Result := Found;
end;

function TCustomerService.CreateCustomer(const ACaller: TCaller; const ACompanyId: string;
  const AInput: TCustomerInput): TCustomerDto;
var
  Saved: TCustomerDto;
  Input: TCustomerInput;
begin
  Input := AInput;
  RunCompany(ACaller, ACompanyId, WritePermission, True,
    procedure(AContext: TAccessContext)
    var
      Customer: TCustomer;
    begin
      Customer := FCustomers.New;
      Customer.Define(AContext.Scope.CompanyId, TPeopleMapper.CustomerData(Input), Input.Active);
      FCustomers.Add(Customer);
      Audit('customers.create', Customer.Id, AContext);
      Saved := TPeopleMapper.ToDto(Customer);
    end);
  Result := Saved;
end;

function TCustomerService.UpdateCustomer(const ACaller: TCaller; const ACompanyId, AId: string;
  const AInput: TCustomerInput; const AExpectedVersion: Integer): TCustomerDto;
var
  Saved: TCustomerDto;
  Input: TCustomerInput;
begin
  Input := AInput;
  RunCompany(ACaller, ACompanyId, WritePermission, True,
    procedure(AContext: TAccessContext)
    var
      Customer: TCustomer;
    begin
      Customer := LoadCustomer(AContext.Scope.CompanyId, AId);
      Customer.Change(TPeopleMapper.CustomerData(Input), Input.Active, AExpectedVersion);
      FCustomers.Update(Customer);
      Audit('customers.update', Customer.Id, AContext);
      Saved := TPeopleMapper.ToDto(Customer);
    end);
  Result := Saved;
end;

procedure TCustomerService.DeleteCustomer(const ACaller: TCaller; const ACompanyId, AId: string;
  const AExpectedVersion: Integer);
begin
  RunCompany(ACaller, ACompanyId, WritePermission, True,
    procedure(AContext: TAccessContext)
    var
      Customer: TCustomer;
    begin
      Customer := LoadCustomer(AContext.Scope.CompanyId, AId);
      Customer.CheckVersion(AExpectedVersion, True);
      FCustomers.Remove(Customer);
      Audit('customers.delete', Customer.Id, AContext);
    end);
end;

{ Endereços }

function TCustomerService.ListAddresses(const ACaller: TCaller; const ACompanyId: string;
  const AQuery: TListQuery): TListResult<TCustomerAddressDto>;
var
  Found: TListResult<TCustomerAddressDto>;
  Query: TListQuery;
begin
  Query := AQuery;
  CheckQuery(Query, ['customer_id', 'zip_code', 'street', 'number', 'complement', 'district', 'city', 'state',
    'reference', 'is_primary']);
  RunCompany(ACaller, ACompanyId, ReadPermission, True,
    procedure(AContext: TAccessContext)
    begin
      Found := TPeopleMapper.ToDto(FAddresses.Page(AContext.Scope.CompanyId, Query));
    end);
  Result := Found;
end;

function TCustomerService.GetAddress(const ACaller: TCaller; const ACompanyId, AId: string): TCustomerAddressDto;
var
  Found: TCustomerAddressDto;
begin
  RunCompany(ACaller, ACompanyId, ReadPermission, True,
    procedure(AContext: TAccessContext)
    begin
      Found := TPeopleMapper.ToDto(LoadAddress(AContext.Scope.CompanyId, AId));
    end);
  Result := Found;
end;

function TCustomerService.CreateAddress(const ACaller: TCaller; const ACompanyId: string;
  const AInput: TCustomerAddressInput): TCustomerAddressDto;
var
  Saved: TCustomerAddressDto;
  Input: TCustomerAddressInput;
begin
  Input := AInput;
  RunCompany(ACaller, ACompanyId, WritePermission, True,
    procedure(AContext: TAccessContext)
    var
      Address: TCustomerAddress;
    begin
      Address := FAddresses.New;
      Address.Define(AContext.Scope.CompanyId, TPeopleMapper.AddressData(Input), Input.Active);
      CheckOwner(AContext.Scope.CompanyId, Address.Data.CustomerId, True);
      FAddresses.Add(Address);
      Audit('customer-addresses.create', Address.Id, AContext);
      Saved := TPeopleMapper.ToDto(Address);
    end);
  Result := Saved;
end;

function TCustomerService.UpdateAddress(const ACaller: TCaller; const ACompanyId, AId: string;
  const AInput: TCustomerAddressInput; const AExpectedVersion: Integer): TCustomerAddressDto;
var
  Saved: TCustomerAddressDto;
  Input: TCustomerAddressInput;
begin
  Input := AInput;
  RunCompany(ACaller, ACompanyId, WritePermission, True,
    procedure(AContext: TAccessContext)
    var
      Address: TCustomerAddress;
      PreviousOwner: string;
    begin
      Address := LoadAddress(AContext.Scope.CompanyId, AId);
      PreviousOwner := Address.Data.CustomerId;
      Address.Change(TPeopleMapper.AddressData(Input), Input.Active, AExpectedVersion);
      CheckOwner(AContext.Scope.CompanyId, Address.Data.CustomerId, Address.Data.CustomerId <> PreviousOwner);
      FAddresses.Update(Address);
      Audit('customer-addresses.update', Address.Id, AContext);
      Saved := TPeopleMapper.ToDto(Address);
    end);
  Result := Saved;
end;

procedure TCustomerService.DeleteAddress(const ACaller: TCaller; const ACompanyId, AId: string;
  const AExpectedVersion: Integer);
begin
  RunCompany(ACaller, ACompanyId, WritePermission, True,
    procedure(AContext: TAccessContext)
    var
      Address: TCustomerAddress;
    begin
      Address := LoadAddress(AContext.Scope.CompanyId, AId);
      Address.CheckVersion(AExpectedVersion, True);
      FAddresses.Remove(Address);
      Audit('customer-addresses.delete', Address.Id, AContext);
    end);
end;

{ Conta-corrente }

function TCustomerService.ListBalances(const ACaller: TCaller; const ACompanyId: string): TCustomerBalancesDto;
var
  Found: TCustomerBalancesDto;
begin
  RunCompany(ACaller, ACompanyId, ReadPermission, True,
    procedure(AContext: TAccessContext)
    begin
      Found := TPeopleMapper.ToBalances(FLedger.Balances(AContext.Scope.CompanyId));
    end);
  Result := Found;
end;

function TCustomerService.GetAccount(const ACaller: TCaller; const ACompanyId, ACustomerId: string;
  const ALimit: Integer): TCustomerAccountDto;
var
  Found: TCustomerAccountDto;
begin
  if (ALimit < 1) or (ALimit > 200) then
    raise EDomainValidation.Create('invalid_filter');
  RunCompany(ACaller, ACompanyId, ReadPermission, True,
    procedure(AContext: TAccessContext)
    var
      Customer: TCustomerAccountInfo;
      Id: string;
    begin
      Id := RecordId(ACustomerId);
      if not FLedger.Find(AContext.Scope.CompanyId, Id, Customer) then
        raise ERecordNotFound.Create('not_found');
      Found := TPeopleMapper.ToDto(Customer, FLedger.Entries(Id, ALimit));
    end);
  Result := Found;
end;

end.
