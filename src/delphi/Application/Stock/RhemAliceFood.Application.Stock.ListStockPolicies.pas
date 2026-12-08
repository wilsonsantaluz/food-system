unit RhemAliceFood.Application.Stock.ListStockPolicies;

// Caso de uso: listagem de política de estoque.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockPolicy,
  RhemAliceFood.Application.Stock.StockPolicyPorts;

type
  TListStockPolicies = class(TStockPolicyUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TStockPolicy>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListStockPolicies.Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TStockPolicy>;
var
  Query: TListQuery;
  Found: TListResult<TStockPolicy>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['product_id', 'mode', 'base_unit_id', 'minimum_milli', 'allow_negative']);
  RunEstablishment(AToken, AEstablishmentId, 'stock.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Query);
    end);
  Result := Found;
end;

end.
