unit RhemAliceFood.Application.Cash.ListPaymentMethods;

// Caso de uso: listagem de forma de pagamento.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Cash.PaymentMethod,
  RhemAliceFood.Application.Cash.PaymentMethodPorts;

type
  TListPaymentMethods = class(TPaymentMethodUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TPaymentMethod>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListPaymentMethods.Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TPaymentMethod>;
var
  Query: TListQuery;
  Found: TListResult<TPaymentMethod>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['code', 'description', 'fiscal_code', 'requires_reference', 'allows_change',
    'on_account', 'position']);
  RunCompany(AToken, ACompanyId, 'payment_methods.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, '', Query);
    end);
  Result := Found;
end;

end.
