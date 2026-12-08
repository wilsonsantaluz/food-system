unit RhemAliceFood.Application.Orders.GetDeliveryZone;

// Caso de uso: leitura de região de entrega.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Orders.DeliveryZone,
  RhemAliceFood.Application.Orders.DeliveryZonePorts;

type
  TGetDeliveryZone = class(TDeliveryZoneUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TDeliveryZone;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetDeliveryZone.Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TDeliveryZone;
var
  Found: TDeliveryZone;
begin
  RunEstablishment(AToken, AEstablishmentId, 'delivery_zones.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      // ID de outra empresa/filial responde como inexistente.
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
