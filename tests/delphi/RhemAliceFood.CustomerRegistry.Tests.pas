unit RhemAliceFood.CustomerRegistry.Tests;

// Casos de uso do cadastro de clientes com fakes: transação, versão e referência.

interface

uses
  DUnitX.TestFramework, System.SysUtils, RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Customers.Ports,
  RhemAliceFood.Domain.Customers.Customer, RhemAliceFood.Domain.Customers.Registry,
  RhemAliceFood.Application.Customers.RegistryUseCase;

type
  TFakeWork = class(TInterfacedObject, IUnitOfWork)
  public
    Active: Boolean;
    Commits, Rollbacks: Integer;
    procedure BeginTransaction;
    procedure Commit;
    procedure Rollback;
    function IsActive: Boolean;
  end;

  TFakeAccess = class(TInterfacedObject, ICustomerScope, IAuthorizer, ISessionAuthenticator)
  public
    Audited: string;
    function CompanyExists(const ACompanyId: string): Boolean;
    function ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
    function Demand(const AIdentity: TSessionIdentity; const APermission: string; const AScope: TRecordScope;
      const ABranchRead: Boolean; const ARequestId, AOrigin: string): TAccessContext;
    function Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
  end;

  // Guarda um cliente; o suficiente para os casos de uso testados.
  TFakeRegistry = class(TInterfacedObject, ICustomerRegistry)
  public
    Stored: TCustomer;
    function FindCustomer(const ACompanyId, AId: string; out ACustomer: TCustomer): Boolean;
    function ListCustomers(const ACompanyId: string; const AQuery: TRegistryQuery): TCustomerList;
    procedure InsertCustomer(const ACustomer: TCustomer);
    function UpdateCustomer(const ACustomer: TCustomer; const AExpectedVersion: Integer): Boolean;
    function DeleteCustomer(const ACompanyId, AId: string): Boolean;
    function FindAddress(const ACompanyId, AId: string; out AAddress: TCustomerAddress): Boolean;
    function ListAddresses(const ACompanyId: string; const AQuery: TRegistryQuery): TAddressList;
    procedure InsertAddress(const AAddress: TCustomerAddress);
    function UpdateAddress(const AAddress: TCustomerAddress; const AExpectedVersion: Integer): Boolean;
    function DeleteAddress(const ACompanyId, AId: string): Boolean;
  end;

  {$M+}
  [TestFixture]
  TCustomerRegistryTests = class
  private
    FWork: TFakeWork;
    FAccess: TFakeAccess;
    FRegistry: TFakeRegistry;
    // Mantêm os fakes vivos durante o teste.
    FWorkRef: IUnitOfWork;
    FScopeRef: ICustomerScope;
    FRegistryRef: ICustomerRegistry;
    function NewCase(const AClass: TRegistryUseCaseClass): TRegistryUseCase;
  published
    [Setup] procedure Setup;
    [Test] procedure CreateAuditsAndCommits;
    [Test] procedure UpdateWithStaleVersionRollsBack;
    [Test] procedure AddressOfUnknownCustomerIsRefused;
  end;
  {$M-}

implementation

uses
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Application.Customers.CreateCustomer, RhemAliceFood.Application.Customers.UpdateCustomer,
  RhemAliceFood.Application.Customers.CreateCustomerAddress;

const
  Company = '11111111-1111-1111-1111-111111111111';

procedure TFakeWork.BeginTransaction;
begin
  Active := True;
end;

procedure TFakeWork.Commit;
begin
  Active := False;
  Inc(Commits);
end;

procedure TFakeWork.Rollback;
begin
  Active := False;
  Inc(Rollbacks);
end;

function TFakeWork.IsActive: Boolean;
begin
  Result := Active;
end;

function TFakeAccess.CompanyExists(const ACompanyId: string): Boolean;
begin
  Result := ACompanyId = Company;
end;

function TFakeAccess.ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
begin
  ACompanyId := '';
  Result := False;
end;

procedure TFakeAccess.Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
begin
  Audited := AAction;
end;

function TFakeAccess.Demand(const AIdentity: TSessionIdentity; const APermission: string;
  const AScope: TRecordScope; const ABranchRead: Boolean; const ARequestId, AOrigin: string): TAccessContext;
begin
  Result := Default(TAccessContext);
  Result.Scope := AScope;
end;

function TFakeAccess.Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
begin
  Result := Default(TSessionIdentity);
end;

