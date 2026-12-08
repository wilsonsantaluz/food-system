unit RhemAliceFood.Domain.Catalog.Price;

// Preço. Texto vazio = não informado.

interface

type
  TPrice = record
    Id, CompanyId, EstablishmentId, ProductId, Channel, ValidFrom, ValidUntil: string;
    AmountCents: Int64;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidatePrice(const APrice: TPrice);

implementation

uses
  RhemAliceFood.Domain.Core.Validation, RhemAliceFood.Domain.Core.Exceptions;

procedure ValidatePrice(const APrice: TPrice);
begin
  CheckReference(APrice.ProductId, 'product_id', True);
  CheckChoice(APrice.Channel, 'channel', True, ['salon', 'delivery']);
  if APrice.ValidFrom = '' then
    raise EDomainValidation.Create('required_field:valid_from');
  CheckRange(APrice.AmountCents, 'amount_cents', 0, 99999999999);
  // Vigência semiaberta [início, fim).
  if (APrice.ValidUntil <> '') and (APrice.ValidUntil <= APrice.ValidFrom) then
    InvalidField('valid_until');
end;

end.
