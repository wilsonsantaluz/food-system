unit RhemAliceFood.Application.Stock.GetStockConversion;

// Caso de uso: leitura de conversão de unidade.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockConversion,
  RhemAliceFood.Application.Stock.StockConversionPorts;

type
  TGetStockConversion = class(TStockConversionUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TStockConversion;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetStockConversion.Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TStockConversion;
var
  Found: TStockConversion;
begin
  RunEstablishment(AToken, AEstablishmentId, 'stock.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      // ID de outra empresa/filial responde como inexistente.
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
