unit RhemAliceFood.Application.Stock.GetStockPolicy;

// Caso de uso: leitura de política de estoque.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockPolicy,
  RhemAliceFood.Application.Stock.StockPolicyPorts;

type
  TGetStockPolicy = class(TStockPolicyUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TStockPolicy;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetStockPolicy.Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TStockPolicy;
var
  Found: TStockPolicy;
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
