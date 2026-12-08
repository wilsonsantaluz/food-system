unit RhemAliceFood.Domain.People.Repositories;

// Contratos de persistência do contexto Pessoas. Cadastros usam o repositório genérico
// (IScopedRepository<T>, escopo = empresa); a conta-corrente tem contrato próprio.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.People.Customer,
  RhemAliceFood.Domain.People.Supplier, RhemAliceFood.Domain.People.Account;

type
  ICustomerRepository = interface(IScopedRepository<TCustomer>)
    ['{8C1F4A27-3D90-4E5B-B6A8-2F7D0C94E1A5}']
  end;

  ICustomerAddressRepository = interface(IScopedRepository<TCustomerAddress>)
    ['{2D6B9E13-7A41-4C58-9F0E-B3C8A1D47E62}']
  end;

  ISupplierRepository = interface(IScopedRepository<TSupplier>)
    ['{A45ED30D-710C-5A65-A8BC-E8E477C119F2}']
  end;

  // Conta-corrente do cliente (fiado): saldo, extrato e recebimentos.
  ICustomerLedger = interface
    ['{3F7A2C90-5B1D-4E68-A2C4-8D9E1B0F6A37}']
    // Cliente da empresa com o saldo atual; False se não existir.
    function Find(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
    // Igual a Find, mas trava a linha do cliente até o fim da transação.
    function Lock(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
    // Clientes que podem comprar fiado (com limite) ou devem, por nome, com o saldo atual.
    function Balances(const ACompanyId: string): TArray<TCustomerAccountInfo>;
    function Entries(const ACustomerId: string; const ALimit: Integer): TArray<TLedgerEntry>;
    function HasKey(const ACustomerId, AIdempotencyKey: string): Boolean;
    // Grava o movimento do caixa (recebimento na forma) e o crédito na conta-corrente.
    procedure InsertReceipt(const AEntry: TLedgerEntry; const AReference: string);
  end;

implementation

end.
