unit RhemAliceFood.Api.Catalog.OptionGroupItemContracts;

// Formato de transporte de opção.

interface

uses
  System.JSON, RhemAliceFood.Domain.Catalog.OptionGroupItem;

// ARequireActive: alteração (PUT).
function ParseOptionGroupItem(const ABody: TJSONObject; const ARequireActive: Boolean): TOptionGroupItem;
function OptionGroupItemResponse(const AOptionGroupItem: TOptionGroupItem): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseOptionGroupItem(const ABody: TJSONObject; const ARequireActive: Boolean): TOptionGroupItem;
var
  Reader: TBodyReader;
begin
  Result := Default(TOptionGroupItem);
  Reader := TBodyReader.Create(ABody, ['option_group_id', 'product_id', 'description', 'additional_cents',
    'included', 'position']);
  Result.Active := Reader.Active(ARequireActive);
  Result.OptionGroupId := Reader.Reference('option_group_id', True);
  Result.ProductId := Reader.Reference('product_id', False);
  Result.Description := Reader.Text('description', True);
  Result.AdditionalCents := Reader.Number('additional_cents', False, 0);
  Result.Included := Reader.Flag('included', False, False);
  Result.Position := Reader.Number('position', False, 0);
end;

function OptionGroupItemResponse(const AOptionGroupItem: TOptionGroupItem): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AOptionGroupItem.Id);
  Result.AddPair('company_id', AOptionGroupItem.CompanyId);
  AddText(Result, 'option_group_id', AOptionGroupItem.OptionGroupId);
  AddText(Result, 'product_id', AOptionGroupItem.ProductId);
  AddText(Result, 'description', AOptionGroupItem.Description);
  AddNumber(Result, 'additional_cents', AOptionGroupItem.AdditionalCents);
  AddFlag(Result, 'included', AOptionGroupItem.Included);
  AddNumber(Result, 'position', AOptionGroupItem.Position);
  AddStamp(Result, AOptionGroupItem.Active, AOptionGroupItem.Version, AOptionGroupItem.CreatedAt, AOptionGroupItem.UpdatedAt);
end;

end.
