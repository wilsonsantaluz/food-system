unit RhemAliceFood.Domain.Cash.PaymentMethod;

// Forma de pagamento. Texto vazio = não informado.

interface

type
  TPaymentMethod = record
    Id, CompanyId, Code, Description, FiscalCode: string;
    RequiresReference: Boolean;
    AllowsChange: Boolean;
    OnAccount: Boolean;
    Position: Integer;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidatePaymentMethod(const APaymentMethod: TPaymentMethod);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidatePaymentMethod(const APaymentMethod: TPaymentMethod);
begin
  CheckCode(APaymentMethod.Code, 'code', True, 10);
  CheckText(APaymentMethod.Description, 'description', True, 60);
  CheckChoice(APaymentMethod.FiscalCode, 'fiscal_code', True, ['01', '02', '03', '04', '05', '10', '11', '12',
    '13', '15', '16', '17', '18', '19', '20', '21', '22', '90', '99']);
  CheckRange(APaymentMethod.Position, 'position', 0, 9999);
  // Fiado não recebe em dinheiro, então não gera troco.
  if APaymentMethod.OnAccount and APaymentMethod.AllowsChange then
    InvalidField('allows_change');
end;

end.
