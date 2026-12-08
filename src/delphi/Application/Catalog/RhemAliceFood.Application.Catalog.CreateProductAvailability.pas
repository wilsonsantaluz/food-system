unit RhemAliceFood.Application.Catalog.CreateProductAvailability;

// Caso de uso: inclusão de disponibilidade.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductAvailability,
  RhemAliceFood.Application.Catalog.ProductAvailabilityPorts;

type
  TCreateProductAvailability = class(TProductAvailabilityUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AInput: TProductAvailability;
      const ARequestId, AOrigin: string): TProductAvailability;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateProductAvailability.Execute(const AToken, AEstablishmentId: string; const AInput: TProductAvailability;
      const ARequestId, AOrigin: string): TProductAvailability;
var
  Input, Saved: TProductAvailability;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'availability.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateProductAvailability(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.EstablishmentId := AContext.Scope.EstablishmentId;
      Input.Version := 1;
      CheckReferences(Input, Default(TProductAvailability), True);
      FRepository.Insert(Input);
      Audit('product-availability.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
