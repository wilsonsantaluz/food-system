unit RhemAliceFood.Application.People.ReceiveCustomerPayment;

// Caso de uso: recebimento do fiado na filial. Fluxo próprio (pagamento): exige caixa aberto de
// quem recebe, forma de pagamento válida e chave de idempotência; grava o movimento do caixa e o
// crédito na conta-corrente na mesma transação. Reenvio com a mesma chave devolve o extrato.

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Domain.People.Repositories, RhemAliceFood.Application.People.Dtos;

type
  TReceiptMethod = record
    Id: string;
    Active, RequiresReference, OnAccount: Boolean;
  end;

  // O que o recebimento precisa do caixa. A composição liga o adaptador.
  ICustomerCashDesk = interface
    ['{4D8A1C6E-93F7-4B20-8C5D-72A0E6F1B9C3}']
    // Id do caixa aberto do usuário, travado até o fim da transação; vazio se não houver.
    function LockOpenSession(const AEstablishmentId, AUserId: string): string;
    function FindMethod(const ACompanyId, AId: string; out AMethod: TReceiptMethod): Boolean;
  end;

  TReceiveCustomerPayment = class(TScopedService)
  strict private
    FLedger: ICustomerLedger;
    FCashDesk: ICustomerCashDesk;
    function Account(const ACompanyId, AId: string): TCustomerAccountDto;
    function ValidMethod(const ACompanyId: string; const AInput: TReceivePaymentInput): TReceiptMethod;
  public
    constructor Create(const AWork: IUnitOfWork; const ALedger: ICustomerLedger; const ACashDesk: ICustomerCashDesk;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    function Execute(const ACaller: TCaller; const AEstablishmentId, ACustomerId: string;
      const AInput: TReceivePaymentInput): TCustomerAccountDto;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.People.Account, RhemAliceFood.Application.People.Mappers;

constructor TReceiveCustomerPayment.Create(const AWork: IUnitOfWork; const ALedger: ICustomerLedger;
  const ACashDesk: ICustomerCashDesk; const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer;
  const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FLedger := ALedger;
  FCashDesk := ACashDesk;
end;

destructor TReceiveCustomerPayment.Destroy;
begin
  FLedger := nil;
  FCashDesk := nil;
  inherited;
end;

function TReceiveCustomerPayment.Account(const ACompanyId, AId: string): TCustomerAccountDto;
var
  Customer: TCustomerAccountInfo;
begin
  if not FLedger.Find(ACompanyId, AId, Customer) then
    raise ERecordNotFound.Create('not_found');
  Result := TPeopleMapper.ToDto(Customer, FLedger.Entries(AId, DefaultLedgerLimit));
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

function TReceiveCustomerPayment.Execute(const ACaller: TCaller; const AEstablishmentId, ACustomerId: string;
  const AInput: TReceivePaymentInput): TCustomerAccountDto;
var
  Found: TCustomerAccountDto;
  Input: TReceivePaymentInput;
begin
  Input := AInput;
  // Receber o fiado é receber dinheiro: mesma permissão do pagamento de comanda.
  RunEstablishment(ACaller, AEstablishmentId, 'payments.write', False,
    procedure(AContext: TAccessContext)
    var
      CompanyId: string;
      Customer: TCustomerAccountInfo;
      Method: TReceiptMethod;
      Entry: TLedgerEntry;
    begin
      CompanyId := AContext.Scope.CompanyId;
      if not IsCanonicalId(LowerCase(ACustomerId)) or
        not FLedger.Lock(CompanyId, LowerCase(ACustomerId), Customer) then
        raise ERecordNotFound.Create('not_found');
      if (Length(Input.IdempotencyKey) < 8) or (Length(Input.IdempotencyKey) > 64) then
        raise EDomainValidation.Create('invalid_field:idempotency_key');
      // Reenvio do mesmo recebimento (falha de rede) devolve o extrato atual, sem duplicar.
      if FLedger.HasKey(Customer.Id, Input.IdempotencyKey) then
      begin
        Found := Account(CompanyId, Customer.Id);
        Exit;
      end;
      Entry := Default(TLedgerEntry);
      Entry.CashSessionId := FCashDesk.LockOpenSession(AContext.Scope.EstablishmentId, AContext.Identity.UserId);
      if Entry.CashSessionId = '' then
        raise EStateConflict.Create('cash_not_open');
      Method := ValidMethod(CompanyId, Input);
      try
        Entry.BalanceCents := TCustomerRules.Credit(Customer.BalanceCents, Input.AmountCents);
      except
        on E: ECustomerRule do
          raise EDomainValidation.Create(E.Message);
      end;
      Entry.Id := NewId;
      Entry.CompanyId := CompanyId;
      Entry.CustomerId := Customer.Id;
      Entry.EstablishmentId := AContext.Scope.EstablishmentId;
      Entry.Kind := lkCredit;
      Entry.AmountCents := Input.AmountCents;
      Entry.PaymentMethodId := Method.Id;
      Entry.CashMovementId := NewId;
      Entry.IdempotencyKey := Input.IdempotencyKey;
      Entry.Note := Trim(Input.Note);
      Entry.CreatedBy := AContext.Identity.UserId;
      FLedger.InsertReceipt(Entry, Trim(Input.Reference));
      Audit('customers.receipt', Customer.Id, AContext);
      Found := Account(CompanyId, Customer.Id);
    end);
  Result := Found;
end;

end.
