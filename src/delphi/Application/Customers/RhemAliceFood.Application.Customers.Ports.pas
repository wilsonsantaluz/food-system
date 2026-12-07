unit RhemAliceFood.Application.Customers.Ports;

// O que a conta-corrente precisa de outras áreas. A composição liga os adaptadores.

interface

uses
  RhemAliceFood.Application.Core.Access;

type
  TReceiptMethod = record
    Id: string;
    Active, RequiresReference, OnAccount: Boolean;
  end;

  ICustomerScope = interface
    ['{B2E71F04-6C3A-4D98-A5F1-0E8C4B9D2A36}']
    function CompanyExists(const ACompanyId: string): Boolean;
    function ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
  end;

  ICustomerCashDesk = interface
    ['{4D8A1C6E-93F7-4B20-8C5D-72A0E6F1B9C3}']
    // Id do caixa aberto do usuário, travado até o fim da transação; vazio se não houver.
    function LockOpenSession(const AEstablishmentId, AUserId: string): string;
    function FindMethod(const ACompanyId, AId: string; out AMethod: TReceiptMethod): Boolean;
  end;

implementation

end.
