unit RhemAliceFood.Application.Catalog.ListProductAvailabilities;

// Caso de uso: listagem de disponibilidade.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductAvailability,
  RhemAliceFood.Application.Catalog.ProductAvailabilityPorts;

type
  TListProductAvailabilities = class(TProductAvailabilityUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TProductAvailability>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListProductAvailabilities.Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TProductAvailability>;
var
  Query: TListQuery;
  Found: TListResult<TProductAvailability>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['product_id', 'available']);
  RunEstablishment(AToken, AEstablishmentId, 'availability.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Query);
    end);
  Result := Found;
end;

end.
