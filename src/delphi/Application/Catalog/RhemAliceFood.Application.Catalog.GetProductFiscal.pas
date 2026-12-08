unit RhemAliceFood.Application.Catalog.GetProductFiscal;

// Caso de uso: leitura de dados fiscais do produto.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductFiscal,
  RhemAliceFood.Application.Catalog.ProductFiscalPorts;

type
  TGetProductFiscal = class(TProductFiscalUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TProductFiscal;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetProductFiscal.Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TProductFiscal;
var
  Found: TProductFiscal;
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
