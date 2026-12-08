unit RhemAliceFood.Domain.Catalog.OptionGroup;

// Pergunta. Texto vazio = não informado.

interface

type
  TOptionGroup = record
    Id, CompanyId, Question, Pricing: string;
    MinAnswers: Integer;
    MaxAnswers: Integer;
    MinQuantity: Integer;
    MaxQuantity: Integer;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateOptionGroup(const AOptionGroup: TOptionGroup);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateOptionGroup(const AOptionGroup: TOptionGroup);
begin
  CheckText(AOptionGroup.Question, 'question', True, 160);
  CheckRange(AOptionGroup.MinAnswers, 'min_answers', 0, 100);
  CheckRange(AOptionGroup.MaxAnswers, 'max_answers', 1, 100);
  CheckRange(AOptionGroup.MinQuantity, 'min_quantity', 0, 9999);
  CheckRange(AOptionGroup.MaxQuantity, 'max_quantity', 1, 9999);
  CheckChoice(AOptionGroup.Pricing, 'pricing', True, ['additional', 'average']);
  if AOptionGroup.MinAnswers > AOptionGroup.MaxAnswers then
    InvalidField('max_answers');
  if AOptionGroup.MinQuantity > AOptionGroup.MaxQuantity then
    InvalidField('max_quantity');
end;

end.
