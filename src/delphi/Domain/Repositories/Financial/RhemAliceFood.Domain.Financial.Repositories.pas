unit RhemAliceFood.Domain.Financial.Repositories;

// Contratos de persistência do contexto Financeiro além do cadastro genérico (formas de
// pagamento usam IScopedRepository<TPaymentMethod>): caixa do operador (CX-01..04, SQL próprio
// com trava de linha).

interface

uses
  System.SysUtils, RhemAliceFood.Domain.Financial.CashRules, RhemAliceFood.Domain.Financial.Payable,
  RhemAliceFood.Domain.Financial.Receivable,
  RhemAliceFood.Domain.Financial.Report,
  RhemAliceFood.Domain.Core.Listing;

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

  // Vazio = sem filtro. Status: open (inclui vencidos), overdue, paid, cancelled.
  TPayableFilter = record
    Status, DueFrom, DueUntil, CategoryId, SupplierId, Search, Today: string;
  end;

  IPayableRepository = interface
    ['{B0A7E3D4-26C1-4F59-9A82-5D13C7E60B94}']
    // Em ordem de vencimento, no máximo ALimit linhas.
    function List(const AEstablishmentId: string; const AFilter: TPayableFilter;
      const ALimit: Integer): TArray<TPayable>;
    function Find(const AEstablishmentId, AId: string; out APayable: TPayable): Boolean;
    // Trava o título até o fim da transação.
    function Lock(const AEstablishmentId, AId: string): Boolean;
    // Títulos já criados com a chave (reenvio do mesmo lançamento).
    function FindByKey(const AEstablishmentId, AKey: string): TArray<TPayable>;
    procedure Insert(const APayable: TPayable; const AKey, ACreatedBy: string);
    procedure Update(const APayable: TPayable);
    procedure Cancel(const APayable: TPayable; const ACancelledBy: string);
    function Payments(const APayableId: string): TArray<TPayablePayment>;
    procedure InsertPayment(const APayment: TPayablePayment);
    // Categoria de despesa e fornecedor da empresa.
    function CategoryState(const ACompanyId, AId: string): TReferenceState;
    function SupplierState(const ACompanyId, AId: string): TReferenceState;
    function FindMethod(const ACompanyId, AId: string; out AActive, AIsCash, AOnAccount: Boolean): Boolean;
  end;

  // Pagamento de venda que vai virar recebível.
  TCardSale = record
    PaymentId, PaymentMethodId, Description, SaleDate, Brand, Acquirer: string;
    AmountCents: Int64;
    Installments: Integer;
  end;

  // Vazio = sem filtro. Status: pending (inclui atrasados), late, received, cancelled.
  TReceivableFilter = record
    Status, DateFrom, DateUntil, PaymentMethodId, Search, Today: string;
  end;

  IReceivableRepository = interface
    ['{7C41D9A2-5E83-4B6F-A0D7-1F29C8B45E36}']
    function Rules(const ACompanyId: string): TArray<TCardFeeRuleData>;
    // Pagamentos confirmados ainda sem recebível.
    function NewSales(const AEstablishmentId: string; const ALimit: Integer): TArray<TCardSale>;
    procedure CancelRefunded(const AEstablishmentId: string);
    // Calculados sem regra e ainda não recebidos.
    function WithoutRule(const AEstablishmentId: string): TArray<TReceivable>;
    function SaleTotal(const APaymentId: string): Int64;
    procedure UpdateTerms(const AItem: TReceivable);
    function List(const AEstablishmentId: string; const AFilter: TReceivableFilter;
      const ALimit: Integer): TArray<TReceivable>;
    function Find(const AEstablishmentId, AId: string; out AItem: TReceivable): Boolean;
    function FindByKey(const AEstablishmentId, AKey: string; out AItem: TReceivable): Boolean;
    function Lock(const AEstablishmentId, AId: string): Boolean;
    procedure Insert(const AItem: TReceivable; const AKey, ACreatedBy: string);
    procedure SaveState(const AItem: TReceivable);
    procedure AddEvent(const AId, AReceivableId, AKind, ADate: string; const AAmountCents: Int64;
      const AReason, ACreatedBy: string);
    function IncomeCategoryState(const ACompanyId, AId: string): TReferenceState;
  end;

  IFinancialReportRepository = interface
    ['{E3A85C17-4B92-4D0E-8F6A-9D2174C5B038}']
    function Amounts(const AEstablishmentId: string; const AYear: Integer): TArray<TReportAmount>;
  end;

implementation

function TCashSession.IsOpen: Boolean;
begin
  Result := Status = 'open';
end;

end.
