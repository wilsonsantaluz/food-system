unit RhemAliceFood.CustomerRegistry.Tests;

// Serviço de clientes (contexto Pessoas) com fakes: transação, versão e referência.

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Generics.Collections, RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Service, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Core.Entity,
  RhemAliceFood.Domain.People.Customer, RhemAliceFood.Domain.People.Account,
  RhemAliceFood.Domain.People.Repositories, RhemAliceFood.Application.People.CustomerService;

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

  TFakeAccess = class(TInterfacedObject, IScopeDirectory, IAuthorizer, ISessionAuthenticator)
  public
    Audited: string;
    function CompanyExists(const ACompanyId: string): Boolean;
    function ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
    function Demand(const AIdentity: TSessionIdentity; const APermission: string; const AScope: TRecordScope;
      const ABranchRead: Boolean; const ARequestId, AOrigin: string): TAccessContext;
    function Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
  end;

  // Repositório em memória, dono das entidades (como o contexto de persistência).
  TFakeRepository<T: TScopedEntity, constructor> = class(TInterfacedObject)
  public
    Items: TObjectList<T>;
    Added: Integer;
    constructor Create;
    destructor Destroy; override;
    function New: T;
    function Find(const AScopeId, AId: string): T;
    function Page(const AScopeId: string; const AQuery: TListQuery): TListResult<T>;
    procedure Add(const AEntity: T);
    procedure Update(const AEntity: T);
    procedure Remove(const AEntity: T);
    function References: TArray<string>;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  TFakeCustomers = class(TFakeRepository<TCustomer>, ICustomerRepository);
  TFakeAddresses = class(TFakeRepository<TCustomerAddress>, ICustomerAddressRepository);

  TFakeLedger = class(TInterfacedObject, ICustomerLedger)
  public
    function Find(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
    function Lock(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
    function Balances(const ACompanyId: string): TArray<TCustomerAccountInfo>;
    function Entries(const ACustomerId: string; const ALimit: Integer): TArray<TLedgerEntry>;
    function HasKey(const ACustomerId, AIdempotencyKey: string): Boolean;
    procedure InsertReceipt(const AEntry: TLedgerEntry; const AReference: string);
  end;

  {$M+}
  [TestFixture]
  TCustomerRegistryTests = class
  private
    FWork: TFakeWork;
    FAccess: TFakeAccess;
    FCustomers: TFakeCustomers;
    FAddresses: TFakeAddresses;
    FService: TCustomerService;
  published
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    [Test] procedure CreateAuditsAndCommits;
    [Test] procedure UpdateWithStaleVersionRollsBack;
    [Test] procedure AddressOfUnknownCustomerIsRefused;
  end;
  {$M-}

implementation

uses
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.People.Dtos;

const
  Company = '11111111-1111-1111-1111-111111111111';
  Caller: TCaller = (Token: 't'; RequestId: 'r'; Origin: 'o');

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

constructor TFakeRepository<T>.Create;
begin
  inherited Create;
  Items := TObjectList<T>.Create(True);
end;

destructor TFakeRepository<T>.Destroy;
begin
  Items.Free;
  inherited;
end;

function TFakeRepository<T>.New: T;
begin
  Result := T.Create;
  Items.Add(Result);
end;

function TFakeRepository<T>.Find(const AScopeId, AId: string): T;
var
  Item: T;
begin
  for Item in Items do
    if (Item.Id = AId) and (Item.CompanyId = AScopeId) then
      Exit(Item);
  Result := nil;
end;

function TFakeRepository<T>.Page(const AScopeId: string; const AQuery: TListQuery): TListResult<T>;
begin
  Result := Default(TListResult<T>);
end;

procedure TFakeRepository<T>.Add(const AEntity: T);
begin
  AEntity.Stamp('2026-01-01T00:00:00.000Z', '2026-01-01T00:00:00.000Z');
  Inc(Added);
end;

procedure TFakeRepository<T>.Update(const AEntity: T);
begin
end;

procedure TFakeRepository<T>.Remove(const AEntity: T);
begin
end;

function TFakeRepository<T>.References: TArray<string>;
begin
  Result := [];
end;

function TFakeRepository<T>.ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
begin
  Result := rfMissing;
end;

function TFakeLedger.Find(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
begin
  Result := False;
end;

function TFakeLedger.Lock(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
begin
  Result := False;
end;

function TFakeLedger.Balances(const ACompanyId: string): TArray<TCustomerAccountInfo>;
begin
  Result := nil;
end;

function TFakeLedger.Entries(const ACustomerId: string; const ALimit: Integer): TArray<TLedgerEntry>;
begin
  Result := nil;
end;

function TFakeLedger.HasKey(const ACustomerId, AIdempotencyKey: string): Boolean;
begin
  Result := False;
end;

procedure TFakeLedger.InsertReceipt(const AEntry: TLedgerEntry; const AReference: string);
begin
end;

procedure TCustomerRegistryTests.Setup;
begin
  FWork := TFakeWork.Create;
  FAccess := TFakeAccess.Create;
  FCustomers := TFakeCustomers.Create;
  FAddresses := TFakeAddresses.Create;
  // O serviço segura as referências; os fakes vivem até ele ser liberado.
  FService := TCustomerService.Create(FWork, FCustomers, FAddresses, TFakeLedger.Create, FAccess, FAccess, FAccess);
end;

procedure TCustomerRegistryTests.TearDown;
begin
  FreeAndNil(FService);
end;

procedure TCustomerRegistryTests.CreateAuditsAndCommits;
var
  Input: TCustomerInput;
  Saved: TCustomerDto;
begin
  Input := Default(TCustomerInput);
  Input.Name := 'Maria';
  Input.Active := True;
  Saved := FService.CreateCustomer(Caller, Company, Input);
  Assert.AreEqual(Company, Saved.CompanyId);
  Assert.AreEqual(1, Saved.Version);
  Assert.AreEqual(1, FCustomers.Added);
  Assert.AreEqual('customers.create', FAccess.Audited);
  Assert.AreEqual(1, FWork.Commits);
end;

procedure TCustomerRegistryTests.UpdateWithStaleVersionRollsBack;
var
  Stored: TCustomer;
begin
  Stored := FCustomers.New;
  Stored.RestoreState('22222222-2222-2222-2222-222222222222', Company, True, 3, '', '');
  Assert.WillRaise(
    procedure
    begin
      FService.UpdateCustomer(Caller, Company, '22222222-2222-2222-2222-222222222222', Default(TCustomerInput), 2);
    end, EVersionConflict);
  Assert.AreEqual(1, FWork.Rollbacks);
  Assert.AreEqual(0, FWork.Commits);
end;

procedure TCustomerRegistryTests.AddressOfUnknownCustomerIsRefused;
var
  Input: TCustomerAddressInput;
begin
  Input := Default(TCustomerAddressInput);
  Input.CustomerId := '33333333-3333-3333-3333-333333333333';
  Input.Street := 'Rua A';
  Input.City := 'Natal';
  Input.State := 'RN';
  Assert.WillRaiseWithMessage(
    procedure
    begin
      FService.CreateAddress(Caller, Company, Input);
    end, EDomainValidation, 'invalid_reference:customer_id');
  Assert.AreEqual(0, FAddresses.Added);
  Assert.AreEqual(1, FWork.Rollbacks);
end;

initialization
  TDUnitX.RegisterTestFixture(TCustomerRegistryTests);

end.
