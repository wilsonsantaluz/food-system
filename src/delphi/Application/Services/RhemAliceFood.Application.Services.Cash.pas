unit RhemAliceFood.Application.Services.Cash;

// Caso de uso: caixa do operador (CX-01..04). Mesmo padrão das comandas: transação curta →
// autenticação → escopo → autorização auditada → regra → repositório → auditoria → commit.
// A sessão é travada (SELECT ... WITH LOCK) em toda alteração; o pagamento de comanda trava a
// mesma linha, de modo que nada entra num caixa que está sendo fechado. Quem opera o caixa
// (cash.operate) só mexe no próprio; mexer no caixa de outro operador ou consultar os caixas
// do dia exige cash.manage. Caixa aberto mostra o esperado em tempo real (FillOpenTotals); fechamento grava contado e diferença.

interface

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Services.Security, RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Domain.Rules.Cash;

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

  TCashService = class
  private
    FWork: IUnitOfWork;
    FRepository: ICashRepository;
    FRecords: IRecordRepository;
    FAuthorizer: IAuthorizer;
    FSecurity: TSecurityService;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    function Load(const AContext: TAccessContext; const AId: string): TCashSession;
    procedure FillOpenTotals(var ASession: TCashSession);
    procedure DemandOwner(const AContext: TAccessContext; const ASession: TCashSession);
    function Reload(const AContext: TAccessContext; const AId: string): TCashSession;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: ICashRepository;
      const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService);
    destructor Destroy; override;
    function Open(const AToken, AEstablishmentId: string; const AOpeningCents: Int64; const ANote, ARequestId,
      AOrigin: string): TCashSession;
    function Current(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TCashSession;
    function Read(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TCashSession;
    function List(const AToken, AEstablishmentId, ABusinessDate, ARequestId, AOrigin: string): TArray<TCashSession>;
    function AddMovement(const AToken, AEstablishmentId, AId, AKind: string; const AAmountCents: Int64;
      const AReason, ARequestId, AOrigin: string): TCashSession;
    function Close(const AToken, AEstablishmentId, AId: string; const ACounts: TArray<TCashCount>;
      const ANote: string; const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TCashSession;
  end;

  ICashServiceFactory = interface
    ['{A41E6F93-2C5B-4D78-9E02-B6D3F18C7A25}']
    function CreateCashService: TCashService;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Domain.Exceptions, RhemAliceFood.Domain.Rules.Resources,
  RhemAliceFood.Application.Services.Orders;

function TCashSession.IsOpen: Boolean;
begin
  Result := Status = 'open';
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

constructor TCashService.Create(const AWork: IUnitOfWork; const ARepository: ICashRepository;
  const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
end;

destructor TCashService.Destroy;
begin
  FSecurity.Free;
  inherited;
end;

procedure TCashService.Fail(const E: Exception);
begin
  if not FWork.IsActive then
    Exit;
  if (E is EAccessForbidden) or (E is ESessionDenied) then
    FWork.Commit
  else
    FWork.Rollback;
end;

function TCashService.Start(const AToken, AEstablishmentId, APermission, ARequestId,
  AOrigin: string): TAccessContext;
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
  CompanyId, Establishment: string;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Establishment := LowerCase(AEstablishmentId);
    if not IsCanonicalId(Establishment) or not FRecords.ResolveEstablishment(Establishment, CompanyId) then
      raise ERecordNotFound.Create('not_found');
    Scope.EstablishmentId := Establishment;
    Scope.CompanyId := CompanyId;
    Result := FAuthorizer.Demand(Identity, APermission, Scope, False, ARequestId, AOrigin);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TCashService.Load(const AContext: TAccessContext; const AId: string): TCashSession;
begin
  if not IsCanonicalId(LowerCase(AId)) or
    not FRepository.Find(AContext.Scope.EstablishmentId, LowerCase(AId), Result) then
    raise ERecordNotFound.Create('not_found');
  if Result.IsOpen then
    FillOpenTotals(Result);
end;

procedure TCashService.FillOpenTotals(var ASession: TCashSession);
var
  CashMethod: string;
  Entries: TArray<TCashEntry>;
  Entry: TCashEntry;
  Movement: TCashMovement;
  I: Integer;
begin
  // Caixa aberto (como no Consumer): esperado por forma em tempo real, pela mesma regra do
  // fechamento. Contado e diferença só existem depois de fechar.
  CashMethod := FRepository.CashMethodId(ASession.CompanyId);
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
      FRepository.MethodLabel(ASession.Totals[I].Method, ASession.Totals[I].Code, ASession.Totals[I].Description);
    Inc(ASession.ExpectedCents, ASession.Totals[I].ExpectedCents);
  end;
end;

procedure TCashService.DemandOwner(const AContext: TAccessContext; const ASession: TCashSession);
begin
  // Caixa de outro operador: só a gerência.
  if ASession.OperatorId <> AContext.Identity.UserId then
    FAuthorizer.Demand(AContext.Identity, 'cash.manage', AContext.Scope, False, AContext.RequestId,
      AContext.Origin);
end;

function TCashService.Reload(const AContext: TAccessContext; const AId: string): TCashSession;
begin
  Result := Load(AContext, AId);
  FWork.Commit;
end;

function TCashService.Open(const AToken, AEstablishmentId: string; const AOpeningCents: Int64;
  const ANote, ARequestId, AOrigin: string): TCashSession;
var
  Context: TAccessContext;
  Session: TCashSession;
  Existing: string;
begin
  Context := Start(AToken, AEstablishmentId, 'cash.operate', ARequestId, AOrigin);
  try
    if (AOpeningCents < 0) or (AOpeningCents > 100000000) then
      raise EDomainValidation.Create('invalid_field:opening_cents');
    if Length(ANote) > 140 then
      raise EDomainValidation.Create('invalid_field:note');
    // CX-04: um caixa aberto por operador (o índice único garante sob concorrência).
    if FRepository.FindOpen(Context.Scope.EstablishmentId, Context.Identity.UserId, Existing) then
      raise ECashConflict.Create('cash_already_open');
    Session := Default(TCashSession);
    Session.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    Session.CompanyId := Context.Scope.CompanyId;
    Session.EstablishmentId := Context.Scope.EstablishmentId;
    Session.OperatorId := Context.Identity.UserId;
    Session.BusinessDate := LocalBusinessDate;
    Session.Status := 'open';
    Session.OpenedAt := UtcNowText;
    Session.OpeningCents := AOpeningCents;
    Session.OpeningNote := Trim(ANote);
    Session.Version := 1;
    FRepository.Insert(Session);
    FRecords.Audit('cash.open', Session.Id, Context);
    Result := Reload(Context, Session.Id);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TCashService.Current(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TCashSession;
var
  Context: TAccessContext;
  Id: string;
begin
  Context := Start(AToken, AEstablishmentId, 'cash.operate', ARequestId, AOrigin);
  try
    if not FRepository.FindOpen(Context.Scope.EstablishmentId, Context.Identity.UserId, Id) then
      raise ERecordNotFound.Create('not_found');
    Result := Reload(Context, Id);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TCashService.Read(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TCashSession;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'cash.operate', ARequestId, AOrigin);
  try
    Result := Load(Context, AId);
    DemandOwner(Context, Result);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TCashService.List(const AToken, AEstablishmentId, ABusinessDate, ARequestId,
  AOrigin: string): TArray<TCashSession>;
var
  Context: TAccessContext;
  Date: string;
begin
  Context := Start(AToken, AEstablishmentId, 'cash.manage', ARequestId, AOrigin);
  try
    Date := ABusinessDate;
    if Date = '' then
      Date := LocalBusinessDate
    else if not ValidDate(Date) then
      raise EDomainValidation.Create('invalid_field:date');
    Result := FRepository.List(Context.Scope.EstablishmentId, Date);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TCashService.AddMovement(const AToken, AEstablishmentId, AId, AKind: string; const AAmountCents: Int64;
  const AReason, ARequestId, AOrigin: string): TCashSession;
var
  Context: TAccessContext;
  Session: TCashSession;
  Movement: TCashMovement;
begin
  Context := Start(AToken, AEstablishmentId, 'cash.operate', ARequestId, AOrigin);
  try
    // CX-02: só suprimento e sangria entram por aqui (recebimento e troco vêm do pagamento).
    if (AKind <> 'supply') and (AKind <> 'withdrawal') then
      raise EDomainValidation.Create('invalid_field:kind');
    if (AAmountCents <= 0) or (AAmountCents > 100000000) then
      raise EDomainValidation.Create('invalid_field:amount_cents');
    if Length(Trim(AReason)) < 3 then
      raise EDomainValidation.Create('required_field:reason');
    if Length(AReason) > 140 then
      raise EDomainValidation.Create('invalid_field:reason');
    if not IsCanonicalId(LowerCase(AId)) or not FRepository.Lock(Context.Scope.EstablishmentId, LowerCase(AId)) then
      raise ERecordNotFound.Create('not_found');
    Session := Load(Context, AId);
    DemandOwner(Context, Session);
    if not Session.IsOpen then
      raise ECashConflict.Create('cash_closed');
    Movement := Default(TCashMovement);
    Movement.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    Movement.Kind := AKind;
    // Suprimento e sangria sempre na gaveta (forma 01 da empresa).
    Movement.Method := FRepository.CashMethodId(Session.CompanyId);
    if Movement.Method = '' then
      raise ECashConflict.Create('cash_method_missing');
    Movement.AmountCents := AAmountCents;
    Movement.Reason := Trim(AReason);
    Movement.CreatedBy := Context.Identity.UserId;
    FRepository.InsertMovement(Session.Id, Movement);
    FRepository.Touch(Session.Id, Session.Version + 1);
    FRecords.Audit('cash.' + AKind, Session.Id, Context);
    Result := Reload(Context, Session.Id);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TCashService.Close(const AToken, AEstablishmentId, AId: string; const ACounts: TArray<TCashCount>;
  const ANote: string; const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TCashSession;
var
  Context: TAccessContext;
  Session: TCashSession;
  Entries: TArray<TCashEntry>;
  Entry: TCashEntry;
  Movement: TCashMovement;
  Count: TCashCount;
  Total: TCashTotal;
  CashMethod: string;
begin
  Context := Start(AToken, AEstablishmentId, 'cash.operate', ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) or not FRepository.Lock(Context.Scope.EstablishmentId, LowerCase(AId)) then
      raise ERecordNotFound.Create('not_found');
    Session := Load(Context, AId);
    DemandOwner(Context, Session);
    if Session.Version <> AExpectedVersion then
      raise EVersionConflict.Create('version_conflict');
    if not Session.IsOpen then
      raise ECashConflict.Create('cash_closed');
    // Contagem por forma cadastrada da empresa (inclusive inativa, que pode ter recebido antes).
    for Count in ACounts do
      if not IsCanonicalId(Count.Method) or not FRepository.MethodExists(Session.CompanyId, Count.Method) then
        raise EDomainValidation.Create('invalid_reference:payment_method_id');
    CashMethod := FRepository.CashMethodId(Session.CompanyId);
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
    Session.Totals := TCashRules.Reconcile(TCashRules.Expected(CashMethod, Session.OpeningCents, Entries), ACounts);
    Session.ExpectedCents := 0;
    Session.CountedCents := 0;
    for Total in Session.Totals do
    begin
      Inc(Session.ExpectedCents, Total.ExpectedCents);
      Inc(Session.CountedCents, Total.CountedCents);
    end;
    Session.DifferenceCents := Session.CountedCents - Session.ExpectedCents;
    Session.Status := 'closed';
    Session.ClosedAt := UtcNowText;
    Session.ClosedBy := Context.Identity.UserId;
    Session.ClosingNote := Trim(ANote);
    Session.Version := Session.Version + 1;
    FRepository.Close(Session);
    FRecords.Audit('cash.close', Session.Id, Context);
    Result := Reload(Context, Session.Id);
  except
    on E: ECashRule do
    begin
      Fail(E);
      raise EDomainValidation.Create(E.Message);
    end;
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
