unit RhemAliceFood.Domain.Financial.PaymentMethod;

// Forma de pagamento da empresa. A forma 01 (dinheiro) é a gaveta do caixa. Texto vazio = não
// informado.

interface

uses
  RhemAliceFood.Domain.Core.Entity;

type
  TPaymentMethodData = record
    Code, Description, FiscalCode: string;
    RequiresReference, AllowsChange, OnAccount: Boolean;
    Position: Integer;
  end;

  TPaymentMethod = class(TRecordEntity<TPaymentMethodData>)
  strict protected
    procedure Validate(const AData: TPaymentMethodData); override;
  end;

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure TPaymentMethod.Validate(const AData: TPaymentMethodData);
begin
  CheckCode(AData.Code, 'code', True, 10);
  CheckText(AData.Description, 'description', True, 60);
  CheckChoice(AData.FiscalCode, 'fiscal_code', True, ['01', '02', '03', '04', '05', '10', '11', '12',
    '13', '15', '16', '17', '18', '19', '20', '21', '22', '90', '99']);
  CheckRange(AData.Position, 'position', 0, 9999);
  // Fiado não recebe em dinheiro, então não gera troco.
  if AData.OnAccount and AData.AllowsChange then
    InvalidField('allows_change');
end;

end.
