unit RhemAliceFood.Api.Catalog.ProductOptionGroupContracts;

// Formato de transporte de pergunta do produto.

interface

uses
  System.JSON, RhemAliceFood.Domain.Catalog.ProductOptionGroup;

// ARequireActive: alteração (PUT).
function ParseProductOptionGroup(const ABody: TJSONObject; const ARequireActive: Boolean): TProductOptionGroup;
function ProductOptionGroupResponse(const AProductOptionGroup: TProductOptionGroup): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseProductOptionGroup(const ABody: TJSONObject; const ARequireActive: Boolean): TProductOptionGroup;
var
  Reader: TBodyReader;
begin
  Result := Default(TProductOptionGroup);
  Reader := TBodyReader.Create(ABody, ['product_id', 'option_group_id', 'position']);
  Result.Active := Reader.Active(ARequireActive);
  Result.ProductId := Reader.Reference('product_id', True);
  Result.OptionGroupId := Reader.Reference('option_group_id', True);
  Result.Position := Reader.Number('position', False, 0);
end;

function ProductOptionGroupResponse(const AProductOptionGroup: TProductOptionGroup): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AProductOptionGroup.Id);
  Result.AddPair('company_id', AProductOptionGroup.CompanyId);
  AddText(Result, 'product_id', AProductOptionGroup.ProductId);
  AddText(Result, 'option_group_id', AProductOptionGroup.OptionGroupId);
  AddNumber(Result, 'position', AProductOptionGroup.Position);
  AddStamp(Result, AProductOptionGroup.Active, AProductOptionGroup.Version, AProductOptionGroup.CreatedAt, AProductOptionGroup.UpdatedAt);
end;

end.
