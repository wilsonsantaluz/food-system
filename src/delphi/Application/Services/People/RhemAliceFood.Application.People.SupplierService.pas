unit RhemAliceFood.Application.People.SupplierService;

// Serviço de fornecedores, no escopo da empresa. Quem está vinculado a uma filial consulta;
// alterar exige acesso à empresa.

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.People.Supplier,
  RhemAliceFood.Domain.People.Repositories, RhemAliceFood.Application.People.Dtos;

type
  TSupplierService = class(TScopedService)
  strict private
    FSuppliers: ISupplierRepository;
    function Load(const ACompanyId, AId: string): TSupplier;
  public
    constructor Create(const AWork: IUnitOfWork; const ASuppliers: ISupplierRepository;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    function List(const ACaller: TCaller; const ACompanyId: string; const AQuery: TListQuery): TListResult<TSupplierDto>;
    function Get(const ACaller: TCaller; const ACompanyId, AId: string): TSupplierDto;
    function CreateSupplier(const ACaller: TCaller; const ACompanyId: string;
      const AInput: TSupplierInput): TSupplierDto;
    function UpdateSupplier(const ACaller: TCaller; const ACompanyId, AId: string; const AInput: TSupplierInput;
      const AExpectedVersion: Integer): TSupplierDto;
    procedure DeleteSupplier(const ACaller: TCaller; const ACompanyId, AId: string; const AExpectedVersion: Integer);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Application.People.Mappers;

const
  ReadPermission = 'suppliers.read';
  WritePermission = 'suppliers.write';

constructor TSupplierService.Create(const AWork: IUnitOfWork; const ASuppliers: ISupplierRepository;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FSuppliers := ASuppliers;
end;

destructor TSupplierService.Destroy;
begin
  FSuppliers := nil;
  inherited;
end;

function TSupplierService.Load(const ACompanyId, AId: string): TSupplier;
begin
  Result := FSuppliers.Find(ACompanyId, RecordId(AId));
  if Result = nil then
    raise ERecordNotFound.Create('not_found');
end;

function TSupplierService.List(const ACaller: TCaller; const ACompanyId: string;
  const AQuery: TListQuery): TListResult<TSupplierDto>;
var
  Found: TListResult<TSupplierDto>;
  Query: TListQuery;
begin
  Query := AQuery;
  CheckQuery(Query, ['name', 'document', 'email', 'phone', 'contact_name', 'notes',
    'zip_code', 'street', 'number', 'complement', 'district', 'city', 'state']);
  RunCompany(ACaller, ACompanyId, ReadPermission, True,
    procedure(AContext: TAccessContext)
    begin
      Found := TPeopleMapper.ToDto(FSuppliers.Page(AContext.Scope.CompanyId, Query));
    end);
  Result := Found;
end;

function TSupplierService.Get(const ACaller: TCaller; const ACompanyId, AId: string): TSupplierDto;
var
  Found: TSupplierDto;
begin
  RunCompany(ACaller, ACompanyId, ReadPermission, True,
    procedure(AContext: TAccessContext)
    begin
      Found := TPeopleMapper.ToDto(Load(AContext.Scope.CompanyId, AId));
    end);
  Result := Found;
end;

function TSupplierService.CreateSupplier(const ACaller: TCaller; const ACompanyId: string;
  const AInput: TSupplierInput): TSupplierDto;
var
  Saved: TSupplierDto;
  Input: TSupplierInput;
begin
  Input := AInput;
  RunCompany(ACaller, ACompanyId, WritePermission, False,
    procedure(AContext: TAccessContext)
    var
      Supplier: TSupplier;
    begin
      Supplier := FSuppliers.New;
      Supplier.Define(AContext.Scope.CompanyId, TPeopleMapper.SupplierData(Input), Input.Active);
      FSuppliers.Add(Supplier);
      Audit('suppliers.create', Supplier.Id, AContext);
      Saved := TPeopleMapper.ToDto(Supplier);
    end);
  Result := Saved;
end;

function TSupplierService.UpdateSupplier(const ACaller: TCaller; const ACompanyId, AId: string;
  const AInput: TSupplierInput; const AExpectedVersion: Integer): TSupplierDto;
var
  Saved: TSupplierDto;
  Input: TSupplierInput;
begin
  Input := AInput;
  RunCompany(ACaller, ACompanyId, WritePermission, False,
    procedure(AContext: TAccessContext)
    var
      Supplier: TSupplier;
    begin
      Supplier := Load(AContext.Scope.CompanyId, AId);
      Supplier.Change(TPeopleMapper.SupplierData(Input), Input.Active, AExpectedVersion);
      FSuppliers.Update(Supplier);
      Audit('suppliers.update', Supplier.Id, AContext);
      Saved := TPeopleMapper.ToDto(Supplier);
    end);
  Result := Saved;
end;

procedure TSupplierService.DeleteSupplier(const ACaller: TCaller; const ACompanyId, AId: string;
  const AExpectedVersion: Integer);
begin
  RunCompany(ACaller, ACompanyId, WritePermission, False,
    procedure(AContext: TAccessContext)
    var
      Supplier: TSupplier;
    begin
      Supplier := Load(AContext.Scope.CompanyId, AId);
      Supplier.CheckVersion(AExpectedVersion, True);
      FSuppliers.Remove(Supplier);
      Audit('suppliers.delete', Supplier.Id, AContext);
    end);
end;

end.
