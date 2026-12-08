unit RhemAliceFood.Application.Catalog.ListProducts;

// Caso de uso: listagem de produto.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Product,
  RhemAliceFood.Application.Catalog.ProductPorts;

type
  TListProducts = class(TProductUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TProduct>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListProducts.Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TProduct>;
var
  Query: TListQuery;
  Found: TListResult<TProduct>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['code', 'description', 'category_id', 'unit_id', 'requires_preparation']);
  RunCompany(AToken, ACompanyId, 'catalog.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, '', Query);
    end);
  Result := Found;
end;

end.
