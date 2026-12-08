unit RhemAliceFood.Api.Catalog.CategoryContracts;

// Formato de transporte de categoria.

interface

uses
  System.JSON, RhemAliceFood.Domain.Catalog.Category;

// ARequireActive: alteração (PUT).
function ParseCategory(const ABody: TJSONObject; const ARequireActive: Boolean): TCategory;
function CategoryResponse(const ACategory: TCategory): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseCategory(const ABody: TJSONObject; const ARequireActive: Boolean): TCategory;
var
  Reader: TBodyReader;
begin
  Result := Default(TCategory);
  Reader := TBodyReader.Create(ABody, ['name', 'position']);
  Result.Active := Reader.Active(ARequireActive);
  Result.Name := Reader.Text('name', True);
  Result.Position := Reader.Number('position', False, 0);
end;

function CategoryResponse(const ACategory: TCategory): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ACategory.Id);
  Result.AddPair('company_id', ACategory.CompanyId);
  AddText(Result, 'name', ACategory.Name);
  AddNumber(Result, 'position', ACategory.Position);
  AddStamp(Result, ACategory.Active, ACategory.Version, ACategory.CreatedAt, ACategory.UpdatedAt);
end;

end.
