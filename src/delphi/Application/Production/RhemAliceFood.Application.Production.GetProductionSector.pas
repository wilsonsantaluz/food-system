unit RhemAliceFood.Application.Production.GetProductionSector;

// Caso de uso: leitura de setor de produção.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Production.ProductionSector,
  RhemAliceFood.Application.Production.ProductionSectorPorts;

type
  TGetProductionSector = class(TProductionSectorUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TProductionSector;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetProductionSector.Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TProductionSector;
var
  Found: TProductionSector;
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
