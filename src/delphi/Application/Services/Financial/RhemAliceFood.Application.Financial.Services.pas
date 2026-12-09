unit RhemAliceFood.Application.Financial.Services;

// Serviços do contexto Financeiro.
// - Formas de pagamento: cadastro genérico da empresa (payment_methods.read/write).
// - Caixa do operador (CX-01..04): abrir, consultar, movimentar e fechar. A sessão é travada
//   (SELECT ... WITH LOCK) em toda alteração; o pagamento de comanda trava a mesma linha, de modo
//   que nada entra num caixa que está sendo fechado. Quem opera (cash.operate) só mexe no próprio;
//   o caixa de outro operador e a lista do dia exigem cash.manage. Caixa aberto mostra o esperado
//   em tempo real; o fechamento grava contado e diferença.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Application.Core.Dto, RhemAliceFood.Application.Core.RecordService,
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Financial.PaymentMethod,
  RhemAliceFood.Domain.Financial.CashRules, RhemAliceFood.Domain.Financial.Repositories,
  RhemAliceFood.Domain.Financial.Category;

type
  TPaymentMethodService = class(TRecordService<TPaymentMethodData, TPaymentMethod>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TPaymentMethod>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  // Categorias de contas (financial_categories.read/write): dois níveis, mesmo tipo da principal.
  TFinancialCategoryService = class(TRecordService<TFinancialCategoryData, TFinancialCategory>)
  strict private
    function FirstChild(const AEntity: TFinancialCategory): TFinancialCategory;
  strict protected
    procedure BeforeSave(const AContext: TAccessContext; const AEntity: TFinancialCategory;
      const AIsNew: Boolean); override;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TFinancialCategory>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TCashMovementDto = record
    Id, Kind, PaymentMethodId, MethodCode, MethodDescription: string;
    AmountCents: Int64;
    Reason, OrderId: string;
    OrderNumber: TNullableInt64;
    OrderChannel, TableIdentification, PaymentId, CustomerId, CreatedBy, CreatedAt: string;
  end;

  TCashTotalDto = record
    PaymentMethodId, MethodCode, MethodDescription: string;
    ExpectedCents: Int64;
    CountedCents, DifferenceCents: TNullableInt64;
  end;

  // Contado e diferença só existem depois do fechamento (null com o caixa aberto).
  TCashSessionDto = record
    Id, OperatorId, OperatorName, BusinessDate, Status, OpenedAt: string;
    OpeningCents: Int64;
    OpeningNote, ClosedAt, ClosedBy, ClosingNote: string;
    CountedCents: TNullableInt64;
    ExpectedCents: Int64;
    DifferenceCents: TNullableInt64;
    Version: Integer;
    Movements: TArray<TCashMovementDto>;
    Totals: TArray<TCashTotalDto>;
  end;

  TCashService = class(TScopedService)
  strict private
    FCash: ICashRepository;
    FAuthorizer: IAuthorizer;
    function Load(const AContext: TAccessContext; const AId: string): TCashSession;
    procedure FillOpenTotals(var ASession: TCashSession);
    procedure DemandOwner(const AContext: TAccessContext; const ASession: TCashSession);
    function LockSession(const AContext: TAccessContext; const AId: string): TCashSession;
    class function ToDto(const ASession: TCashSession): TCashSessionDto; static;
  public
    constructor Create(const AWork: IUnitOfWork; const ACash: ICashRepository; const ADirectory: IScopeDirectory;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    function Open(const ACaller: TCaller; const AEstablishmentId: string; const AOpeningCents: Int64;
      const ANote: string): TCashSessionDto;
    // Caixa aberto de quem chama.
    function Current(const ACaller: TCaller; const AEstablishmentId: string): TCashSessionDto;
    function Get(const ACaller: TCaller; const AEstablishmentId, AId: string): TCashSessionDto;
    // Caixas do dia (AAAA-MM-DD; vazio = hoje).
    function List(const ACaller: TCaller; const AEstablishmentId, ABusinessDate: string): TArray<TCashSessionDto>;
    // Suprimento (supply) ou sangria (withdrawal), sempre na gaveta.
    function AddMovement(const ACaller: TCaller; const AEstablishmentId, AId, AKind: string;
      const AAmountCents: Int64; const AReason: string): TCashSessionDto;
    function Close(const ACaller: TCaller; const AEstablishmentId, AId: string; const ACounts: TArray<TCashCount>;
      const ANote: string; const AExpectedVersion: Integer): TCashSessionDto;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats;

const
  Operate = 'cash.operate';
  Manage = 'cash.manage';
  MaxCents = 100000000;

function PaymentMethodPolicy: TRecordPolicy;
begin
  Result := Default(TRecordPolicy);
  Result.ReadPermission := 'payment_methods.read';
  Result.WritePermission := 'payment_methods.write';
  Result.Audit := 'payment-methods';
  Result.BranchRead := True;
  Result.SortFields := ['code', 'description', 'fiscal_code', 'requires_reference', 'allows_change', 'on_account',
    'position'];
end;

constructor TPaymentMethodService.Create(const AWork: IUnitOfWork;
  const ARepository: IScopedRepository<TPaymentMethod>; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, PaymentMethodPolicy, ADirectory, AAuthorizer, ASessions);
end;

function FinancialCategoryPolicy: TRecordPolicy;
begin
  Result := Default(TRecordPolicy);
  Result.ReadPermission := 'financial_categories.read';
  Result.WritePermission := 'financial_categories.write';
  Result.Audit := 'financial-categories';
  Result.BranchRead := True;
  Result.SortFields := ['name', 'kind', 'dre_group', 'position'];
end;

constructor TFinancialCategoryService.Create(const AWork: IUnitOfWork;
  const ARepository: IScopedRepository<TFinancialCategory>; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, FinancialCategoryPolicy, ADirectory, AAuthorizer, ASessions);
end;

function TFinancialCategoryService.FirstChild(const AEntity: TFinancialCategory): TFinancialCategory;
var
  Query: TListQuery;
  Found: TArray<TFinancialCategory>;
begin
  Query := Default(TListQuery);
  Query.Page := 1;
  Query.PageSize := 1;
  Query.Active := -1;
  SetLength(Query.Filters, 1);
  Query.Filters[0].Name := 'parent_id';
  Query.Filters[0].Value := AEntity.Id;
  Found := Repository.Page(AEntity.CompanyId, Query).Items;
  Result := nil;
  if Length(Found) > 0 then
    Result := Found[0];
end;

procedure TFinancialCategoryService.BeforeSave(const AContext: TAccessContext; const AEntity: TFinancialCategory;
  const AIsNew: Boolean);
var
  Data: TFinancialCategoryData;
  Parent, Child: TFinancialCategory;
begin
  Data := AEntity.Data;
  Child := nil;
  if not AIsNew then
    Child := FirstChild(AEntity);
  if Data.ParentId = '' then
  begin
    // As filhas têm o mesmo tipo da principal: não muda enquanto houver alguma.
    if (Child <> nil) and (Child.Data.Kind <> Data.Kind) then
      raise EDomainValidation.Create('invalid_field:kind');
    Exit;
  end;
  // Dois níveis: a principal não pode ser subcategoria, e quem tem filhas continua principal.
  Parent := Repository.Find(AEntity.CompanyId, Data.ParentId);
  if (Parent = nil) or (Parent.Id = AEntity.Id) or (Parent.Data.ParentId <> '') or (Child <> nil) then
    raise EDomainValidation.Create('invalid_field:parent_id');
  if Parent.Data.Kind <> Data.Kind then
    raise EDomainValidation.Create('invalid_field:kind');
  Data.DreGroup := '';
  AEntity.Restore(Data);
end;

{ TCashService }

constructor TCashService.Create(const AWork: IUnitOfWork; const ACash: ICashRepository;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FCash := ACash;
  FAuthorizer := AAuthorizer;
end;

destructor TCashService.Destroy;
begin
  FCash := nil;
  FAuthorizer := nil;
  inherited;
end;

function TCashService.Load(const AContext: TAccessContext; const AId: string): TCashSession;
begin
  if not IsCanonicalId(LowerCase(AId)) or not FCash.Find(AContext.Scope.EstablishmentId, LowerCase(AId), Result) then
    raise ERecordNotFound.Create('not_found');
  if Result.IsOpen then
    FillOpenTotals(Result);
end;

function TCashService.LockSession(const AContext: TAccessContext; const AId: string): TCashSession;
begin
  if not IsCanonicalId(LowerCase(AId)) or not FCash.Lock(AContext.Scope.EstablishmentId, LowerCase(AId)) then
    raise ERecordNotFound.Create('not_found');
  Result := Load(AContext, AId);
  DemandOwner(AContext, Result);
end;

procedure TCashService.FillOpenTotals(var ASession: TCashSession);
var
  CashMethod: string;
  Entries: TArray<TCashEntry>;
  Entry: TCashEntry;
  Movement: TCashMovement;
  I: Integer;
begin
  // Esperado por forma em tempo real, pela mesma regra do fechamento.
  CashMethod := FCash.CashMethodId(ASession.CompanyId);
  if CashMethod = '' then
    Exit;
  Entries := nil;
  for Movement in ASession.Movements do
  begin
    Entry.Kind := TCashRules.ParseKind(Movement.Kind);
    Entry.Method := Movement.Method;
    Entry.AmountCents := Movement.AmountCents;
    Entries := Entries + [Entry];
  end;
  ASession.Totals := TCashRules.Expected(CashMethod, ASession.OpeningCents, Entries);
  ASession.ExpectedCents := 0;
  for I := 0 to High(ASession.Totals) do
  begin
    for Movement in ASession.Movements do
      if Movement.Method = ASession.Totals[I].Method then
      begin
        ASession.Totals[I].Code := Movement.MethodCode;
        ASession.Totals[I].Description := Movement.MethodDescription;
        Break;
      end;
    if ASession.Totals[I].Description = '' then
      FCash.MethodLabel(ASession.Totals[I].Method, ASession.Totals[I].Code, ASession.Totals[I].Description);
    Inc(ASession.ExpectedCents, ASession.Totals[I].ExpectedCents);
  end;
end;

procedure TCashService.DemandOwner(const AContext: TAccessContext; const ASession: TCashSession);
begin
  // Caixa de outro operador: só a gerência.
  if ASession.OperatorId <> AContext.Identity.UserId then
    FAuthorizer.Demand(AContext.Identity, Manage, AContext.Scope, False, AContext.RequestId, AContext.Origin);
end;

class function TCashService.ToDto(const ASession: TCashSession): TCashSessionDto;
var
  I: Integer;
  Closed: Boolean;
begin
  Closed := not ASession.IsOpen;
  Result.Id := ASession.Id;
  Result.OperatorId := ASession.OperatorId;
  Result.OperatorName := ASession.OperatorName;
  Result.BusinessDate := ASession.BusinessDate;
  Result.Status := ASession.Status;
  Result.OpenedAt := ASession.OpenedAt;
  Result.OpeningCents := ASession.OpeningCents;
  Result.OpeningNote := ASession.OpeningNote;
  Result.ClosedAt := ASession.ClosedAt;
  Result.ClosedBy := ASession.ClosedBy;
  Result.ClosingNote := ASession.ClosingNote;
  Result.ExpectedCents := ASession.ExpectedCents;
  if Closed then
  begin
    Result.CountedCents := TNullableInt64.Some(ASession.CountedCents);
    Result.DifferenceCents := TNullableInt64.Some(ASession.DifferenceCents);
  end
  else
  begin
    Result.CountedCents := TNullableInt64.None;
    Result.DifferenceCents := TNullableInt64.None;
  end;
  Result.Version := ASession.Version;
  SetLength(Result.Movements, Length(ASession.Movements));
  for I := 0 to High(ASession.Movements) do
  begin
    Result.Movements[I].Id := ASession.Movements[I].Id;
    Result.Movements[I].Kind := ASession.Movements[I].Kind;
    Result.Movements[I].PaymentMethodId := ASession.Movements[I].Method;
    Result.Movements[I].MethodCode := ASession.Movements[I].MethodCode;
    Result.Movements[I].MethodDescription := ASession.Movements[I].MethodDescription;
    Result.Movements[I].AmountCents := ASession.Movements[I].AmountCents;
    Result.Movements[I].Reason := ASession.Movements[I].Reason;
    Result.Movements[I].OrderId := ASession.Movements[I].OrderId;
    if ASession.Movements[I].OrderNumber > 0 then
      Result.Movements[I].OrderNumber := TNullableInt64.Some(ASession.Movements[I].OrderNumber)
    else
      Result.Movements[I].OrderNumber := TNullableInt64.None;
    Result.Movements[I].OrderChannel := ASession.Movements[I].OrderChannel;
    Result.Movements[I].TableIdentification := ASession.Movements[I].TableIdentification;
    Result.Movements[I].PaymentId := ASession.Movements[I].PaymentId;
    Result.Movements[I].CustomerId := ASession.Movements[I].CustomerId;
    Result.Movements[I].CreatedBy := ASession.Movements[I].CreatedBy;
    Result.Movements[I].CreatedAt := ASession.Movements[I].CreatedAt;
  end;
  SetLength(Result.Totals, Length(ASession.Totals));
  for I := 0 to High(ASession.Totals) do
  begin
    Result.Totals[I].PaymentMethodId := ASession.Totals[I].Method;
    Result.Totals[I].MethodCode := ASession.Totals[I].Code;
    Result.Totals[I].MethodDescription := ASession.Totals[I].Description;
    Result.Totals[I].ExpectedCents := ASession.Totals[I].ExpectedCents;
    if Closed then
    begin
      Result.Totals[I].CountedCents := TNullableInt64.Some(ASession.Totals[I].CountedCents);
      Result.Totals[I].DifferenceCents := TNullableInt64.Some(ASession.Totals[I].DifferenceCents);
    end
    else
    begin
      Result.Totals[I].CountedCents := TNullableInt64.None;
      Result.Totals[I].DifferenceCents := TNullableInt64.None;
    end;
  end;
end;

function TCashService.Open(const ACaller: TCaller; const AEstablishmentId: string; const AOpeningCents: Int64;
  const ANote: string): TCashSessionDto;
var
  Saved: TCashSessionDto;
begin
  RunEstablishment(ACaller, AEstablishmentId, Operate, False,
    procedure(AContext: TAccessContext)
    var
      Session: TCashSession;
      Existing: string;
    begin
      if (AOpeningCents < 0) or (AOpeningCents > MaxCents) then
        raise EDomainValidation.Create('invalid_field:opening_cents');
      if Length(ANote) > 140 then
        raise EDomainValidation.Create('invalid_field:note');
      // CX-04: um caixa aberto por operador (o índice único garante sob concorrência).
      if FCash.FindOpen(AContext.Scope.EstablishmentId, AContext.Identity.UserId, Existing) then
        raise ECashConflict.Create('cash_already_open');
      Session := Default(TCashSession);
      Session.Id := NewId;
      Session.CompanyId := AContext.Scope.CompanyId;
      Session.EstablishmentId := AContext.Scope.EstablishmentId;
      Session.OperatorId := AContext.Identity.UserId;
      Session.BusinessDate := BusinessDate;
      Session.Status := 'open';
      Session.OpenedAt := UtcNow;
      Session.OpeningCents := AOpeningCents;
      Session.OpeningNote := Trim(ANote);
      Session.Version := 1;
      FCash.Insert(Session);
      Audit('cash.open', Session.Id, AContext);
      Saved := ToDto(Load(AContext, Session.Id));
    end);
  Result := Saved;
end;

function TCashService.Current(const ACaller: TCaller; const AEstablishmentId: string): TCashSessionDto;
var
  Found: TCashSessionDto;
begin
  RunEstablishment(ACaller, AEstablishmentId, Operate, False,
    procedure(AContext: TAccessContext)
    var
      Id: string;
    begin
      if not FCash.FindOpen(AContext.Scope.EstablishmentId, AContext.Identity.UserId, Id) then
        raise ERecordNotFound.Create('not_found');
      Found := ToDto(Load(AContext, Id));
    end);
  Result := Found;
end;

function TCashService.Get(const ACaller: TCaller; const AEstablishmentId, AId: string): TCashSessionDto;
var
  Found: TCashSessionDto;
begin
  RunEstablishment(ACaller, AEstablishmentId, Operate, False,
    procedure(AContext: TAccessContext)
    var
      Session: TCashSession;
    begin
      Session := Load(AContext, AId);
      DemandOwner(AContext, Session);
      Found := ToDto(Session);
    end);
  Result := Found;
end;

function ValidDate(const AText: string): Boolean;
var
  Value: TDateTime;
  Settings: TFormatSettings;
begin
  if (Length(AText) <> 10) or (AText[5] <> '-') or (AText[8] <> '-') then
    Exit(False);
  Settings := TFormatSettings.Invariant;
  Settings.DateSeparator := '-';
  Settings.ShortDateFormat := 'yyyy-mm-dd';
  Result := TryStrToDate(AText, Value, Settings);
end;

function TCashService.List(const ACaller: TCaller; const AEstablishmentId,
  ABusinessDate: string): TArray<TCashSessionDto>;
var
  Found: TArray<TCashSessionDto>;
begin
  RunEstablishment(ACaller, AEstablishmentId, Manage, False,
    procedure(AContext: TAccessContext)
    var
      Date: string;
      Sessions: TArray<TCashSession>;
      I: Integer;
    begin
      Date := ABusinessDate;
      if Date = '' then
        Date := BusinessDate
      else if not ValidDate(Date) then
        raise EDomainValidation.Create('invalid_field:date');
      Sessions := FCash.List(AContext.Scope.EstablishmentId, Date);
      SetLength(Found, Length(Sessions));
      for I := 0 to High(Sessions) do
        Found[I] := ToDto(Sessions[I]);
    end);
  Result := Found;
end;

function TCashService.AddMovement(const ACaller: TCaller; const AEstablishmentId, AId, AKind: string;
  const AAmountCents: Int64; const AReason: string): TCashSessionDto;
var
  Saved: TCashSessionDto;
begin
  RunEstablishment(ACaller, AEstablishmentId, Operate, False,
    procedure(AContext: TAccessContext)
    var
      Session: TCashSession;
      Movement: TCashMovement;
    begin
      // CX-02: só suprimento e sangria entram por aqui (recebimento e troco vêm do pagamento).
      if (AKind <> 'supply') and (AKind <> 'withdrawal') then
        raise EDomainValidation.Create('invalid_field:kind');
      if (AAmountCents <= 0) or (AAmountCents > MaxCents) then
        raise EDomainValidation.Create('invalid_field:amount_cents');
      if Length(Trim(AReason)) < 3 then
        raise EDomainValidation.Create('required_field:reason');
      if Length(AReason) > 140 then
        raise EDomainValidation.Create('invalid_field:reason');
      Session := LockSession(AContext, AId);
      if not Session.IsOpen then
        raise ECashConflict.Create('cash_closed');
      Movement := Default(TCashMovement);
      Movement.Id := NewId;
      Movement.Kind := AKind;
      // Suprimento e sangria sempre na gaveta (forma 01 da empresa).
      Movement.Method := FCash.CashMethodId(Session.CompanyId);
      if Movement.Method = '' then
        raise ECashConflict.Create('cash_method_missing');
      Movement.AmountCents := AAmountCents;
      Movement.Reason := Trim(AReason);
      Movement.CreatedBy := AContext.Identity.UserId;
      FCash.InsertMovement(Session.Id, Movement);
      FCash.Touch(Session.Id, Session.Version + 1);
      Audit('cash.' + AKind, Session.Id, AContext);
      Saved := ToDto(Load(AContext, Session.Id));
    end);
  Result := Saved;
end;

function TCashService.Close(const ACaller: TCaller; const AEstablishmentId, AId: string;
  const ACounts: TArray<TCashCount>; const ANote: string; const AExpectedVersion: Integer): TCashSessionDto;
var
  Saved: TCashSessionDto;
  Counts: TArray<TCashCount>;
begin
  Counts := ACounts;
  RunEstablishment(ACaller, AEstablishmentId, Operate, False,
    procedure(AContext: TAccessContext)
    var
      Session: TCashSession;
      Entries: TArray<TCashEntry>;
      Entry: TCashEntry;
      Movement: TCashMovement;
      Count: TCashCount;
      Total: TCashTotal;
      CashMethod: string;
    begin
      Session := LockSession(AContext, AId);
      if Session.Version <> AExpectedVersion then
        raise EVersionConflict.Create('version_conflict');
      if not Session.IsOpen then
        raise ECashConflict.Create('cash_closed');
      if FCash.HasPendingCard(Session.Id) then
        raise ECashConflict.Create('cash_card_pending');
      // Contagem por forma cadastrada da empresa (inclusive inativa, que pode ter recebido antes).
      for Count in Counts do
        if not IsCanonicalId(Count.Method) or not FCash.MethodExists(Session.CompanyId, Count.Method) then
          raise EDomainValidation.Create('invalid_reference:payment_method_id');
      CashMethod := FCash.CashMethodId(Session.CompanyId);
      if CashMethod = '' then
        raise ECashConflict.Create('cash_method_missing');
      if Length(ANote) > 140 then
        raise EDomainValidation.Create('invalid_field:note');
      // CX-03: esperado calculado agora, com a sessão travada (nenhum pagamento entra no meio).
      Entries := nil;
      for Movement in Session.Movements do
      begin
        Entry.Kind := TCashRules.ParseKind(Movement.Kind);
        Entry.Method := Movement.Method;
        Entry.AmountCents := Movement.AmountCents;
        Entries := Entries + [Entry];
      end;
      try
        Session.Totals := TCashRules.Reconcile(TCashRules.Expected(CashMethod, Session.OpeningCents, Entries), Counts);
      except
        on E: ECashRule do
          raise EDomainValidation.Create(E.Message);
      end;
      Session.ExpectedCents := 0;
      Session.CountedCents := 0;
      for Total in Session.Totals do
      begin
        Inc(Session.ExpectedCents, Total.ExpectedCents);
        Inc(Session.CountedCents, Total.CountedCents);
      end;
      Session.DifferenceCents := Session.CountedCents - Session.ExpectedCents;
      Session.Status := 'closed';
      Session.ClosedAt := UtcNow;
      Session.ClosedBy := AContext.Identity.UserId;
      Session.ClosingNote := Trim(ANote);
      Session.Version := Session.Version + 1;
      FCash.Close(Session);
      Audit('cash.close', Session.Id, AContext);
      Saved := ToDto(Load(AContext, Session.Id));
    end);
  Result := Saved;
end;

end.
