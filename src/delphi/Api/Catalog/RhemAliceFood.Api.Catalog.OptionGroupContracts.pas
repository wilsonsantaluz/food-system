unit RhemAliceFood.Api.Catalog.OptionGroupContracts;

// Formato de transporte de pergunta.

interface

uses
  System.JSON, RhemAliceFood.Domain.Catalog.OptionGroup;

// ARequireActive: alteração (PUT).
function ParseOptionGroup(const ABody: TJSONObject; const ARequireActive: Boolean): TOptionGroup;
function OptionGroupResponse(const AOptionGroup: TOptionGroup): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseOptionGroup(const ABody: TJSONObject; const ARequireActive: Boolean): TOptionGroup;
var
  Reader: TBodyReader;
begin
  Result := Default(TOptionGroup);
  Reader := TBodyReader.Create(ABody, ['question', 'min_answers', 'max_answers', 'min_quantity',
    'max_quantity', 'pricing']);
  Result.Active := Reader.Active(ARequireActive);
  Result.Question := Reader.Text('question', True);
  Result.MinAnswers := Reader.Number('min_answers', False, 0);
  Result.MaxAnswers := Reader.Number('max_answers', True, 0);
  Result.MinQuantity := Reader.Number('min_quantity', False, 0);
  Result.MaxQuantity := Reader.Number('max_quantity', True, 0);
  Result.Pricing := Reader.Choice('pricing', True);
end;

function OptionGroupResponse(const AOptionGroup: TOptionGroup): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AOptionGroup.Id);
  Result.AddPair('company_id', AOptionGroup.CompanyId);
  AddText(Result, 'question', AOptionGroup.Question);
  AddNumber(Result, 'min_answers', AOptionGroup.MinAnswers);
  AddNumber(Result, 'max_answers', AOptionGroup.MaxAnswers);
  AddNumber(Result, 'min_quantity', AOptionGroup.MinQuantity);
  AddNumber(Result, 'max_quantity', AOptionGroup.MaxQuantity);
  AddText(Result, 'pricing', AOptionGroup.Pricing);
  AddStamp(Result, AOptionGroup.Active, AOptionGroup.Version, AOptionGroup.CreatedAt, AOptionGroup.UpdatedAt);
end;

end.
