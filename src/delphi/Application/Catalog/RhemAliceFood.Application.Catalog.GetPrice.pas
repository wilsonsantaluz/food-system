unit RhemAliceFood.Application.Catalog.GetPrice;

// Caso de uso: leitura de preço.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Price,
  RhemAliceFood.Application.Catalog.PricePorts;

type
  TGetPrice = class(TPriceUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TPrice;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetPrice.Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TPrice;
var
  Found: TPrice;
begin
  RunEstablishment(AToken, AEstablishmentId, 'prices.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      // ID de outra empresa/filial responde como inexistente.
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
