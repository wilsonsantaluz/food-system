unit RhemAliceFood.Application.Cash.GetPaymentMethod;

// Caso de uso: leitura de forma de pagamento.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Cash.PaymentMethod,
  RhemAliceFood.Application.Cash.PaymentMethodPorts;

type
  TGetPaymentMethod = class(TPaymentMethodUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TPaymentMethod;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetPaymentMethod.Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TPaymentMethod;
var
  Found: TPaymentMethod;
begin
  RunCompany(AToken, ACompanyId, 'payment_methods.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      // ID de outra empresa/filial responde como inexistente.
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