function TFakeRegistry.FindCustomer(const ACompanyId, AId: string; out ACustomer: TCustomer): Boolean;
begin
  Result := (AId <> '') and (AId = Stored.Id);
  if Result then
    ACustomer := Stored;
end;

function TFakeRegistry.ListCustomers(const ACompanyId: string; const AQuery: TRegistryQuery): TCustomerList;
begin
  Result := Default(TCustomerList);
end;

procedure TFakeRegistry.InsertCustomer(const ACustomer: TCustomer);
begin
  Stored := ACustomer;
end;

function TFakeRegistry.UpdateCustomer(const ACustomer: TCustomer; const AExpectedVersion: Integer): Boolean;
begin
  Stored := ACustomer;
  Result := True;
end;

function TFakeRegistry.DeleteCustomer(const ACompanyId, AId: string): Boolean;
begin
  Result := False;
end;

function TFakeRegistry.FindAddress(const ACompanyId, AId: string; out AAddress: TCustomerAddress): Boolean;
begin
  Result := False;
end;

function TFakeRegistry.ListAddresses(const ACompanyId: string; const AQuery: TRegistryQuery): TAddressList;
begin
  Result := Default(TAddressList);
end;

procedure TFakeRegistry.InsertAddress(const AAddress: TCustomerAddress);
begin
  Assert.Fail('o endereço não deveria ser gravado');
end;

function TFakeRegistry.UpdateAddress(const AAddress: TCustomerAddress; const AExpectedVersion: Integer): Boolean;
begin
  Result := False;
end;

function TFakeRegistry.DeleteAddress(const ACompanyId, AId: string): Boolean;
begin
  Result := False;
end;

procedure TCustomerRegistryTests.Setup;
begin
  FWork := TFakeWork.Create;
  FWorkRef := FWork;
  FAccess := TFakeAccess.Create;
  FScopeRef := FAccess;
  FRegistry := TFakeRegistry.Create;
  FRegistryRef := FRegistry;
end;

function TCustomerRegistryTests.NewCase(const AClass: TRegistryUseCaseClass): TRegistryUseCase;
begin
  Result := AClass.Create(FWorkRef, FRegistryRef, FScopeRef, FAccess, FAccess);
end;

procedure TCustomerRegistryTests.CreateAuditsAndCommits;
var
  UseCase: TCreateCustomer;
  Input, Saved: TCustomer;
begin
  Input := Default(TCustomer);
  Input.Name := 'Maria';
  UseCase := NewCase(TCreateCustomer) as TCreateCustomer;
  try
    Saved := UseCase.Execute('t', Company, Input, 'r', 'o');
  finally
    UseCase.Free;
  end;
  Assert.AreEqual(Company, Saved.CompanyId);
  Assert.AreEqual(1, Saved.Version);
  Assert.AreEqual('customers.create', FAccess.Audited);
  Assert.AreEqual(1, FWork.Commits);
end;

procedure TCustomerRegistryTests.UpdateWithStaleVersionRollsBack;
var
  UseCase: TUpdateCustomer;
begin
  FRegistry.Stored.Id := '22222222-2222-2222-2222-222222222222';
  FRegistry.Stored.Version := 3;
  UseCase := NewCase(TUpdateCustomer) as TUpdateCustomer;
  try
    Assert.WillRaise(
      procedure
      begin
        UseCase.Execute('t', Company, '22222222-2222-2222-2222-222222222222', Default(TCustomer), 2, 'r', 'o');
      end, ERecordConflict);
  finally
    UseCase.Free;
  end;
  Assert.AreEqual(1, FWork.Rollbacks);
  Assert.AreEqual(0, FWork.Commits);
end;

procedure TCustomerRegistryTests.AddressOfUnknownCustomerIsRefused;
var
  UseCase: TCreateCustomerAddress;
  Input: TCustomerAddress;
begin
  Input := Default(TCustomerAddress);
  Input.CustomerId := '33333333-3333-3333-3333-333333333333';
  Input.Street := 'Rua A';
  Input.City := 'Natal';
  Input.State := 'RN';
  UseCase := NewCase(TCreateCustomerAddress) as TCreateCustomerAddress;
  try
    Assert.WillRaiseWithMessage(
      procedure
      begin
        UseCase.Execute('t', Company, Input, 'r', 'o');
      end, EDomainValidation, 'invalid_reference:customer_id');
  finally
    UseCase.Free;
  end;
  Assert.AreEqual(1, FWork.Rollbacks);
end;

initialization
  TDUnitX.RegisterTestFixture(TCustomerRegistryTests);

end.
