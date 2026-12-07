unit RhemAliceFood.Domain.Customers.Repository;

// Porta de persistência da conta-corrente do cliente.

interface

uses
  RhemAliceFood.Domain.Customers.Account;

type
  ICustomerRepository = interface
    ['{3F7A2C90-5B1D-4E68-A2C4-8D9E1B0F6A37}']
    // Cliente da empresa com o saldo atual; False se não existir.
    function Find(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
    // Igual a Find, mas trava a linha do cliente até o fim da transação.
    function Lock(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
    function Entries(const ACustomerId: string; const ALimit: Integer): TArray<TLedgerEntry>;
    function HasKey(const ACustomerId, AIdempotencyKey: string): Boolean;
    // Grava o movimento do caixa (recebimento na forma) e o crédito na conta-corrente.
    procedure InsertReceipt(const AEntry: TLedgerEntry; const AReference: string);
  end;

implementation

end.
