unit RhemAliceFood.Application.Catalog.GetCategory;

// Caso de uso: leitura de categoria.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Category,
  RhemAliceFood.Application.Catalog.CategoryPorts;

type
  TGetCategory = class(TCategoryUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TCategory;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetCategory.Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TCategory;
var
  Found: TCategory;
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
