unit RhemAliceFood.Domain.Catalog.Category;

// Categoria. Texto vazio = não informado.

interface

type
  TCategory = record
    Id, CompanyId, Name: string;
    Position: Integer;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateCategory(const ACategory: TCategory);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateCategory(const ACategory: TCategory);
begin
  CheckText(ACategory.Name, 'name', True, 80);
  CheckRange(ACategory.Position, 'position', 0, 9999);
end;

end.
