unit RhemAliceFood.Application.Financial.Receivables;

// Contas a receber da filial (receivables.read/write) e o cadastro de taxas (card_fee_rules).
// Os recebíveis das vendas são atualizados quando a lista é consultada: cria os que faltam,
// recalcula os que não tinham regra e cancela os de vendas estornadas, sem tocar o fluxo da venda.
// Receber é conferir o depósito: não movimenta a gaveta.

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Application.Core.RecordService, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Financial.Receivable, RhemAliceFood.Domain.Financial.Repositories;

type
  TCardFeeRuleService = class(TRecordService<TCardFeeRuleData, TCardFeeRule>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TCardFeeRule>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TReceivableDto = record
    Id, PaymentMethodId, MethodDescription, CategoryName, Description, Brand, Acquirer: string;
    SaleDate, ExpectedDate, ReceivedOn, Status, CancelReason: string;
    GrossCents, FeeCents, NetCents, ReceivedCents: Int64;
    Installment, Installments: Integer;
    Manual, HasRule: Boolean;
  end;

  // Totais das linhas devolvidas (canceladas fora).
  TReceivableListDto = record
    GrossCents, FeeCents, PendingCents, LateCents, ReceivedCents: Int64;
    Truncated: Boolean;
    Data: TArray<TReceivableDto>;
  end;

  TReceivableInput = record
    CategoryId, Description, ExpectedDate, IdempotencyKey: string;
    AmountCents: Int64;
  end;

  TReceivableRef = record
    Id: string;
  end;

  // ReceivedCents só quando há um item; ausente = o líquido previsto.
  TReceiveInput = record
    ReceivedOn: string;
    ReceivedCents: Int64;
    Items: TArray<TReceivableRef>;
  end;

  TReceivableService = class(TScopedService)
  strict private
    FReceivables: IReceivableRepository;
    function LockReceivable(const AContext: TAccessContext; const AId: string): TReceivable;
    class function ToDto(const AItem: TReceivable): TReceivableDto; static;
  public
    constructor Create(const AWork: IUnitOfWork; const AReceivables: IReceivableRepository;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    function List(const ACaller: TCaller; const AEstablishmentId: string;
      const AFilter: TReceivableFilter): TReceivableListDto;
    function Add(const ACaller: TCaller; const AEstablishmentId: string;
      const AInput: TReceivableInput): TReceivableDto;
    function Receive(const ACaller: TCaller; const AEstablishmentId: string;
      const AInput: TReceiveInput): TReceivableListDto;
    function Reopen(const ACaller: TCaller; const AEstablishmentId, AId, AReason: string): TReceivableDto;
    function Cancel(const ACaller: TCaller; const AEstablishmentId, AId, AReason: string): TReceivableDto;
  end;

// Cria os recebíveis que faltam, recalcula os sem regra e cancela os de vendas estornadas. Roda na
// transação de quem chama.
procedure SynchronizeReceivables(const AReceivables: IReceivableRepository; const ACompanyId,
  AEstablishmentId: string);

implementation

uses
  System.SysUtils, System.StrUtils, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Core.EntityId, RhemAliceFood.Domain.Financial.Payable;

const
  ReadPermission = 'receivables.read';
  WritePermission = 'receivables.write';
  ListLimit = 1000;
  SyncLimit = 2000;
  // Intervalo entre as parcelas depois da primeira.
  InstallmentDays = 30;

function CardFeeRulePolicy: TRecordPolicy;
begin
  Result := Default(TRecordPolicy);
  Result.ReadPermission := 'card_fee_rules.read';
  Result.WritePermission := 'card_fee_rules.write';
  Result.Audit := 'card-fee-rules';
  Result.BranchRead := True;
  Result.SortFields := ['brand', 'acquirer', 'min_installments', 'fee_bps', 'days'];
end;

constructor TCardFeeRuleService.Create(const AWork: IUnitOfWork;
  const ARepository: IScopedRepository<TCardFeeRule>; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, CardFeeRulePolicy, ADirectory, AAuthorizer, ASessions);
end;

function CheckedReason(const AText: string): string;
begin
  Result := Trim(AText);
  if Length(Result) < 3 then
    raise EDomainValidation.Create('required_field:reason');
  if Length(Result) > 140 then
    raise EDomainValidation.Create('invalid_field:reason');
end;

// Preenche taxa e data prevista da parcela pela regra que vale para a venda.
procedure ApplyRule(var AItem: TReceivable; const ARules: TArray<TCardFeeRuleData>; const ATotalCents: Int64);
var
  Index, Days: Integer;
  Fee: Int64;
begin
  Index := TReceivableRules.Choose(ARules, AItem.PaymentMethodId, AItem.Brand, AItem.Acquirer, AItem.SaleDate,
    AItem.Installments);
  AItem.HasRule := Index >= 0;
  Fee := 0;
  Days := 0;
  if AItem.HasRule then
  begin
    Fee := TReceivableRules.FeeOf(ATotalCents, ARules[Index].FeeBps);
    Days := ARules[Index].Days;
  end;
  AItem.FeeCents := TReceivableRules.Part(Fee, AItem.Installments, AItem.Installment - 1);
  AItem.ExpectedDate := TReceivableRules.AddDays(AItem.SaleDate,
    Days + InstallmentDays * (AItem.Installment - 1));
end;

procedure SynchronizeReceivables(const AReceivables: IReceivableRepository; const ACompanyId,
  AEstablishmentId: string);
var
  Rules: TArray<TCardFeeRuleData>;
  Sale: TCardSale;
  Item: TReceivable;
  I: Integer;
begin
  AReceivables.CancelRefunded(AEstablishmentId);
  Rules := AReceivables.Rules(ACompanyId);
  for Sale in AReceivables.NewSales(AEstablishmentId, SyncLimit) do
    for I := 0 to Sale.Installments - 1 do
    begin
      Item := Default(TReceivable);
      Item.Id := TEntityId.New;
      Item.CompanyId := ACompanyId;
      Item.EstablishmentId := AEstablishmentId;
      Item.PaymentId := Sale.PaymentId;
      Item.PaymentMethodId := Sale.PaymentMethodId;
      Item.Description := Sale.Description;
      Item.Brand := Sale.Brand;
      Item.Acquirer := Sale.Acquirer;
      Item.SaleDate := Sale.SaleDate;
      Item.Installment := I + 1;
      Item.Installments := Sale.Installments;
      Item.GrossCents := TReceivableRules.Part(Sale.AmountCents, Sale.Installments, I);
      Item.Version := 1;
      ApplyRule(Item, Rules, Sale.AmountCents);
      // Parcela sem centavo nenhum não vira recebível.
      if Item.GrossCents > 0 then
        AReceivables.Insert(Item, '', '');
    end;
  if Length(Rules) = 0 then
    Exit;
  for Item in AReceivables.WithoutRule(AEstablishmentId) do
  begin
    var Changed := Item;
    // O total da venda volta das parcelas para a taxa fechar como na criação.
    ApplyRule(Changed, Rules, AReceivables.SaleTotal(Item.PaymentId));
    if Changed.HasRule then
      AReceivables.UpdateTerms(Changed);
  end;
end;

constructor TReceivableService.Create(const AWork: IUnitOfWork; const AReceivables: IReceivableRepository;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FReceivables := AReceivables;
end;

destructor TReceivableService.Destroy;
begin
  FReceivables := nil;
  inherited;
end;

class function TReceivableService.ToDto(const AItem: TReceivable): TReceivableDto;
begin
  Result.Id := AItem.Id;
  Result.PaymentMethodId := AItem.PaymentMethodId;
  Result.MethodDescription := AItem.MethodDescription;
  Result.CategoryName := AItem.CategoryName;
  Result.Description := AItem.Description;
  Result.Brand := AItem.Brand;
  Result.Acquirer := AItem.Acquirer;
  Result.SaleDate := AItem.SaleDate;
  Result.ExpectedDate := AItem.ExpectedDate;
  Result.ReceivedOn := AItem.ReceivedOn;
  Result.Status := AItem.Status(BusinessDate);
  Result.CancelReason := AItem.CancelReason;
  Result.GrossCents := AItem.GrossCents;
  Result.FeeCents := AItem.FeeCents;
  Result.NetCents := AItem.NetCents;
  Result.ReceivedCents := AItem.ReceivedCents;
  Result.Installment := AItem.Installment;
  Result.Installments := AItem.Installments;
  Result.Manual := AItem.PaymentId = '';
  Result.HasRule := AItem.HasRule;
end;

function TReceivableService.List(const ACaller: TCaller; const AEstablishmentId: string;
  const AFilter: TReceivableFilter): TReceivableListDto;
var
  Found: TReceivableListDto;
  Filter: TReceivableFilter;
begin
  Filter := AFilter;
  if (Filter.Status <> '') and not MatchStr(Filter.Status, ['pending', 'late', 'received', 'cancelled']) then
    raise EDomainValidation.Create('invalid_filter');
  if ((Filter.DateFrom <> '') and not TPayableRules.ValidDate(Filter.DateFrom)) or
    ((Filter.DateUntil <> '') and not TPayableRules.ValidDate(Filter.DateUntil)) or
    ((Filter.PaymentMethodId <> '') and not IsCanonicalId(Filter.PaymentMethodId)) or
    (Length(Filter.Search) > 120) then
    raise EDomainValidation.Create('invalid_filter');
  Found := Default(TReceivableListDto);
  RunEstablishment(ACaller, AEstablishmentId, ReadPermission, False,
    procedure(AContext: TAccessContext)
    var
      Items: TArray<TReceivable>;
      I, Count: Integer;
    begin
      SynchronizeReceivables(FReceivables, AContext.Scope.CompanyId, AContext.Scope.EstablishmentId);
      Filter.Today := BusinessDate;
      Items := FReceivables.List(AContext.Scope.EstablishmentId, Filter, ListLimit + 1);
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
        Inc(Found.GrossCents, Items[I].GrossCents);
        Inc(Found.FeeCents, Items[I].FeeCents);
        if Items[I].ReceivedOn <> '' then
          Inc(Found.ReceivedCents, Items[I].ReceivedCents)
        else
        begin
          Inc(Found.PendingCents, Items[I].NetCents);
          if Found.Data[I].Status = 'late' then
            Inc(Found.LateCents, Items[I].NetCents);
        end;
      end;
    end);
  Result := Found;
end;

function TReceivableService.Add(const ACaller: TCaller; const AEstablishmentId: string;
  const AInput: TReceivableInput): TReceivableDto;
var
  Saved: TReceivableDto;
  Input: TReceivableInput;
begin
  Input := AInput;
  RunEstablishment(ACaller, AEstablishmentId, WritePermission, False,
    procedure(AContext: TAccessContext)
    var
      Item: TReceivable;
    begin
      if (Length(Input.IdempotencyKey) < 8) or (Length(Input.IdempotencyKey) > 64) then
        raise EDomainValidation.Create('invalid_field:idempotency_key');
      if not FReceivables.FindByKey(AContext.Scope.EstablishmentId, Input.IdempotencyKey, Item) then
      begin
        if (Trim(Input.Description) = '') or (Length(Input.Description) > 120) then
          raise EDomainValidation.Create('invalid_field:description');
        if not TPayableRules.ValidDate(Input.ExpectedDate) then
          raise EDomainValidation.Create('invalid_field:expected_date');
        if (Input.AmountCents <= 0) or (Input.AmountCents > TPayableRules.MaxCents) then
          raise EDomainValidation.Create('invalid_field:amount_cents');
        CheckTarget(FReceivables.IncomeCategoryState(AContext.Scope.CompanyId, Input.CategoryId), 'category_id',
          True);
        Item := Default(TReceivable);
        Item.Id := NewId;
        Item.CompanyId := AContext.Scope.CompanyId;
        Item.EstablishmentId := AContext.Scope.EstablishmentId;
        Item.CategoryId := Input.CategoryId;
        Item.Description := Input.Description;
        Item.SaleDate := BusinessDate;
        Item.ExpectedDate := Input.ExpectedDate;
        Item.GrossCents := Input.AmountCents;
        Item.Installment := 1;
        Item.Installments := 1;
        Item.Version := 1;
        Item.HasRule := True;
        FReceivables.Insert(Item, Input.IdempotencyKey, AContext.Identity.UserId);
        Audit('receivables.create', Item.Id, AContext);
        FReceivables.FindByKey(AContext.Scope.EstablishmentId, Input.IdempotencyKey, Item);
      end;
      Saved := ToDto(Item);
    end);
  Result := Saved;
end;

function TReceivableService.LockReceivable(const AContext: TAccessContext; const AId: string): TReceivable;
begin
  if not FReceivables.Lock(AContext.Scope.EstablishmentId, RecordId(AId)) or
    not FReceivables.Find(AContext.Scope.EstablishmentId, RecordId(AId), Result) then
    raise ERecordNotFound.Create('not_found');
end;

function TReceivableService.Receive(const ACaller: TCaller; const AEstablishmentId: string;
  const AInput: TReceiveInput): TReceivableListDto;
var
  Saved: TReceivableListDto;
  Input: TReceiveInput;
begin
  Input := AInput;
  Saved := Default(TReceivableListDto);
  RunEstablishment(ACaller, AEstablishmentId, WritePermission, False,
    procedure(AContext: TAccessContext)
    var
      Item: TReceivable;
      I: Integer;
    begin
      if (Length(Input.Items) = 0) or ((Input.ReceivedCents <> 0) and (Length(Input.Items) > 1)) then
        raise EDomainValidation.Create('invalid_field:items');
      if Input.ReceivedOn = '' then
        Input.ReceivedOn := BusinessDate;
      if not TPayableRules.ValidDate(Input.ReceivedOn) or (Input.ReceivedOn > BusinessDate) then
        raise EDomainValidation.Create('invalid_field:received_on');
      if (Input.ReceivedCents < 0) or (Input.ReceivedCents > TPayableRules.MaxCents) then
        raise EDomainValidation.Create('invalid_field:received_cents');
      SetLength(Saved.Data, Length(Input.Items));
      for I := 0 to High(Input.Items) do
      begin
        Item := LockReceivable(AContext, Input.Items[I].Id);
        if Item.CancelledAt <> '' then
          raise EStateConflict.Create('receivable_cancelled');
        // Receber de novo não muda nada.
        if Item.ReceivedOn = '' then
        begin
          Item.ReceivedOn := Input.ReceivedOn;
          Item.ReceivedCents := Input.ReceivedCents;
          if Item.ReceivedCents = 0 then
            Item.ReceivedCents := Item.NetCents;
          Inc(Item.Version);
          FReceivables.SaveState(Item);
          FReceivables.AddEvent(NewId, Item.Id, 'received', Item.ReceivedOn, Item.ReceivedCents, '',
            AContext.Identity.UserId);
          Audit('receivables.receive', Item.Id, AContext);
        end;
        Saved.Data[I] := ToDto(Item);
        Inc(Saved.ReceivedCents, Item.ReceivedCents);
      end;
    end);
  Result := Saved;
end;

function TReceivableService.Reopen(const ACaller: TCaller; const AEstablishmentId, AId,
  AReason: string): TReceivableDto;
var
  Saved: TReceivableDto;
begin
  RunEstablishment(ACaller, AEstablishmentId, WritePermission, False,
    procedure(AContext: TAccessContext)
    var
      Item: TReceivable;
      Reason: string;
    begin
      Item := LockReceivable(AContext, AId);
      if Item.ReceivedOn <> '' then
      begin
        Reason := CheckedReason(AReason);
        FReceivables.AddEvent(NewId, Item.Id, 'reopened', BusinessDate, Item.ReceivedCents, Reason,
          AContext.Identity.UserId);
        Item.ReceivedOn := '';
        Item.ReceivedCents := 0;
        Inc(Item.Version);
        FReceivables.SaveState(Item);
        Audit('receivables.reopen', Item.Id, AContext);
      end;
      Saved := ToDto(Item);
    end);
  Result := Saved;
end;

function TReceivableService.Cancel(const ACaller: TCaller; const AEstablishmentId, AId,
  AReason: string): TReceivableDto;
var
  Saved: TReceivableDto;
begin
  RunEstablishment(ACaller, AEstablishmentId, WritePermission, False,
    procedure(AContext: TAccessContext)
    var
      Item: TReceivable;
    begin
      Item := LockReceivable(AContext, AId);
      if Item.CancelledAt = '' then
      begin
        // O recebível de venda só é cancelado pelo estorno da própria venda.
        if Item.PaymentId <> '' then
          raise EStateConflict.Create('receivable_from_sale');
        if Item.ReceivedOn <> '' then
          raise EStateConflict.Create('receivable_received');
        Item.CancelReason := CheckedReason(AReason);
        Item.CancelledAt := UtcNow;
        Inc(Item.Version);
        FReceivables.SaveState(Item);
        Audit('receivables.cancel', Item.Id, AContext);
      end;
      Saved := ToDto(Item);
    end);
  Result := Saved;
end;

end.
