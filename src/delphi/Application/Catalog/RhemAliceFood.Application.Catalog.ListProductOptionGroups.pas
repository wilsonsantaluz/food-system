unit RhemAliceFood.Application.Catalog.ListProductOptionGroups;

// Caso de uso: listagem de pergunta do produto.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductOptionGroup,
  RhemAliceFood.Application.Catalog.ProductOptionGroupPorts;

type
  TListProductOptionGroups = class(TProductOptionGroupUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TProductOptionGroup>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListProductOptionGroups.Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TProductOptionGroup>;
var
  Query: TListQuery;
  Found: TListResult<TProductOptionGroup>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['product_id', 'option_group_id', 'position']);
  RunCompany(AToken, ACompanyId, 'catalog.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, '', Query);
    end);
  Result := Found;
end;

end.
