unit RhemAliceFood.Api.Production.SectorCategoryContracts;

// Formato de transporte de categoria do setor.

interface

uses
  System.JSON, RhemAliceFood.Domain.Production.SectorCategory;

// ARequireActive: alteração (PUT).
function ParseSectorCategory(const ABody: TJSONObject; const ARequireActive: Boolean): TSectorCategory;
function SectorCategoryResponse(const ASectorCategory: TSectorCategory): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseSectorCategory(const ABody: TJSONObject; const ARequireActive: Boolean): TSectorCategory;
var
  Reader: TBodyReader;
begin
  Result := Default(TSectorCategory);
  Reader := TBodyReader.Create(ABody, ['category_id', 'production_sector_id']);
  Result.Active := Reader.Active(ARequireActive);
  Result.CategoryId := Reader.Reference('category_id', True);
  Result.ProductionSectorId := Reader.Reference('production_sector_id', True);
end;

function SectorCategoryResponse(const ASectorCategory: TSectorCategory): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ASectorCategory.Id);
  Result.AddPair('company_id', ASectorCategory.CompanyId);
  Result.AddPair('establishment_id', ASectorCategory.EstablishmentId);
  AddText(Result, 'category_id', ASectorCategory.CategoryId);
  AddText(Result, 'production_sector_id', ASectorCategory.ProductionSectorId);
  AddStamp(Result, ASectorCategory.Active, ASectorCategory.Version, ASectorCategory.CreatedAt, ASectorCategory.UpdatedAt);
end;

end.
