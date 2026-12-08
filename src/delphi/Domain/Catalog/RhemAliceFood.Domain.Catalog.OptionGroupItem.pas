unit RhemAliceFood.Domain.Catalog.OptionGroupItem;

// Opção. Texto vazio = não informado.

interface

type
  TOptionGroupItem = record
    Id, CompanyId, OptionGroupId, ProductId, Description: string;
    AdditionalCents: Int64;
    Included: Boolean;
    Position: Integer;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateOptionGroupItem(const AOptionGroupItem: TOptionGroupItem);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateOptionGroupItem(const AOptionGroupItem: TOptionGroupItem);
begin
  CheckReference(AOptionGroupItem.OptionGroupId, 'option_group_id', True);
  CheckReference(AOptionGroupItem.ProductId, 'product_id', False);
  CheckText(AOptionGroupItem.Description, 'description', True, 160);
  CheckRange(AOptionGroupItem.AdditionalCents, 'additional_cents', 0, 99999999999);
  CheckRange(AOptionGroupItem.Position, 'position', 0, 9999);
  if AOptionGroupItem.Included and (AOptionGroupItem.AdditionalCents <> 0) then
    InvalidField('additional_cents');
end;

end.
