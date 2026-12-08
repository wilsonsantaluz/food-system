unit RhemAliceFood.Domain.Catalog.MenuEntry;

// Item de cardápio. Texto vazio = não informado.

interface

type
  TMenuEntry = record
    Id, CompanyId, EstablishmentId, MenuId, ProductId: string;
    Position: Integer;
    Available: Boolean;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateMenuEntry(const AMenuEntry: TMenuEntry);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateMenuEntry(const AMenuEntry: TMenuEntry);
begin
  CheckReference(AMenuEntry.MenuId, 'menu_id', True);
  CheckReference(AMenuEntry.ProductId, 'product_id', True);
  CheckRange(AMenuEntry.Position, 'position', 0, 9999);
end;

end.
