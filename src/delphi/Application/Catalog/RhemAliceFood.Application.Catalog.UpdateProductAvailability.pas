unit RhemAliceFood.Application.Catalog.UpdateProductAvailability;

// Caso de uso: alteração de disponibilidade com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductAvailability,
  RhemAliceFood.Application.Catalog.ProductAvailabilityPorts;

type
  TUpdateProductAvailability = class(TProductAvailabilityUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AInput: TProductAvailability;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductAvailability;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateProductAvailability.Execute(const AToken, AEstablishmentId, AId: string; const AInput: TProductAvailability;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductAvailability;
var
  Input, Previous, Saved: TProductAvailability;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'availability.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateProductAvailability(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      Input.EstablishmentId := Previous.EstablishmentId;
      CheckReferences(Input, Previous, False);
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('product-availability.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
