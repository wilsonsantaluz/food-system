unit RhemAliceFood.Application.Financial.Payables;

// Contas a pagar da filial (payables.read/write): lançar (único, parcelado ou repetido por mês),
// alterar, cancelar, baixar e estornar. O título é travado em toda alteração. Pagamento em
// dinheiro exige o caixa aberto de quem paga e sai dele como sangria; o estorno volta como
// suprimento. Lançamento e baixa são idempotentes pela chave enviada.

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Domain.Financial.Payable, RhemAliceFood.Domain.Financial.Repositories;

type
  TPayablePaymentDto = record
    Id, PaidOn, PaymentMethodId, MethodDescription, Note, ReversalOf, CreatedAt: string;
    AmountCents, DiscountCents, InterestCents, FineCents: Int64;
    Reversed: Boolean;
  end;

  TPayableDto = record
    Id, GroupId, CategoryId, CategoryName, SupplierId, SupplierName, Description, Document: string;
    DueDate, CompetenceDate: string;
    AmountCents, PaidCents, OpenCents: Int64;
    Installment, Installments: Integer;
    Status, CancelReason: string;
    Version: Integer;
    Payments: TArray<TPayablePaymentDto>;
  end;

  // Totais das linhas devolvidas (cancelados fora). Truncated: o filtro tem mais linhas.
  TPayableListDto = record
    AmountCents, PaidCents, OpenCents, OverdueCents: Int64;
    Truncated: Boolean;
    Data: TArray<TPayableDto>;
  end;

  TPayableCreatedDto = record
    Data: TArray<TPayableDto>;
  end;

  // Repetition: single, installments (divide o total) ou repeat (mesmo valor todo mês).
  TPayableInput = record
    CategoryId, SupplierId, Description, Document, DueDate, CompetenceDate: string;
    AmountCents: Int64;
    Repetition: string;
    Count: Integer;
    IdempotencyKey: string;
  end;

  TPayablePaymentInput = record
    PaidOn, PaymentMethodId, Note, IdempotencyKey: string;
    AmountCents, DiscountCents, InterestCents, FineCents: Int64;
  end;

  TPayableService = class(TScopedService)
  strict private
    FPayables: IPayableRepository;
    FCash: ICashRepository;
    function Load(const AContext: TAccessContext; const AId: string): TPayable;
    function LockPayable(const AContext: TAccessContext; const AId: string): TPayable;
    function Detail(const AContext: TAccessContext; const AId: string): TPayableDto;
    procedure CheckLinks(const ACompanyId: string; const AData, APrevious: TPayableData; const AIsNew: Boolean);
    procedure DemandUntouched(const APayable: TPayable);
    // Movimento no caixa aberto de quem opera; devolve o id do movimento.
    function CashMove(const AContext: TAccessContext; const AKind, AMethodId, AReason: string;
      const AAmountCents: Int64): string;
    class function ToDto(const APayable: TPayable): TPayableDto; static;
  public
    constructor Create(const AWork: IUnitOfWork; const APayables: IPayableRepository; const ACash: ICashRepository;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    function List(const ACaller: TCaller; const AEstablishmentId: string;
      const AFilter: TPayableFilter): TPayableListDto;
    function Get(const ACaller: TCaller; const AEstablishmentId, AId: string): TPayableDto;
    function Add(const ACaller: TCaller; const AEstablishmentId: string; const AInput: TPayableInput): TPayableCreatedDto;
    function Change(const ACaller: TCaller; const AEstablishmentId, AId: string; const AData: TPayableData;
      const AExpectedVersion: Integer): TPayableDto;
    function Cancel(const ACaller: TCaller; const AEstablishmentId, AId, AReason: string): TPayableDto;
    function Pay(const ACaller: TCaller; const AEstablishmentId, AId: string;
      const AInput: TPayablePaymentInput): TPayableDto;
    function Reverse(const ACaller: TCaller; const AEstablishmentId, AId, APaymentId, AReason: string): TPayableDto;
  end;

implementation

uses
  System.SysUtils, System.StrUtils, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

const
  ReadPermission = 'payables.read';
  WritePermission = 'payables.write';
  ListLimit = 1000;

function CheckedReason(const AText: string): string;
begin
  Result := Trim(AText);
  if Length(Result) < 3 then
    raise EDomainValidation.Create('required_field:reason');
  if Length(Result) > 140 then
    raise EDomainValidation.Create('invalid_field:reason');
end;

procedure CheckKey(const AKey: string);
begin
  if (Length(AKey) < 8) or (Length(AKey) > 64) then
    raise EDomainValidation.Create('invalid_field:idempotency_key');
end;

constructor TPayableService.Create(const AWork: IUnitOfWork; const APayables: IPayableRepository;
  const ACash: ICashRepository; const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer;
  const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FPayables := APayables;
  FCash := ACash;
end;

destructor TPayableService.Destroy;
begin
  FPayables := nil;
  FCash := nil;
  inherited;
end;

class function TPayableService.ToDto(const APayable: TPayable): TPayableDto;
begin
  Result := Default(TPayableDto);
  Result.Id := APayable.Id;
  Result.GroupId := APayable.GroupId;
  Result.CategoryId := APayable.Data.CategoryId;
  Result.CategoryName := APayable.CategoryName;
  Result.SupplierId := APayable.Data.SupplierId;
  Result.SupplierName := APayable.SupplierName;
  Result.Description := APayable.Data.Description;
  Result.Document := APayable.Data.Document;
  Result.DueDate := APayable.Data.DueDate;
  Result.CompetenceDate := APayable.Data.CompetenceDate;
  Result.AmountCents := APayable.Data.AmountCents;
  Result.PaidCents := APayable.PaidCents;
  Result.OpenCents := APayable.OpenCents;
  Result.Installment := APayable.Installment;
  Result.Installments := APayable.Installments;
  Result.Status := APayable.Status(BusinessDate);
  Result.CancelReason := APayable.CancelReason;
  Result.Version := APayable.Version;
end;

function TPayableService.Load(const AContext: TAccessContext; const AId: string): TPayable;
begin
  if not FPayables.Find(AContext.Scope.EstablishmentId, RecordId(AId), Result) then
    raise ERecordNotFound.Create('not_found');
end;

function TPayableService.LockPayable(const AContext: TAccessContext; const AId: string): TPayable;
begin
  if not FPayables.Lock(AContext.Scope.EstablishmentId, RecordId(AId)) then
    raise ERecordNotFound.Create('not_found');
  Result := Load(AContext, AId);
end;

function TPayableService.Detail(const AContext: TAccessContext; const AId: string): TPayableDto;
var
  Payments: TArray<TPayablePayment>;
  I: Integer;
begin
  Result := ToDto(Load(AContext, AId));
  Payments := FPayables.Payments(Result.Id);
  SetLength(Result.Payments, Length(Payments));
  for I := 0 to High(Payments) do
  begin
    Result.Payments[I].Id := Payments[I].Id;
    Result.Payments[I].PaidOn := Payments[I].PaidOn;
    Result.Payments[I].PaymentMethodId := Payments[I].PaymentMethodId;
    Result.Payments[I].MethodDescription := Payments[I].MethodDescription;
    Result.Payments[I].Note := Payments[I].Note;
    Result.Payments[I].ReversalOf := Payments[I].ReversalOf;
    Result.Payments[I].CreatedAt := Payments[I].CreatedAt;
    Result.Payments[I].AmountCents := Payments[I].AmountCents;
    Result.Payments[I].DiscountCents := Payments[I].DiscountCents;
    Result.Payments[I].InterestCents := Payments[I].InterestCents;
    Result.Payments[I].FineCents := Payments[I].FineCents;
    Result.Payments[I].Reversed := Payments[I].Reversed;
  end;
end;

procedure TPayableService.CheckLinks(const ACompanyId: string; const AData, APrevious: TPayableData;
  const AIsNew: Boolean);
begin
  CheckTarget(FPayables.CategoryState(ACompanyId, AData.CategoryId), 'category_id',
    AIsNew or (AData.CategoryId <> APrevious.CategoryId));
  if AData.SupplierId <> '' then
    CheckTarget(FPayables.SupplierState(ACompanyId, AData.SupplierId), 'supplier_id',
      AIsNew or (AData.SupplierId <> APrevious.SupplierId));
end;

procedure TPayableService.DemandUntouched(const APayable: TPayable);
begin
  if APayable.CancelledAt <> '' then
    raise EStateConflict.Create('payable_cancelled');
  if (APayable.SettledCents <> 0) or (APayable.PaidCents <> 0) then
    raise EStateConflict.Create('payable_has_payments');
end;

function TPayableService.CashMove(const AContext: TAccessContext; const AKind, AMethodId, AReason: string;
  const AAmountCents: Int64): string;
var
  SessionId: string;
  Session: TCashSession;
  Movement: TCashMovement;
begin
  if not FCash.FindOpen(AContext.Scope.EstablishmentId, AContext.Identity.UserId, SessionId) or
    not FCash.Lock(AContext.Scope.EstablishmentId, SessionId) or
    not FCash.Find(AContext.Scope.EstablishmentId, SessionId, Session) or not Session.IsOpen then
    raise EStateConflict.Create('cash_not_open');
  Movement := Default(TCashMovement);
  Movement.Id := NewId;
  Movement.Kind := AKind;
  Movement.Method := AMethodId;
  Movement.AmountCents := AAmountCents;
  Movement.Reason := Copy(AReason, 1, 140);
  Movement.CreatedBy := AContext.Identity.UserId;
  FCash.InsertMovement(Session.Id, Movement);
  FCash.Touch(Session.Id, Session.Version + 1);
  Result := Movement.Id;
end;

function TPayableService.List(const ACaller: TCaller; const AEstablishmentId: string;
  const AFilter: TPayableFilter): TPayableListDto;
var
  Found: TPayableListDto;
  Filter: TPayableFilter;
begin
  Filter := AFilter;
  if (Filter.Status <> '') and not MatchStr(Filter.Status, ['open', 'overdue', 'paid', 'cancelled']) then
    raise EDomainValidation.Create('invalid_filter');
  if ((Filter.DueFrom <> '') and not TPayableRules.ValidDate(Filter.DueFrom)) or
    ((Filter.DueUntil <> '') and not TPayableRules.ValidDate(Filter.DueUntil)) or
    ((Filter.CategoryId <> '') and not IsCanonicalId(Filter.CategoryId)) or
    ((Filter.SupplierId <> '') and not IsCanonicalId(Filter.SupplierId)) or (Length(Filter.Search) > 120) then
    raise EDomainValidation.Create('invalid_filter');
  Found := Default(TPayableListDto);
  RunEstablishment(ACaller, AEstablishmentId, ReadPermission, False,
    procedure(AContext: TAccessContext)
    var
      Items: TArray<TPayable>;
      I, Count: Integer;
    begin
      Filter.Today := BusinessDate;
      Items := FPayables.List(AContext.Scope.EstablishmentId, Filter, ListLimit + 1);
      Found.Truncated := Length(Items) > ListLimit;
      Count := Length(Items);
      if Found.Truncated then
        Count := ListLimit;
      SetLength(Found.Data, Count);
      for I := 0 to Count - 1 do
      begin
        Found.Data[I] := ToDto(Items[I]);
        if Items[I].CancelledAt <> '' then
          Continue;
        Inc(Found.AmountCents, Items[I].Data.AmountCents);
        Inc(Found.PaidCents, Items[I].PaidCents);
        Inc(Found.OpenCents, Items[I].OpenCents);
        if Found.Data[I].Status = 'overdue' then
          Inc(Found.OverdueCents, Items[I].OpenCents);
      end;
    end);
  Result := Found;
end;

function TPayableService.Get(const ACaller: TCaller; const AEstablishmentId, AId: string): TPayableDto;
var
  Found: TPayableDto;
begin
  RunEstablishment(ACaller, AEstablishmentId, ReadPermission, False,
    procedure(AContext: TAccessContext)
    begin
      Found := Detail(AContext, AId);
    end);
  Result := Found;
end;

function TPayableService.Add(const ACaller: TCaller; const AEstablishmentId: string;
  const AInput: TPayableInput): TPayableCreatedDto;
var
  Saved: TPayableCreatedDto;
  Input: TPayableInput;
begin
  Input := AInput;
  RunEstablishment(ACaller, AEstablishmentId, WritePermission, False,
    procedure(AContext: TAccessContext)
    var
      Data: TPayableData;
      Payable: TPayable;
      Existing: TArray<TPayable>;
      Amounts: TArray<Int64>;
      Count, I: Integer;
      Group: string;
    begin
      CheckKey(Input.IdempotencyKey);
      // Reenvio do mesmo lançamento (falha de rede) devolve os títulos já criados.
      Existing := FPayables.FindByKey(AContext.Scope.EstablishmentId, Input.IdempotencyKey);
      if Length(Existing) = 0 then
      begin
        Data.CategoryId := Input.CategoryId;
        Data.SupplierId := Input.SupplierId;
        Data.Description := Input.Description;
        Data.Document := Input.Document;
        Data.DueDate := Input.DueDate;
        Data.CompetenceDate := Input.CompetenceDate;
        if Data.CompetenceDate = '' then
          Data.CompetenceDate := Data.DueDate;
        Data.AmountCents := Input.AmountCents;
        TPayableRules.Validate(Data);
        CheckLinks(AContext.Scope.CompanyId, Data, Default(TPayableData), True);
        Count := 1;
        if (Input.Repetition = 'installments') or (Input.Repetition = 'repeat') then
        begin
          Count := Input.Count;
          if (Count < 2) or (Count > TPayableRules.MaxCount) then
            raise EDomainValidation.Create('invalid_field:count');
        end
        else if (Input.Repetition <> '') and (Input.Repetition <> 'single') then
          raise EDomainValidation.Create('invalid_field:repetition');
        if Input.Repetition = 'installments' then
          Amounts := TPayableRules.Split(Data.AmountCents, Count)
        else
        begin
          SetLength(Amounts, Count);
          for I := 0 to Count - 1 do
            Amounts[I] := Data.AmountCents;
        end;
        Group := NewId;
        for I := 0 to Count - 1 do
        begin
          Payable := Default(TPayable);
          Payable.Id := NewId;
          Payable.CompanyId := AContext.Scope.CompanyId;
          Payable.EstablishmentId := AContext.Scope.EstablishmentId;
          Payable.GroupId := Group;
          Payable.Data := Data;
          Payable.Data.AmountCents := Amounts[I];
          Payable.Data.DueDate := TPayableRules.AddMonths(Data.DueDate, I);
          // Parcelas são a mesma compra; a repetição é uma despesa nova a cada mês.
          if Input.Repetition = 'repeat' then
            Payable.Data.CompetenceDate := TPayableRules.AddMonths(Data.CompetenceDate, I);
          Payable.Installment := I + 1;
          Payable.Installments := Count;
          Payable.Version := 1;
          FPayables.Insert(Payable, Input.IdempotencyKey, AContext.Identity.UserId);
        end;
        Audit('payables.create', Group, AContext);
        Existing := FPayables.FindByKey(AContext.Scope.EstablishmentId, Input.IdempotencyKey);
      end;
      SetLength(Saved.Data, Length(Existing));
      for I := 0 to High(Existing) do
        Saved.Data[I] := ToDto(Existing[I]);
    end);
  Result := Saved;
end;

function TPayableService.Change(const ACaller: TCaller; const AEstablishmentId, AId: string;
  const AData: TPayableData; const AExpectedVersion: Integer): TPayableDto;
var
  Saved: TPayableDto;
  Data: TPayableData;
begin
  Data := AData;
  RunEstablishment(ACaller, AEstablishmentId, WritePermission, False,
    procedure(AContext: TAccessContext)
    var
      Payable: TPayable;
    begin
      Payable := LockPayable(AContext, AId);
      if Payable.Version <> AExpectedVersion then
        raise EVersionConflict.Create('version_conflict');
      DemandUntouched(Payable);
      if Data.CompetenceDate = '' then
        Data.CompetenceDate := Data.DueDate;
      TPayableRules.Validate(Data);
      CheckLinks(Payable.CompanyId, Data, Payable.Data, False);
      Payable.Data := Data;
      Inc(Payable.Version);
      FPayables.Update(Payable);
      Audit('payables.update', Payable.Id, AContext);
      Saved := Detail(AContext, Payable.Id);
    end);
  Result := Saved;
end;

function TPayableService.Cancel(const ACaller: TCaller; const AEstablishmentId, AId, AReason: string): TPayableDto;
var
  Saved: TPayableDto;
begin
  RunEstablishment(ACaller, AEstablishmentId, WritePermission, False,
    procedure(AContext: TAccessContext)
    var
      Payable: TPayable;
    begin
      Payable := LockPayable(AContext, AId);
      // Cancelar de novo não muda nada.
      if Payable.CancelledAt = '' then
      begin
        DemandUntouched(Payable);
        Payable.CancelReason := CheckedReason(AReason);
        Payable.CancelledAt := UtcNow;
        Inc(Payable.Version);
        FPayables.Cancel(Payable, AContext.Identity.UserId);
        Audit('payables.cancel', Payable.Id, AContext);
      end;
      Saved := Detail(AContext, Payable.Id);
    end);
  Result := Saved;
end;

function TPayableService.Pay(const ACaller: TCaller; const AEstablishmentId, AId: string;
  const AInput: TPayablePaymentInput): TPayableDto;
var
  Saved: TPayableDto;
  Input: TPayablePaymentInput;
begin
  Input := AInput;
  RunEstablishment(ACaller, AEstablishmentId, WritePermission, False,
    procedure(AContext: TAccessContext)
    var
      Payable: TPayable;
      Payment, Existing: TPayablePayment;
      Active, IsCash, OnAccount, Resent: Boolean;
    begin
      Payable := LockPayable(AContext, AId);
      CheckKey(Input.IdempotencyKey);
      Resent := False;
      for Existing in FPayables.Payments(Payable.Id) do
        Resent := Resent or (Existing.IdempotencyKey = Input.IdempotencyKey);
      if Resent then
      begin
        Saved := Detail(AContext, Payable.Id);
        Exit;
      end;
      if Payable.CancelledAt <> '' then
        raise EStateConflict.Create('payable_cancelled');
      Payment := Default(TPayablePayment);
      Payment.Id := NewId;
      Payment.PayableId := Payable.Id;
      Payment.PaidOn := Input.PaidOn;
      if Payment.PaidOn = '' then
        Payment.PaidOn := BusinessDate;
      if not TPayableRules.ValidDate(Payment.PaidOn) or (Payment.PaidOn > BusinessDate) then
        raise EDomainValidation.Create('invalid_field:paid_on');
      if Length(Input.Note) > 140 then
        raise EDomainValidation.Create('invalid_field:note');
      Payment.Note := Input.Note;
      Payment.AmountCents := Input.AmountCents;
      Payment.DiscountCents := Input.DiscountCents;
      Payment.InterestCents := Input.InterestCents;
      Payment.FineCents := Input.FineCents;
      TPayableRules.Settle(Payable.OpenCents, Payment);
      Payment.IdempotencyKey := Input.IdempotencyKey;
      Payment.CreatedBy := AContext.Identity.UserId;
      // Baixa só com desconto não movimenta dinheiro, então dispensa a forma.
      if Payment.AmountCents > 0 then
      begin
        if not IsCanonicalId(Input.PaymentMethodId) or
          not FPayables.FindMethod(Payable.CompanyId, Input.PaymentMethodId, Active, IsCash, OnAccount) or
          OnAccount then
          raise EDomainValidation.Create('invalid_reference:payment_method_id');
        if not Active then
          raise EDomainValidation.Create('payment_method_inactive');
        Payment.PaymentMethodId := Input.PaymentMethodId;
        if IsCash then
          Payment.CashMovementId := CashMove(AContext, 'withdrawal', Payment.PaymentMethodId,
            'Conta a pagar: ' + Payable.Data.Description, Payment.AmountCents);
      end;
      FPayables.InsertPayment(Payment);
      Audit('payables.payment', Payable.Id, AContext);
      Saved := Detail(AContext, Payable.Id);
    end);
  Result := Saved;
end;

function TPayableService.Reverse(const ACaller: TCaller; const AEstablishmentId, AId, APaymentId,
  AReason: string): TPayableDto;
var
  Saved: TPayableDto;
begin
  RunEstablishment(ACaller, AEstablishmentId, WritePermission, False,
    procedure(AContext: TAccessContext)
    var
      Payable: TPayable;
      Original, Reversal, Item: TPayablePayment;
      Wanted: string;
    begin
      Payable := LockPayable(AContext, AId);
      Wanted := RecordId(APaymentId);
      Original := Default(TPayablePayment);
      for Item in FPayables.Payments(Payable.Id) do
        if (Item.Id = Wanted) and (Item.ReversalOf = '') then
          Original := Item;
      if Original.Id = '' then
        raise ERecordNotFound.Create('not_found');
      // Estornar de novo não muda nada.
      if not Original.Reversed then
      begin
        Reversal := Original;
        Reversal.Id := NewId;
        Reversal.ReversalOf := Original.Id;
        Reversal.PaidOn := BusinessDate;
        Reversal.Note := CheckedReason(AReason);
        Reversal.IdempotencyKey := 'rev:' + Original.Id;
        Reversal.CreatedBy := AContext.Identity.UserId;
        Reversal.CashMovementId := '';
        if Original.CashMovementId <> '' then
          Reversal.CashMovementId := CashMove(AContext, 'supply', Original.PaymentMethodId,
            'Estorno de conta a pagar: ' + Payable.Data.Description, Original.AmountCents);
        FPayables.InsertPayment(Reversal);
        Audit('payables.reversal', Payable.Id, AContext);
      end;
      Saved := Detail(AContext, Payable.Id);
    end);
  Result := Saved;
end;

end.
