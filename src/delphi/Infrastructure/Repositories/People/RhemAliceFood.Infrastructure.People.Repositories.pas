unit RhemAliceFood.Infrastructure.People.Repositories;

// Persistência dos cadastros do contexto Pessoas com o Trysil, pelo repositório genérico.
// Linhas mapeadas (rowid = chave técnica do ORM, gerador seq_<tabela>, migração 033); texto
// opcional vazio é gravado como NULL. Sem commit: a transação é do serviço de aplicação.

interface

uses
  Trysil.Types, Trysil.Attributes,
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.People.Customer, RhemAliceFood.Domain.People.Supplier,
  RhemAliceFood.Domain.People.StaffRole,
  RhemAliceFood.Domain.People.Repositories, RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  [TTable('customers')]
  [TSequence('seq_customers')]
  TCustomerRow = class(TScopedRow)
  public
    [TColumn('name')]
    Name: String;
    [TColumn('phone')]
    Phone: TTNullable<String>;
    [TColumn('phone2')]
    Phone2: TTNullable<String>;
    [TColumn('document')]
    Document: TTNullable<String>;
    [TColumn('email')]
    Email: TTNullable<String>;
    [TColumn('note')]
    Note: TTNullable<String>;
    [TColumn('credit_limit_cents')]
    CreditLimitCents: Int64;
  end;

  [TTable('customer_addresses')]
  [TSequence('seq_customer_addresses')]
  TCustomerAddressRow = class(TScopedRow)
  public
    [TColumn('customer_id')]
    CustomerId: String;
    [TColumn('zip_code')]
    ZipCode: TTNullable<String>;
    [TColumn('street')]
    Street: String;
    [TColumn('number')]
    Number: TTNullable<String>;
    [TColumn('complement')]
    Complement: TTNullable<String>;
    [TColumn('district')]
    District: TTNullable<String>;
    [TColumn('city')]
    City: String;
    [TColumn('state')]
    State: String;
    [TColumn('reference')]
    Reference: TTNullable<String>;
    [TColumn('is_primary')]
    IsPrimary: Integer;
  end;

  [TTable('suppliers')]
  [TSequence('seq_suppliers')]
  TSupplierRow = class(TScopedRow)
  public
    [TColumn('name')]
    Name: String;
    [TColumn('document')]
    Document: TTNullable<String>;
    [TColumn('email')]
    Email: TTNullable<String>;
    [TColumn('phone')]
    Phone: TTNullable<String>;
    [TColumn('contact_name')]
    ContactName: TTNullable<String>;
    [TColumn('notes')]
    Notes: TTNullable<String>;
    [TColumn('zip_code')]
    ZipCode: TTNullable<String>;
    [TColumn('street')]
    Street: TTNullable<String>;
    [TColumn('number')]
    Number: TTNullable<String>;
    [TColumn('complement')]
    Complement: TTNullable<String>;
    [TColumn('district')]
    District: TTNullable<String>;
    [TColumn('city')]
    City: TTNullable<String>;
    [TColumn('state')]
    State: TTNullable<String>;
  end;

  [TTable('staff_roles')]
  [TSequence('seq_staff_roles')]
  TStaffRoleRow = class(TScopedRow)
  public
    [TColumn('code')]
    Code: String;
    [TColumn('name')]
    Name: String;
    [TColumn('commissioned')]
    Commissioned: Integer;
    [TColumn('commission_bps')]
    CommissionBps: Integer;
  end;

  [TTable('staff_assignments')]
  [TSequence('seq_staff_assignments')]
  TStaffAssignmentRow = class(TScopedRow)
  public
    [TColumn('user_id')]
    UserId: String;
    [TColumn('staff_role_id')]
    StaffRoleId: String;
  end;

  TStaffAssignmentRepository = class(TRecordRepository<TStaffAssignmentRow, TStaffAssignmentData, TStaffAssignment>,
    IScopedRepository<TStaffAssignment>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

  TStaffRoleRepository = class(TRecordRepository<TStaffRoleRow, TStaffRoleData, TStaffRole>,
    IScopedRepository<TStaffRole>)
  strict protected
    function ListSpec: TListSpec; override;
  end;

  TCustomerRepository = class(TEntityRepository<TCustomerRow, TCustomer>, ICustomerRepository)
  strict protected
    function ListSpec: TListSpec; override;
    procedure LoadFields(const ARow: TCustomerRow; const AEntity: TCustomer); override;
    procedure StoreFields(const AEntity: TCustomer; const ARow: TCustomerRow); override;
  end;

  TCustomerAddressRepository = class(TEntityRepository<TCustomerAddressRow, TCustomerAddress>,
    ICustomerAddressRepository)
  strict protected
    function ListSpec: TListSpec; override;
    procedure LoadFields(const ARow: TCustomerAddressRow; const AEntity: TCustomerAddress); override;
    procedure StoreFields(const AEntity: TCustomerAddress; const ARow: TCustomerAddressRow); override;
  end;

  TSupplierRepository = class(TEntityRepository<TSupplierRow, TSupplier>, ISupplierRepository)
  strict protected
    function ListSpec: TListSpec; override;
    procedure LoadFields(const ARow: TSupplierRow; const AEntity: TSupplier); override;
    procedure StoreFields(const AEntity: TSupplier; const ARow: TSupplierRow); override;
  end;

implementation

{ TCustomerRepository }

function TCustomerRepository.ListSpec: TListSpec;
begin
  Result.ScopeColumn := 'company_id';
  Result.SearchColumns := ['name', 'phone', 'phone2', 'document'];
  Result.SortColumns := ['name', 'phone', 'phone2', 'document', 'email', 'note', 'credit_limit_cents'];
  Result.NumericColumns := ['credit_limit_cents'];
  Result.FilterColumns := ['document'];
  Result.DefaultOrder := 'name';
end;

procedure TCustomerRepository.LoadFields(const ARow: TCustomerRow; const AEntity: TCustomer);
var
  Data: TCustomerData;
begin
  Data.Name := ARow.Name;
  Data.Phone := ARow.Phone.GetValueOrDefault;
  Data.Phone2 := ARow.Phone2.GetValueOrDefault;
  Data.Document := ARow.Document.GetValueOrDefault;
  Data.Email := ARow.Email.GetValueOrDefault;
  Data.Note := ARow.Note.GetValueOrDefault;
  Data.CreditLimitCents := ARow.CreditLimitCents;
  AEntity.Restore(Data);
end;

procedure TCustomerRepository.StoreFields(const AEntity: TCustomer; const ARow: TCustomerRow);
begin
  ARow.Name := AEntity.Data.Name;
  ARow.Phone := NullIfEmpty(AEntity.Data.Phone);
  ARow.Phone2 := NullIfEmpty(AEntity.Data.Phone2);
  ARow.Document := NullIfEmpty(AEntity.Data.Document);
  ARow.Email := NullIfEmpty(AEntity.Data.Email);
  ARow.Note := NullIfEmpty(AEntity.Data.Note);
  ARow.CreditLimitCents := AEntity.Data.CreditLimitCents;
end;

{ TCustomerAddressRepository }

function TCustomerAddressRepository.ListSpec: TListSpec;
begin
  Result.ScopeColumn := 'company_id';
  Result.SearchColumns := ['street'];
  Result.SortColumns := ['customer_id', 'zip_code', 'street', 'number', 'complement', 'district', 'city', 'state',
    'reference', 'is_primary'];
  Result.NumericColumns := ['is_primary'];
  Result.FilterColumns := ['customer_id'];
  Result.DefaultOrder := 'customer_id, is_primary DESC, street';
end;

procedure TCustomerAddressRepository.LoadFields(const ARow: TCustomerAddressRow; const AEntity: TCustomerAddress);
var
  Data: TCustomerAddressData;
begin
  Data.CustomerId := ARow.CustomerId;
  Data.ZipCode := ARow.ZipCode.GetValueOrDefault;
  Data.Street := ARow.Street;
  Data.Number := ARow.Number.GetValueOrDefault;
  Data.Complement := ARow.Complement.GetValueOrDefault;
  Data.District := ARow.District.GetValueOrDefault;
  Data.City := ARow.City;
  Data.State := ARow.State;
  Data.Reference := ARow.Reference.GetValueOrDefault;
  Data.IsPrimary := ARow.IsPrimary = 1;
  AEntity.Restore(Data);
end;

procedure TCustomerAddressRepository.StoreFields(const AEntity: TCustomerAddress; const ARow: TCustomerAddressRow);
begin
  ARow.CustomerId := AEntity.Data.CustomerId;
  ARow.ZipCode := NullIfEmpty(AEntity.Data.ZipCode);
  ARow.Street := AEntity.Data.Street;
  ARow.Number := NullIfEmpty(AEntity.Data.Number);
  ARow.Complement := NullIfEmpty(AEntity.Data.Complement);
  ARow.District := NullIfEmpty(AEntity.Data.District);
  ARow.City := AEntity.Data.City;
  ARow.State := AEntity.Data.State;
  ARow.Reference := NullIfEmpty(AEntity.Data.Reference);
  ARow.IsPrimary := Ord(AEntity.Data.IsPrimary);
end;

{ TStaffRoleRepository }

function TStaffRoleRepository.ListSpec: TListSpec;
begin
  Result := Default(TListSpec);
  Result.ScopeColumn := 'company_id';
  Result.SearchColumns := ['name', 'code'];
  Result.SortColumns := ['code', 'name', 'commissioned', 'commission_bps'];
  Result.NumericColumns := ['commission_bps'];
  Result.FilterColumns := ['commissioned'];
  Result.DefaultOrder := 'name';
end;

{ TStaffAssignmentRepository }

function TStaffAssignmentRepository.ListSpec: TListSpec;
begin
  Result := Default(TListSpec);
  Result.ScopeColumn := 'company_id';
  Result.SearchColumns := [];
  Result.SortColumns := ['user_id', 'staff_role_id'];
  Result.NumericColumns := [];
  Result.FilterColumns := ['user_id', 'staff_role_id'];
  Result.DefaultOrder := 'user_id';
end;

function TStaffAssignmentRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('staff_role_id', 'staff_roles')];
end;

