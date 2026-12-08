unit RhemAliceFood.Application.Cash.UpdatePaymentMethod;

// Caso de uso: alteração de forma de pagamento com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Cash.PaymentMethod,
  RhemAliceFood.Application.Cash.PaymentMethodPorts;

type
  TUpdatePaymentMethod = class(TPaymentMethodUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const AInput: TPaymentMethod;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TPaymentMethod;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdatePaymentMethod.Execute(const AToken, ACompanyId, AId: string; const AInput: TPaymentMethod;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TPaymentMethod;
var
  Input, Previous, Saved: TPaymentMethod;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'payment_methods.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidatePaymentMethod(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('payment-methods.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
