unit RhemAliceFood.Domain.Production.SectorCategory;

// Categoria do setor. Texto vazio = não informado.

interface

type
  TSectorCategory = record
    Id, CompanyId, EstablishmentId, CategoryId, ProductionSectorId: string;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateSectorCategory(const ASectorCategory: TSectorCategory);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateSectorCategory(const ASectorCategory: TSectorCategory);
begin
  CheckReference(ASectorCategory.CategoryId, 'category_id', True);
  CheckReference(ASectorCategory.ProductionSectorId, 'production_sector_id', True);
end;

end.