{ TSupplierRepository }

function TSupplierRepository.ListSpec: TListSpec;
begin
  Result.ScopeColumn := 'company_id';
  Result.SearchColumns := ['name', 'document', 'email'];
  Result.SortColumns := ['name', 'document', 'email', 'phone', 'contact_name', 'notes',
    'zip_code', 'street', 'number', 'complement', 'district', 'city', 'state'];
  Result.NumericColumns := [];
  Result.FilterColumns := ['document'];
  Result.DefaultOrder := 'name';
end;

procedure TSupplierRepository.LoadFields(const ARow: TSupplierRow; const AEntity: TSupplier);
var
  Data: TSupplierData;
begin
  Data.Name := ARow.Name;
  Data.Document := ARow.Document.GetValueOrDefault;
  Data.Email := ARow.Email.GetValueOrDefault;
  Data.Phone := ARow.Phone.GetValueOrDefault;
  Data.ContactName := ARow.ContactName.GetValueOrDefault;
  Data.Notes := ARow.Notes.GetValueOrDefault;
  Data.ZipCode := ARow.ZipCode.GetValueOrDefault;
  Data.Street := ARow.Street.GetValueOrDefault;
  Data.Number := ARow.Number.GetValueOrDefault;
  Data.Complement := ARow.Complement.GetValueOrDefault;
  Data.District := ARow.District.GetValueOrDefault;
  Data.City := ARow.City.GetValueOrDefault;
  Data.State := ARow.State.GetValueOrDefault;
  AEntity.Restore(Data);
end;

procedure TSupplierRepository.StoreFields(const AEntity: TSupplier; const ARow: TSupplierRow);
begin
  ARow.Name := AEntity.Data.Name;
  ARow.Document := NullIfEmpty(AEntity.Data.Document);
  ARow.Email := NullIfEmpty(AEntity.Data.Email);
  ARow.Phone := NullIfEmpty(AEntity.Data.Phone);
  ARow.ContactName := NullIfEmpty(AEntity.Data.ContactName);
  ARow.Notes := NullIfEmpty(AEntity.Data.Notes);
  ARow.ZipCode := NullIfEmpty(AEntity.Data.ZipCode);
  ARow.Street := NullIfEmpty(AEntity.Data.Street);
  ARow.Number := NullIfEmpty(AEntity.Data.Number);
  ARow.Complement := NullIfEmpty(AEntity.Data.Complement);
  ARow.District := NullIfEmpty(AEntity.Data.District);
  ARow.City := NullIfEmpty(AEntity.Data.City);
  ARow.State := NullIfEmpty(AEntity.Data.State);
end;

end.
