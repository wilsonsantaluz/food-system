unit RhemAliceFood.Application.Orders.ListDeliveryZones;

// Caso de uso: listagem de região de entrega.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Orders.DeliveryZone,
  RhemAliceFood.Application.Orders.DeliveryZonePorts;

type
  TListDeliveryZones = class(TDeliveryZoneUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TDeliveryZone>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListDeliveryZones.Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TDeliveryZone>;
var
  Query: TListQuery;
  Found: TListResult<TDeliveryZone>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['description', 'fee_cents', 'estimated_minutes']);
  RunEstablishment(AToken, AEstablishmentId, 'delivery_zones.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Query);
    end);
  Result := Found;
end;

end.
