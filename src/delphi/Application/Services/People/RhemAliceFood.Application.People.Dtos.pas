unit RhemAliceFood.Application.People.Dtos;

// DTOs do contexto Pessoas: entradas (Input) e resultados (Dto). A API os serializa por RTTI
// (RhemAliceFood.Api.Core.Json): a ordem dos campos é a ordem das chaves no JSON.

interface

uses
  RhemAliceFood.Domain.People.Account;

const
  DefaultLedgerLimit = 50;

type
  TCustomerInput = record
    Name, Phone, Phone2, Document, Email, Note: string;
    CreditLimitCents: Int64;
    Active: Boolean;
  end;

  TCustomerDto = record
    Id, CompanyId, Name, Phone, Phone2, Document, Email, Note: string;
    CreditLimitCents: Int64;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

  TCustomerAddressInput = record
    CustomerId, ZipCode, Street, Number, Complement, District, City, State, Reference: string;
    IsPrimary, Active: Boolean;
  end;

  TCustomerAddressDto = record
    Id, CompanyId, CustomerId, ZipCode, Street, Number, Complement, District, City, State, Reference: string;
    IsPrimary, Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

  TSupplierInput = record
    Name, Document, Email, Phone, ContactName, Notes: string;
    ZipCode, Street, Number, Complement, District, City, State: string;
    Active: Boolean;
  end;

  TSupplierDto = record
    Id, CompanyId, Name, Document, Email, Phone, ContactName, Notes: string;
    ZipCode, Street, Number, Complement, District, City, State: string;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

  TLedgerEntryDto = record
    Id, Kind: string;
    AmountCents, BalanceCents: Int64;
    EstablishmentId, OrderId, PaymentId, PaymentMethodId, MethodCode, CashSessionId, Note, CreatedBy,
      CreatedAt: string;
  end;

  TCustomerAccountDto = record
    CustomerId, Name: string;
    Active: Boolean;
    CreditLimitCents, BalanceCents, AvailableCents: Int64;
    Entries: TArray<TLedgerEntryDto>;   // mais recentes primeiro
  end;

  TCustomerBalanceDto = record
    CustomerId, Name, Phone: string;
    Active: Boolean;
    CreditLimitCents, BalanceCents, AvailableCents: Int64;
  end;

  TCustomerBalancesDto = record
    TotalBalanceCents: Int64;
    Data: TArray<TCustomerBalanceDto>;
  end;

  TReceivePaymentInput = record
    PaymentMethodId: string;
    AmountCents: Int64;
    Reference, Note, IdempotencyKey: string;
  end;

implementation

end.
