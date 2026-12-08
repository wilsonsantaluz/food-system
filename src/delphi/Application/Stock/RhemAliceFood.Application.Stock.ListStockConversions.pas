unit RhemAliceFood.Application.Stock.ListStockConversions;

// Caso de uso: listagem de conversão de unidade.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockConversion,
  RhemAliceFood.Application.Stock.StockConversionPorts;

type
  TListStockConversions = class(TStockConversionUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TStockConversion>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListStockConversions.Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TStockConversion>;
var
  Query: TListQuery;
  Found: TListResult<TStockConversion>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['product_id', 'unit_id', 'factor_milli']);
  RunEstablishment(AToken, AEstablishmentId, 'stock.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Query);
    end);
  Result := Found;
end;

end.
