unit RhemAliceFood.Domain.People.Supplier;

// Fornecedor da empresa (cadastro administrativo das compras). Texto vazio = não informado.
// Entidade do contexto de persistência da requisição: nunca liberar manualmente.

interface

uses
  RhemAliceFood.Domain.Core.Entity;

type
  TSupplierData = record
    Name, Document, Email, Phone, ContactName, Notes: string;
  end;

  TSupplier = class(TScopedEntity)
  strict private
    FData: TSupplierData;
  public
    procedure Define(const ACompanyId: string; const AData: TSupplierData; const AActive: Boolean);
    procedure Change(const AData: TSupplierData; const AActive: Boolean; const AExpectedVersion: Integer);
    procedure Restore(const AData: TSupplierData);
    property Data: TSupplierData read FData;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateSupplier(const AData: TSupplierData);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateSupplier(const AData: TSupplierData);
begin
  CheckText(AData.Name, 'name', True, 160);
  CheckDigits(AData.Document, 'document', False, 11, 14);
  CheckText(AData.Email, 'email', False, 120);
  CheckDigits(AData.Phone, 'phone', False, 8, 13);
  CheckText(AData.ContactName, 'contact_name', False, 160);
  CheckText(AData.Notes, 'notes', False, 250);
end;

procedure TSupplier.Define(const ACompanyId: string; const AData: TSupplierData; const AActive: Boolean);
begin
  ValidateSupplier(AData);
  Identify(ACompanyId, AActive);
  FData := AData;
end;

procedure TSupplier.Change(const AData: TSupplierData; const AActive: Boolean; const AExpectedVersion: Integer);
begin
  CheckVersion(AExpectedVersion);
  ValidateSupplier(AData);
  Revise(AActive, AExpectedVersion);
  FData := AData;
end;

procedure TSupplier.Restore(const AData: TSupplierData);
begin
  FData := AData;
end;

end.
