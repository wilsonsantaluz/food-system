unit RhemAliceFood.Domain.Financial.Category;

// Categoria de contas da empresa, em dois níveis. O grupo de DRE é definido na categoria
// principal e vale para as subcategorias (que o gravam vazio). Texto vazio = não informado.

interface

uses
  RhemAliceFood.Domain.Core.Entity;

type
  TFinancialCategoryData = record
    Name, ParentId, Kind, DreGroup: string;
    Position: Integer;
  end;

  TFinancialCategory = class(TRecordEntity<TFinancialCategoryData>)
  strict protected
    procedure Validate(const AData: TFinancialCategoryData); override;
  end;

implementation

uses
  RhemAliceFood.Domain.Core.Validation, RhemAliceFood.Domain.Core.Exceptions;

procedure TFinancialCategory.Validate(const AData: TFinancialCategoryData);
begin
  CheckText(AData.Name, 'name', True, 80);
  CheckReference(AData.ParentId, 'parent_id', False);
  CheckChoice(AData.Kind, 'kind', True, ['income', 'expense']);
  CheckChoice(AData.DreGroup, 'dre_group', False, ['operating', 'other', 'financial', 'tax', 'income_tax']);
  CheckRange(AData.Position, 'position', 0, 9999);
  if (AData.ParentId = '') and (AData.DreGroup = '') then
    raise EDomainValidation.Create('required_field:dre_group');
end;

end.
