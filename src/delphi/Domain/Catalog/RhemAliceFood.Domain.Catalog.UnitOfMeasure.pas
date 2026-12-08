unit RhemAliceFood.Domain.Catalog.UnitOfMeasure;

// Unidade de medida. Texto vazio = não informado.

interface

type
  TUnitOfMeasure = record
    Id, CompanyId, Code, Description: string;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateUnitOfMeasure(const AUnitOfMeasure: TUnitOfMeasure);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateUnitOfMeasure(const AUnitOfMeasure: TUnitOfMeasure);
begin
  CheckCode(AUnitOfMeasure.Code, 'code', True, 10);
  CheckText(AUnitOfMeasure.Description, 'description', True, 60);
end;

end.
