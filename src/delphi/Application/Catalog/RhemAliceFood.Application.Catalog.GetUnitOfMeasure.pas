unit RhemAliceFood.Application.Catalog.GetUnitOfMeasure;

// Caso de uso: leitura de unidade de medida.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.UnitOfMeasure,
  RhemAliceFood.Application.Catalog.UnitOfMeasurePorts;

type
  TGetUnitOfMeasure = class(TUnitOfMeasureUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TUnitOfMeasure;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetUnitOfMeasure.Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TUnitOfMeasure;
var
  Found: TUnitOfMeasure;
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
