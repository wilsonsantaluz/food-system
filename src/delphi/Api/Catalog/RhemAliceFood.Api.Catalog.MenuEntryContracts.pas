unit RhemAliceFood.Api.Catalog.MenuEntryContracts;

// Formato de transporte de item de cardápio.

interface

uses
  System.JSON, RhemAliceFood.Domain.Catalog.MenuEntry;

// ARequireActive: alteração (PUT).
function ParseMenuEntry(const ABody: TJSONObject; const ARequireActive: Boolean): TMenuEntry;
function MenuEntryResponse(const AMenuEntry: TMenuEntry): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseMenuEntry(const ABody: TJSONObject; const ARequireActive: Boolean): TMenuEntry;
var
  Reader: TBodyReader;
begin
  Result := Default(TMenuEntry);
  Reader := TBodyReader.Create(ABody, ['menu_id', 'product_id', 'position', 'available']);
  Result.Active := Reader.Active(ARequireActive);
  Result.MenuId := Reader.Reference('menu_id', True);
  Result.ProductId := Reader.Reference('product_id', True);
  Result.Position := Reader.Number('position', False, 0);
  Result.Available := Reader.Flag('available', False, True);
end;

function MenuEntryResponse(const AMenuEntry: TMenuEntry): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AMenuEntry.Id);
  Result.AddPair('company_id', AMenuEntry.CompanyId);
  Result.AddPair('establishment_id', AMenuEntry.EstablishmentId);
  AddText(Result, 'menu_id', AMenuEntry.MenuId);
  AddText(Result, 'product_id', AMenuEntry.ProductId);
  AddNumber(Result, 'position', AMenuEntry.Position);
  AddFlag(Result, 'available', AMenuEntry.Available);
  AddStamp(Result, AMenuEntry.Active, AMenuEntry.Version, AMenuEntry.CreatedAt, AMenuEntry.UpdatedAt);
end;

end.
