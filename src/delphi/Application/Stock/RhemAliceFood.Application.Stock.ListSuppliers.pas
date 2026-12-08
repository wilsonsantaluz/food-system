unit RhemAliceFood.Application.Stock.ListSuppliers;

// Caso de uso: listagem de fornecedor.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.Supplier,
  RhemAliceFood.Application.Stock.SupplierPorts;

type
  TListSuppliers = class(TSupplierUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TSupplier>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListSuppliers.Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TSupplier>;
var
  Query: TListQuery;
  Found: TListResult<TSupplier>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['name', 'document', 'email', 'phone', 'contact_name', 'notes']);
  RunCompany(AToken, ACompanyId, 'suppliers.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, '', Query);
    end);
  Result := Found;
end;

end.
