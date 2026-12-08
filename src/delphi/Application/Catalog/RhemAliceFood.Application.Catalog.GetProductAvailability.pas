unit RhemAliceFood.Application.Catalog.GetProductAvailability;

// Caso de uso: leitura de disponibilidade.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductAvailability,
  RhemAliceFood.Application.Catalog.ProductAvailabilityPorts;

type
  TGetProductAvailability = class(TProductAvailabilityUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TProductAvailability;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetProductAvailability.Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TProductAvailability;
var
  Found: TProductAvailability;
begin
  RunEstablishment(AToken, AEstablishmentId, 'availability.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      // ID de outra empresa/filial responde como inexistente.
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
