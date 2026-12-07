unit RhemAliceFood.Application.Customers.Types;

interface

uses
  RhemAliceFood.Domain.Customers.Account;

const
  DefaultLedgerLimit = 50;

type
  TCustomerAccount = record
    Customer: TCustomerAccountInfo;
    Entries: TArray<TLedgerEntry>;   // mais recentes primeiro
  end;

  TReceivePaymentInput = record
    PaymentMethodId: string;
    AmountCents: Int64;
    Reference, Note, IdempotencyKey: string;
  end;

implementation

end.
