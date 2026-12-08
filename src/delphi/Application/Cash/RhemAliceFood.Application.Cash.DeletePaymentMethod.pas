unit RhemAliceFood.Application.Cash.DeletePaymentMethod;

// Caso de uso: exclusão definitiva de forma de pagamento.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Cash.PaymentMethod,
  RhemAliceFood.Application.Cash.PaymentMethodPorts;

type
  TDeletePaymentMethod = class(TPaymentMethodUseCase)
  public
    procedure Execute(const AToken, ACompanyId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

procedure TDeletePaymentMethod.Execute(const AToken, ACompanyId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
begin
  RunCompany(AToken, ACompanyId, 'payment_methods.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Current: TPaymentMethod;
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Current) then
        raise ERecordNotFound.Create('not_found');
      if (AExpectedVersion > 0) and (AExpectedVersion <> Current.Version) then
        raise ERecordConflict.Create('version_conflict');
      if not FRepository.Delete(AContext.Scope.CompanyId, '', Current.Id) then
        raise ERecordNotFound.Create('not_found');
      Audit('payment-methods.delete', Current.Id, AContext);
    end);
end;

end.
