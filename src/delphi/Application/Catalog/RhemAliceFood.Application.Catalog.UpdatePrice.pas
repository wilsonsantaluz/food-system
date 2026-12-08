unit RhemAliceFood.Application.Catalog.UpdatePrice;

// Caso de uso: alteração de preço com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Price,
  RhemAliceFood.Application.Catalog.PricePorts;

type
  TUpdatePrice = class(TPriceUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AInput: TPrice;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TPrice;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdatePrice.Execute(const AToken, AEstablishmentId, AId: string; const AInput: TPrice;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TPrice;
var
  Input, Previous, Saved: TPrice;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'prices.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidatePrice(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      Input.EstablishmentId := Previous.EstablishmentId;
      CheckReferences(Input, Previous, False);
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('prices.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
