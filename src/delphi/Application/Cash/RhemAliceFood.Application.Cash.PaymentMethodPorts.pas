unit RhemAliceFood.Application.Cash.PaymentMethodPorts;

// Porta de persistência e base dos casos de uso de forma de pagamento.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Cash.PaymentMethod;

type
  IPaymentMethodRepository = interface
    ['{D048959A-FC03-5414-8A4F-29E858EF6241}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out APaymentMethod: TPaymentMethod): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TPaymentMethod>;
    procedure Insert(const APaymentMethod: TPaymentMethod);
    // False quando a versão esperada não é a atual.
    function Update(const APaymentMethod: TPaymentMethod; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

  TPaymentMethodUseCase = class(TScopedUseCase<IPaymentMethodRepository>)
  end;

  TPaymentMethodUseCaseClass = class of TPaymentMethodUseCase;

implementation

end.
