unit RhemAliceFood.Domain.Customers.Registry;

// Porta de persistência do cadastro de clientes e endereços, sempre no escopo da empresa.

interface

uses
  RhemAliceFood.Domain.Customers.Customer;

type
  TRegistryQuery = record
    Page, PageSize, Active: Integer; // Active -1: todos, 0: inativos, 1: ativos.
    // Filter: filtro exato (documento do cliente ou cliente do endereço).
    Search, Filter, SortField: string;
    SortDescending: Boolean;
  end;

  TCustomerList = record
    Items: TArray<TCustomer>;
    Total: Int64;
  end;

  TAddressList = record
    Items: TArray<TCustomerAddress>;
    Total: Int64;
  end;

  ICustomerRegistry = interface
    ['{8C1F4A27-3D90-4E5B-B6A8-2F7D0C94E1A5}']
    function FindCustomer(const ACompanyId, AId: string; out ACustomer: TCustomer): Boolean;
    function ListCustomers(const ACompanyId: string; const AQuery: TRegistryQuery): TCustomerList;
    procedure InsertCustomer(const ACustomer: TCustomer);
    // False quando a versão esperada não é a atual.
    function UpdateCustomer(const ACustomer: TCustomer; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function DeleteCustomer(const ACompanyId, AId: string): Boolean;
    function FindAddress(const ACompanyId, AId: string; out AAddress: TCustomerAddress): Boolean;
    function ListAddresses(const ACompanyId: string; const AQuery: TRegistryQuery): TAddressList;
    procedure InsertAddress(const AAddress: TCustomerAddress);
    function UpdateAddress(const AAddress: TCustomerAddress; const AExpectedVersion: Integer): Boolean;
    function DeleteAddress(const ACompanyId, AId: string): Boolean;
  end;

implementation

end.
