unit RhemAliceFood.Api.Orders.DeliveryZoneContracts;

// Formato de transporte de região de entrega.

interface

uses
  System.JSON, RhemAliceFood.Domain.Orders.DeliveryZone;

// ARequireActive: alteração (PUT).
function ParseDeliveryZone(const ABody: TJSONObject; const ARequireActive: Boolean): TDeliveryZone;
function DeliveryZoneResponse(const ADeliveryZone: TDeliveryZone): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseDeliveryZone(const ABody: TJSONObject; const ARequireActive: Boolean): TDeliveryZone;
var
  Reader: TBodyReader;
begin
  Result := Default(TDeliveryZone);
  Reader := TBodyReader.Create(ABody, ['description', 'fee_cents', 'estimated_minutes']);
  Result.Active := Reader.Active(ARequireActive);
  Result.Description := Reader.Text('description', True);
  Result.FeeCents := Reader.Number('fee_cents', True, 0);
  Result.EstimatedMinutes := Reader.Number('estimated_minutes', False, 0);
end;

function DeliveryZoneResponse(const ADeliveryZone: TDeliveryZone): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ADeliveryZone.Id);
  Result.AddPair('company_id', ADeliveryZone.CompanyId);
  Result.AddPair('establishment_id', ADeliveryZone.EstablishmentId);
  AddText(Result, 'description', ADeliveryZone.Description);
  AddNumber(Result, 'fee_cents', ADeliveryZone.FeeCents);
  AddNumber(Result, 'estimated_minutes', ADeliveryZone.EstimatedMinutes);
  AddStamp(Result, ADeliveryZone.Active, ADeliveryZone.Version, ADeliveryZone.CreatedAt, ADeliveryZone.UpdatedAt);
end;

end.
