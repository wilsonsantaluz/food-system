unit RhemAliceFood.Application.Production.GetSectorCategory;

// Caso de uso: leitura de categoria do setor.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Production.SectorCategory,
  RhemAliceFood.Application.Production.SectorCategoryPorts;

type
  TGetSectorCategory = class(TSectorCategoryUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TSectorCategory;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetSectorCategory.Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TSectorCategory;
var
  Found: TSectorCategory;
begin
  RunEstablishment(AToken, AEstablishmentId, 'production_sectors.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      // ID de outra empresa/filial responde como inexistente.
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
