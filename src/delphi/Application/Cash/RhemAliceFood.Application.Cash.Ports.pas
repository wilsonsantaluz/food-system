unit RhemAliceFood.Application.Cash.Ports;

// Caso de uso: caixa do operador (CX-01..04). Mesmo padrão das comandas: transação curta →
// autenticação → escopo → autorização auditada → regra → repositório → auditoria → commit.
// A sessão é travada (SELECT ... WITH LOCK) em toda alteração; o pagamento de comanda trava a
// mesma linha, de modo que nada entra num caixa que está sendo fechado. Quem opera o caixa
// (cash.operate) só mexe no próprio; mexer no caixa de outro operador ou consultar os caixas
// do dia exige cash.manage. Caixa aberto mostra o esperado em tempo real (FillOpenTotals); fechamento grava contado e diferença.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Cash.Rules;

type
  TCashMovement = record
    Id, Kind, Method, MethodCode, MethodDescription, Reason, OrderId, PaymentId, CreatedBy, CreatedAt: string;
    CustomerId: string;   // recebimento de fiado (Fase 3): "payment" sem comanda, com o cliente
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
    // Código e descrição da forma (para o resumo do caixa aberto).
    procedure MethodLabel(const AMethodId: string; out ACode, ADescription: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Orders.Ports;

function TCashSession.IsOpen: Boolean;
begin
  Result := Status = 'open';
end;

end.
