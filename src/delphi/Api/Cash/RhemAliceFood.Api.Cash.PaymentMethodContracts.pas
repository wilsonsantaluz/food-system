unit RhemAliceFood.Api.Cash.PaymentMethodContracts;

// Formato de transporte de forma de pagamento.

interface

uses
  System.JSON, RhemAliceFood.Domain.Cash.PaymentMethod;

// ARequireActive: alteração (PUT).
function ParsePaymentMethod(const ABody: TJSONObject; const ARequireActive: Boolean): TPaymentMethod;
function PaymentMethodResponse(const APaymentMethod: TPaymentMethod): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParsePaymentMethod(const ABody: TJSONObject; const ARequireActive: Boolean): TPaymentMethod;
var
  Reader: TBodyReader;
begin
  Result := Default(TPaymentMethod);
  Reader := TBodyReader.Create(ABody, ['code', 'description', 'fiscal_code', 'requires_reference',
    'allows_change', 'on_account', 'position']);
  Result.Active := Reader.Active(ARequireActive);
  Result.Code := Reader.Text('code', True);
  Result.Description := Reader.Text('description', True);
  Result.FiscalCode := Reader.Choice('fiscal_code', True);
  Result.RequiresReference := Reader.Flag('requires_reference', False, False);
  Result.AllowsChange := Reader.Flag('allows_change', False, False);
  Result.OnAccount := Reader.Flag('on_account', False, False);
  Result.Position := Reader.Number('position', False, 0);
end;

function PaymentMethodResponse(const APaymentMethod: TPaymentMethod): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', APaymentMethod.Id);
  Result.AddPair('company_id', APaymentMethod.CompanyId);
  AddText(Result, 'code', APaymentMethod.Code);
  AddText(Result, 'description', APaymentMethod.Description);
  AddText(Result, 'fiscal_code', APaymentMethod.FiscalCode);
  AddFlag(Result, 'requires_reference', APaymentMethod.RequiresReference);
  AddFlag(Result, 'allows_change', APaymentMethod.AllowsChange);
  AddFlag(Result, 'on_account', APaymentMethod.OnAccount);
  AddNumber(Result, 'position', APaymentMethod.Position);
  AddStamp(Result, APaymentMethod.Active, APaymentMethod.Version, APaymentMethod.CreatedAt, APaymentMethod.UpdatedAt);
end;

end.
