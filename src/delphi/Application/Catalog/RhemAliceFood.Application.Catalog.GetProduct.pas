unit RhemAliceFood.Application.Catalog.GetProduct;

// Caso de uso: leitura de produto.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Product,
  RhemAliceFood.Application.Catalog.ProductPorts;

type
  TGetProduct = class(TProductUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TProduct;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetProduct.Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TProduct;
var
  Found: TProduct;
begin
  RunCompany(AToken, ACompanyId, 'catalog.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      // ID de outra empresa/filial responde como inexistente.
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
