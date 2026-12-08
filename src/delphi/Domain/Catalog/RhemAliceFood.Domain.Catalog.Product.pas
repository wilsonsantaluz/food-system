unit RhemAliceFood.Domain.Catalog.Product;

// Produto. Texto vazio = não informado.

interface

type
  TProduct = record
    Id, CompanyId, Code, Description, CategoryId, UnitId: string;
    RequiresPreparation: Boolean;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateProduct(const AProduct: TProduct);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateProduct(const AProduct: TProduct);
begin
  CheckCode(AProduct.Code, 'code', True, 30);
  CheckText(AProduct.Description, 'description', True, 160);
  CheckReference(AProduct.CategoryId, 'category_id', True);
  CheckReference(AProduct.UnitId, 'unit_id', True);
end;

end.
