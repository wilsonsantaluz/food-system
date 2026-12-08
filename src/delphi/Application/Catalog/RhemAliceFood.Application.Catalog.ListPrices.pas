unit RhemAliceFood.Application.Catalog.ListPrices;

// Caso de uso: listagem de preço.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Price,
  RhemAliceFood.Application.Catalog.PricePorts;

type
  TListPrices = class(TPriceUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TPrice>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListPrices.Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TPrice>;
var
  Query: TListQuery;
  Found: TListResult<TPrice>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['product_id', 'channel', 'valid_from', 'valid_until', 'amount_cents']);
  RunEstablishment(AToken, AEstablishmentId, 'prices.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Query);
    end);
  Result := Found;
end;

end.
