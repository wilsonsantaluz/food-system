unit RhemAliceFood.Domain.Catalog.Menu;

// Cardápio. Texto vazio = não informado.

interface

type
  TMenu = record
    Id, CompanyId, EstablishmentId, Name, Channel: string;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateMenu(const AMenu: TMenu);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateMenu(const AMenu: TMenu);
begin
  CheckText(AMenu.Name, 'name', True, 80);
  CheckChoice(AMenu.Channel, 'channel', True, ['salon', 'delivery']);
end;

end.
