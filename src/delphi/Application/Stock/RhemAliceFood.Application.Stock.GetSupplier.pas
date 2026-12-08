unit RhemAliceFood.Application.Stock.GetSupplier;

// Caso de uso: leitura de fornecedor.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.Supplier,
  RhemAliceFood.Application.Stock.SupplierPorts;

type
  TGetSupplier = class(TSupplierUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TSupplier;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetSupplier.Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TSupplier;
var
  Found: TSupplier;
begin
  RunCompany(AToken, ACompanyId, 'suppliers.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      // ID de outra empresa/filial responde como inexistente.
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
