unit RhemAliceFood.Application.Catalog.ListProductFiscals;

// Caso de uso: listagem de dados fiscais do produto.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductFiscal,
  RhemAliceFood.Application.Catalog.ProductFiscalPorts;

type
  TListProductFiscals = class(TProductFiscalUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TProductFiscal>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListProductFiscals.Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TProductFiscal>;
var
  Query: TListQuery;
  Found: TListResult<TProductFiscal>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['product_id', 'tax_profile_id', 'ncm', 'cest', 'cfop', 'origin', 'icms_cst', 'pis_cst',
    'cofins_cst', 'ibs_cbs_cst', 'ibs_cbs_class', 'service_fee_exempt']);
  RunCompany(AToken, ACompanyId, 'catalog.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, '', Query);
    end);
  Result := Found;
end;

end.
