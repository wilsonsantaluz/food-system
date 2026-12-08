unit RhemAliceFood.Api.Catalog.PriceContracts;

// Formato de transporte de preço.

interface

uses
  System.JSON, RhemAliceFood.Domain.Catalog.Price;

// ARequireActive: alteração (PUT).
function ParsePrice(const ABody: TJSONObject; const ARequireActive: Boolean): TPrice;
function PriceResponse(const APrice: TPrice): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParsePrice(const ABody: TJSONObject; const ARequireActive: Boolean): TPrice;
var
  Reader: TBodyReader;
begin
  Result := Default(TPrice);
  Reader := TBodyReader.Create(ABody, ['product_id', 'channel', 'valid_from', 'valid_until', 'amount_cents']);
  Result.Active := Reader.Active(ARequireActive);
  Result.ProductId := Reader.Reference('product_id', True);
  Result.Channel := Reader.Choice('channel', True);
  Result.ValidFrom := Reader.Instant('valid_from', True);
  Result.ValidUntil := Reader.Instant('valid_until', False);
  Result.AmountCents := Reader.Number('amount_cents', True, 0);
end;

function PriceResponse(const APrice: TPrice): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', APrice.Id);
  Result.AddPair('company_id', APrice.CompanyId);
  Result.AddPair('establishment_id', APrice.EstablishmentId);
  AddText(Result, 'product_id', APrice.ProductId);
  AddText(Result, 'channel', APrice.Channel);
  AddText(Result, 'valid_from', APrice.ValidFrom);
  AddText(Result, 'valid_until', APrice.ValidUntil);
  AddNumber(Result, 'amount_cents', APrice.AmountCents);
  AddStamp(Result, APrice.Active, APrice.Version, APrice.CreatedAt, APrice.UpdatedAt);
end;

end.
