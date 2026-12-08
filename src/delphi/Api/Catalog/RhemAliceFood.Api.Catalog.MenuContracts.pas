unit RhemAliceFood.Api.Catalog.MenuContracts;

// Formato de transporte de cardápio.

interface

uses
  System.JSON, RhemAliceFood.Domain.Catalog.Menu;

// ARequireActive: alteração (PUT).
function ParseMenu(const ABody: TJSONObject; const ARequireActive: Boolean): TMenu;
function MenuResponse(const AMenu: TMenu): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseMenu(const ABody: TJSONObject; const ARequireActive: Boolean): TMenu;
var
  Reader: TBodyReader;
begin
  Result := Default(TMenu);
  Reader := TBodyReader.Create(ABody, ['name', 'channel']);
  Result.Active := Reader.Active(ARequireActive);
  Result.Name := Reader.Text('name', True);
  Result.Channel := Reader.Choice('channel', True);
end;

function MenuResponse(const AMenu: TMenu): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AMenu.Id);
  Result.AddPair('company_id', AMenu.CompanyId);
  Result.AddPair('establishment_id', AMenu.EstablishmentId);
  AddText(Result, 'name', AMenu.Name);
  AddText(Result, 'channel', AMenu.Channel);
  AddStamp(Result, AMenu.Active, AMenu.Version, AMenu.CreatedAt, AMenu.UpdatedAt);
end;

end.
