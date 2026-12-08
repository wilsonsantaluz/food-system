unit RhemAliceFood.Application.Cash.CreatePaymentMethod;

// Caso de uso: inclusão de forma de pagamento.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Cash.PaymentMethod,
  RhemAliceFood.Application.Cash.PaymentMethodPorts;

type
  TCreatePaymentMethod = class(TPaymentMethodUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AInput: TPaymentMethod;
      const ARequestId, AOrigin: string): TPaymentMethod;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreatePaymentMethod.Execute(const AToken, ACompanyId: string; const AInput: TPaymentMethod;
      const ARequestId, AOrigin: string): TPaymentMethod;
var
  Input, Saved: TPaymentMethod;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'payment_methods.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidatePaymentMethod(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.Version := 1;
      FRepository.Insert(Input);
      Audit('payment-methods.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
