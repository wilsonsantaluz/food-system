unit RhemAliceFood.Application.Services.Customers;

// Caso de uso: conta-corrente do cliente (fiado, Fase 3). O cadastro do cliente e dos endereços
// é declarativo (recursos customers e customer-addresses); aqui ficam o extrato e o recebimento.
// Mesmo padrão das comandas: transação curta → autenticação → escopo → autorização auditada →
// regra → repositório → auditoria → commit. A linha do cliente é travada (WITH LOCK) em todo
// lançamento, de modo que vendas e recebimentos simultâneos não furam o limite nem o saldo.
// O débito do fiado nasce no pagamento da comanda (TOrderService.Pay). O recebimento entra no
// caixa aberto de quem recebe, como movimento "payment" na forma usada, com o cliente apontado.

interface

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Services.Security, RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Application.Services.Orders, RhemAliceFood.Domain.Rules.Customers;

type
  TCustomerAccount = record
    Customer: TCustomerAccountInfo;
    Entries: TArray<TLedgerEntry>;   // mais recentes primeiro
  end;

  TReceiptRequest = record
    PaymentMethodId: string;
    AmountCents: Int64;
    Reference, Note, IdempotencyKey: string;
  end;

  ICustomerRepository = interface
    ['{3F7A2C90-5B1D-4E68-A2C4-8D9E1B0F6A37}']
    // Cliente da empresa com o saldo atual; False se não existir.
    function Find(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
    // Igual a Find, mas trava a linha do cliente até o fim da transação.
    function Lock(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
    function Entries(const ACustomerId: string; const ALimit: Integer): TArray<TLedgerEntry>;
    function HasKey(const ACustomerId, AIdempotencyKey: string): Boolean;
    function LockOpenCashSession(const AEstablishmentId, AUserId: string): string;
    function FindPaymentMethod(const ACompanyId, AId: string; out AMethod: TPaymentMethodInfo): Boolean;
    // Grava o movimento do caixa (recebimento na forma) e o crédito na conta-corrente.
    procedure InsertReceipt(const AEntry: TLedgerEntry; const AReference: string);
  end;

  TCustomerService = class
  private
    FWork: IUnitOfWork;
    FRepository: ICustomerRepository;
    FRecords: IRecordRepository;
    FAuthorizer: IAuthorizer;
    FSecurity: TSecurityService;
    procedure Fail(const E: Exception);
    function Load(const ACompanyId, AId: string; const ALimit: Integer): TCustomerAccount;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: ICustomerRepository;
      const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService);
    destructor Destroy; override;
    // Extrato: dados do cliente, limite, saldo, disponível e os últimos lançamentos.
    function Account(const AToken, ACompanyId, ACustomerId: string; const ALimit: Integer;
      const ARequestId, AOrigin: string): TCustomerAccount;
    function Receive(const AToken, AEstablishmentId, ACustomerId: string; const ARequest: TReceiptRequest;
      const ARequestId, AOrigin: string): TCustomerAccount;
  end;

  ICustomerServiceFactory = interface
    ['{9B4E1D73-2A6C-4F05-B8E3-71C0D5A9F248}']
    function CreateCustomerService: TCustomerService;
  end;

const
  DefaultLedgerLimit = 50;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Domain.Exceptions, RhemAliceFood.Domain.Rules.Resources;

constructor TCustomerService.Create(const AWork: IUnitOfWork; const ARepository: ICustomerRepository;
  const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
end;

destructor TCustomerService.Destroy;
begin
  FSecurity.Free;
  inherited;
end;

procedure TCustomerService.Fail(const E: Exception);
begin
  if not FWork.IsActive then
    Exit;
  if (E is EAccessForbidden) or (E is ESessionDenied) then
    FWork.Commit
  else
    FWork.Rollback;
end;

function TCustomerService.Load(const ACompanyId, AId: string; const ALimit: Integer): TCustomerAccount;
begin
  if not FRepository.Find(ACompanyId, AId, Result.Customer) then
    raise ERecordNotFound.Create('not_found');
  Result.Entries := FRepository.Entries(AId, ALimit);
end;

function TCustomerService.Account(const AToken, ACompanyId, ACustomerId: string; const ALimit: Integer;
  const ARequestId, AOrigin: string): TCustomerAccount;
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
begin
  if (ALimit < 1) or (ALimit > 200) then
    raise EDomainValidation.Create('invalid_filter');
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Scope.CompanyId := LowerCase(ACompanyId);
    Scope.EstablishmentId := '';
    if not IsCanonicalId(Scope.CompanyId) or not FRecords.CompanyExists(Scope.CompanyId) then
      raise ERecordNotFound.Create('scope_not_found');
    // Quem está vinculado a uma filial também consulta (o cliente é da empresa).
    FAuthorizer.Demand(Identity, 'customers.read', Scope, True, ARequestId, AOrigin);
    if not IsCanonicalId(LowerCase(ACustomerId)) then
      raise ERecordNotFound.Create('not_found');
    Result := Load(Scope.CompanyId, LowerCase(ACustomerId), ALimit);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TCustomerService.Receive(const AToken, AEstablishmentId, ACustomerId: string;
  const ARequest: TReceiptRequest; const ARequestId, AOrigin: string): TCustomerAccount;
var
  Identity: TSessionIdentity;
  Context: TAccessContext;
  Scope: TRecordScope;
  CompanyId: string;
  Customer: TCustomerAccountInfo;
  Method: TPaymentMethodInfo;
  Entry: TLedgerEntry;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Scope.EstablishmentId := LowerCase(AEstablishmentId);
    if not IsCanonicalId(Scope.EstablishmentId) or
      not FRecords.ResolveEstablishment(Scope.EstablishmentId, CompanyId) then
      raise ERecordNotFound.Create('not_found');
    Scope.CompanyId := CompanyId;
    // Receber o fiado é receber dinheiro: mesma permissão do pagamento de comanda.
    Context := FAuthorizer.Demand(Identity, 'payments.write', Scope, False, ARequestId, AOrigin);
    if not IsCanonicalId(LowerCase(ACustomerId)) or
      not FRepository.Lock(CompanyId, LowerCase(ACustomerId), Customer) then
      raise ERecordNotFound.Create('not_found');
    if (Length(ARequest.IdempotencyKey) < 8) or (Length(ARequest.IdempotencyKey) > 64) then
      raise EDomainValidation.Create('invalid_field:idempotency_key');
    // Reenvio do mesmo recebimento (falha de rede) devolve o extrato atual, sem duplicar.
    if FRepository.HasKey(Customer.Id, ARequest.IdempotencyKey) then
    begin
      Result := Load(CompanyId, Customer.Id, DefaultLedgerLimit);
      FWork.Commit;
      Exit;
    end;
    Entry := Default(TLedgerEntry);
    Entry.CashSessionId := FRepository.LockOpenCashSession(Scope.EstablishmentId, Identity.UserId);
    if Entry.CashSessionId = '' then
      raise EOrderConflict.Create('cash_not_open');
    if Length(ARequest.Reference) > 60 then
      raise EDomainValidation.Create('invalid_field:reference');
    if Length(ARequest.Note) > 140 then
      raise EDomainValidation.Create('invalid_field:note');
    if not IsCanonicalId(LowerCase(ARequest.PaymentMethodId)) or
      not FRepository.FindPaymentMethod(CompanyId, LowerCase(ARequest.PaymentMethodId), Method) then
      raise EDomainValidation.Create('invalid_reference:payment_method_id');
    if not Method.Active then
      raise EDomainValidation.Create('payment_method_inactive');
    // Quitar fiado com fiado não faz sentido; o recebimento precisa entrar no caixa.
    if Method.OnAccount then
      raise EDomainValidation.Create('invalid_field:payment_method_id');
    if Method.RequiresReference and (Trim(ARequest.Reference) = '') then
      raise EDomainValidation.Create('required_field:reference');
    try
      Entry.BalanceCents := TCustomerRules.Credit(Customer.BalanceCents, ARequest.AmountCents);
    except
      on E: ECustomerRule do
        raise EDomainValidation.Create(E.Message);
    end;
    Entry.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    Entry.CompanyId := CompanyId;
    Entry.CustomerId := Customer.Id;
    Entry.EstablishmentId := Scope.EstablishmentId;
    Entry.Kind := lkCredit;
    Entry.AmountCents := ARequest.AmountCents;
    Entry.PaymentMethodId := Method.Id;
    Entry.CashMovementId := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    Entry.IdempotencyKey := ARequest.IdempotencyKey;
    Entry.Note := Trim(ARequest.Note);
    Entry.CreatedBy := Identity.UserId;
    FRepository.InsertReceipt(Entry, Trim(ARequest.Reference));
    FRecords.Audit('customers.receipt', Customer.Id, Context);
    Result := Load(CompanyId, Customer.Id, DefaultLedgerLimit);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
