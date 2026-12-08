unit RhemAliceFood.Domain.Stock.Supplier;

// Fornecedor. Texto vazio = não informado.

interface

type
  TSupplier = record
    Id, CompanyId, Name, Document, Email, Phone, ContactName, Notes: string;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateSupplier(const ASupplier: TSupplier);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateSupplier(const ASupplier: TSupplier);
begin
  CheckText(ASupplier.Name, 'name', True, 160);
  CheckDigits(ASupplier.Document, 'document', False, 11, 14);
  CheckText(ASupplier.Email, 'email', False, 120);
  CheckDigits(ASupplier.Phone, 'phone', False, 8, 13);
  CheckText(ASupplier.ContactName, 'contact_name', False, 160);
  CheckText(ASupplier.Notes, 'notes', False, 250);
end;

end.
