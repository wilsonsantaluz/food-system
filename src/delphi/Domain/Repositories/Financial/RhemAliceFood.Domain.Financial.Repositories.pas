unit RhemAliceFood.Domain.Financial.Repositories;

// Contratos de persistência do contexto Financeiro além do cadastro genérico (formas de
// pagamento usam IScopedRepository<TPaymentMethod>): caixa do operador (CX-01..04, SQL próprio
// com trava de linha).

interface

uses
  System.SysUtils, RhemAliceFood.Domain.Financial.CashRules;

type
  TCashMovement = record
    Id, Kind, Method, MethodCode, MethodDescription, Reason, OrderId, PaymentId, CreatedBy, CreatedAt: string;
    CustomerId: string;   // recebimento de fiado: "payment" sem comanda, com o cliente
    AmountCents: Int64;
    // Pedido do recebimento/troco (só leitura, para a tela do caixa): número, canal e mesa.
    OrderNumber: Integer;
    OrderChannel, TableIdentification: string;
  end;

  TCashSession = record
    Id, CompanyId, EstablishmentId, OperatorId, OperatorName, BusinessDate, Status, OpenedAt, OpeningNote: string;
    ClosedAt, ClosedBy, ClosingNote: string;
    OpeningCents, CountedCents, ExpectedCents, DifferenceCents: Int64;
    Version: Integer;
    Movements: TArray<TCashMovement>;
    Totals: TArray<TCashTotal>;
    function IsOpen: Boolean;
  end;

  // Conflitos de estado do caixa (já aberto, já fechado): 409.
  ECashConflict = class(Exception);

  ICashRepository = interface
    ['{5D2B7C41-9E3A-4F06-8B15-C7A04E9D2F68}']
    procedure Insert(const ASession: TCashSession);
    function FindOpen(const AEstablishmentId, AOperatorId: string; out AId: string): Boolean;
    // Trava a linha da sessão até o fim da transação; False se não existir na filial.
    function Lock(const AEstablishmentId, AId: string): Boolean;
    function Find(const AEstablishmentId, AId: string; out ASession: TCashSession): Boolean;
    function List(const AEstablishmentId, ABusinessDate: string): TArray<TCashSession>;
    procedure InsertMovement(const ASessionId: string; const AMovement: TCashMovement);
    procedure Touch(const ASessionId: string; const AVersion: Integer);
    procedure Close(const ASession: TCashSession);
    // Forma 01 (dinheiro) da empresa, a gaveta ('' se não houver).
    function CashMethodId(const ACompanyId: string): string;
    // A forma pertence à empresa (ativa ou não)?
    function MethodExists(const ACompanyId, AMethodId: string): Boolean;
    // Cobrança em maquininha deste caixa ainda sem desfecho.
    function HasPendingCard(const ASessionId: string): Boolean;
    // Código e descrição da forma (para o resumo do caixa aberto).
    procedure MethodLabel(const AMethodId: string; out ACode, ADescription: string);
  end;

implementation

function TCashSession.IsOpen: Boolean;
begin
  Result := Status = 'open';
end;

end.
