unit RhemAliceFood.Domain.Catalog.ProductOptionGroup;

// Pergunta do produto. Texto vazio = não informado.

interface

type
  TProductOptionGroup = record
    Id, CompanyId, ProductId, OptionGroupId: string;
    Position: Integer;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateProductOptionGroup(const AProductOptionGroup: TProductOptionGroup);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateProductOptionGroup(const AProductOptionGroup: TProductOptionGroup);
begin
  CheckReference(AProductOptionGroup.ProductId, 'product_id', True);
  CheckReference(AProductOptionGroup.OptionGroupId, 'option_group_id', True);
  CheckRange(AProductOptionGroup.Position, 'position', 0, 9999);
end;

end.
