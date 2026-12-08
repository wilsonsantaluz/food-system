unit RhemAliceFood.Application.Customers.ReceiveCustomerPayment;

// Caso de uso: recebimento do fiado. Transação curta: autenticação, escopo, autorização auditada,
// regra, gravação, auditoria e commit. A linha do cliente é travada para que vendas e recebimentos
// simultâneos não furem o limite nem o saldo. O recebimento entra no caixa aberto de quem recebe.

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Customers.Types, RhemAliceFood.Application.Customers.Ports,
  RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Customers.Repository;

type
  TReceiveCustomerPayment = class
  private
    FWork: IUnitOfWork;
    FRepository: ICustomerRepository;
    FScope: ICustomerScope;
    FCashDesk: ICustomerCashDesk;
    FAuthorizer: IAuthorizer;
    FSessions: ISessionAuthenticator;
    function Account(const ACompanyId, AId: string): TCustomerAccount;
    function ValidMethod(const ACompanyId: string; const AInput: TReceivePaymentInput): TReceiptMethod;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: ICustomerRepository;
      const AScope: ICustomerScope; const ACashDesk: ICustomerCashDesk; const AAuthorizer: IAuthorizer;
      const ASessions: ISessionAuthenticator);
    function Execute(const AToken, AEstablishmentId, ACustomerId: string; const AInput: TReceivePaymentInput;
      const ARequestId, AOrigin: string): TCustomerAccount;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Application.Core.Transactions,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats;

constructor TReceiveCustomerPayment.Create(const AWork: IUnitOfWork; const ARepository: ICustomerRepository;
  const AScope: ICustomerScope; const ACashDesk: ICustomerCashDesk; const AAuthorizer: IAuthorizer;
  const ASessions: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FScope := AScope;
  FCashDesk := ACashDesk;
  FAuthorizer := AAuthorizer;
  FSessions := ASessions;
end;

function TReceiveCustomerPayment.Account(const ACompanyId, AId: string): TCustomerAccount;
begin
  if not FRepository.Find(ACompanyId, AId, Result.Customer) then
    raise ERecordNotFound.Create('not_found');
  Result.Entries := FRepository.Entries(AId, DefaultLedgerLimit);
end;

function TReceiveCustomerPayment.ValidMethod(const ACompanyId: string;
  const AInput: TReceivePaymentInput): TReceiptMethod;
begin
  if Length(AInput.Reference) > 60 then
    raise EDomainValidation.Create('invalid_field:reference');
  if Length(AInput.Note) > 140 then
    raise EDomainValidation.Create('invalid_field:note');
  if not IsCanonicalId(LowerCase(AInput.PaymentMethodId)) or
    not FCashDesk.FindMethod(ACompanyId, LowerCase(AInput.PaymentMethodId), Result) then
    raise EDomainValidation.Create('invalid_reference:payment_method_id');
  if not Result.Active then
    raise EDomainValidation.Create('payment_method_inactive');
  // Quitar fiado com fiado não faz sentido; o recebimento precisa entrar no caixa.
  if Result.OnAccount then
    raise EDomainValidation.Create('invalid_field:payment_method_id');
  if Result.RequiresReference and (Trim(AInput.Reference) = '') then
    raise EDomainValidation.Create('required_field:reference');
end;

function TReceiveCustomerPayment.Execute(const AToken, AEstablishmentId, ACustomerId: string;
  const AInput: TReceivePaymentInput; const ARequestId, AOrigin: string): TCustomerAccount;
var
  Identity: TSessionIdentity;
  Context: TAccessContext;
  Scope: TRecordScope;
  CompanyId: string;
  Customer: TCustomerAccountInfo;
  Method: TReceiptMethod;
  Entry: TLedgerEntry;
begin
  Identity := FSessions.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Scope.EstablishmentId := LowerCase(AEstablishmentId);
    if not IsCanonicalId(Scope.EstablishmentId) or
      not FScope.ResolveEstablishment(Scope.EstablishmentId, CompanyId) then
      raise ERecordNotFound.Create('not_found');
    Scope.CompanyId := CompanyId;
    // Receber o fiado é receber dinheiro: mesma permissão do pagamento de comanda.
    Context := FAuthorizer.Demand(Identity, 'payments.write', Scope, False, ARequestId, AOrigin);
    if not IsCanonicalId(LowerCase(ACustomerId)) or
      not FRepository.Lock(CompanyId, LowerCase(ACustomerId), Customer) then
      raise ERecordNotFound.Create('not_found');
    if (Length(AInput.IdempotencyKey) < 8) or (Length(AInput.IdempotencyKey) > 64) then
      raise EDomainValidation.Create('invalid_field:idempotency_key');
    // Reenvio do mesmo recebimento (falha de rede) devolve o extrato atual, sem duplicar.
    if FRepository.HasKey(Customer.Id, AInput.IdempotencyKey) then
    begin
      Result := Account(CompanyId, Customer.Id);
      FWork.Commit;
      Exit;
    end;
    Entry := Default(TLedgerEntry);
    Entry.CashSessionId := FCashDesk.LockOpenSession(Scope.EstablishmentId, Identity.UserId);
    if Entry.CashSessionId = '' then
      raise EStateConflict.Create('cash_not_open');
    Method := ValidMethod(CompanyId, AInput);
    try
      Entry.BalanceCents := TCustomerRules.Credit(Customer.BalanceCents, AInput.AmountCents);
    except
      on E: ECustomerRule do
        raise EDomainValidation.Create(E.Message);
    end;
    Entry.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    Entry.CompanyId := CompanyId;
    Entry.CustomerId := Customer.Id;
    Entry.EstablishmentId := Scope.EstablishmentId;
    Entry.Kind := lkCredit;
    Entry.AmountCents := AInput.AmountCents;
    Entry.PaymentMethodId := Method.Id;
    Entry.CashMovementId := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    Entry.IdempotencyKey := AInput.IdempotencyKey;
    Entry.Note := Trim(AInput.Note);
    Entry.CreatedBy := Identity.UserId;
    FRepository.InsertReceipt(Entry, Trim(AInput.Reference));
    FScope.Audit('customers.receipt', Customer.Id, Context);
    Result := Account(CompanyId, Customer.Id);
    FWork.Commit;
  except
    on E: Exception do
    begin
      EndFailedTransaction(FWork, E);
      raise;
    end;
  end;
end;

end.
