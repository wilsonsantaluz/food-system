unit RhemAliceFood.Api.Catalog.ProductAvailabilityContracts;

// Formato de transporte de disponibilidade.

interface

uses
  System.JSON, RhemAliceFood.Domain.Catalog.ProductAvailability;

// ARequireActive: alteração (PUT).
function ParseProductAvailability(const ABody: TJSONObject; const ARequireActive: Boolean): TProductAvailability;
function ProductAvailabilityResponse(const AProductAvailability: TProductAvailability): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseProductAvailability(const ABody: TJSONObject; const ARequireActive: Boolean): TProductAvailability;
var
  Reader: TBodyReader;
begin
  Result := Default(TProductAvailability);
  Reader := TBodyReader.Create(ABody, ['product_id', 'available']);
  Result.Active := Reader.Active(ARequireActive);
  Result.ProductId := Reader.Reference('product_id', True);
  Result.Available := Reader.Flag('available', True, False);
end;

function ProductAvailabilityResponse(const AProductAvailability: TProductAvailability): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AProductAvailability.Id);
  Result.AddPair('company_id', AProductAvailability.CompanyId);
  Result.AddPair('establishment_id', AProductAvailability.EstablishmentId);
  AddText(Result, 'product_id', AProductAvailability.ProductId);
  AddFlag(Result, 'available', AProductAvailability.Available);
  AddStamp(Result, AProductAvailability.Active, AProductAvailability.Version, AProductAvailability.CreatedAt, AProductAvailability.UpdatedAt);
end;

end.
