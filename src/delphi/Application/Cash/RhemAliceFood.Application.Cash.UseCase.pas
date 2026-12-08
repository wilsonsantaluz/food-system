unit RhemAliceFood.Application.Cash.UseCase;

// Estado e passos comuns dos casos de uso (Cash).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Rules.Cash, RhemAliceFood.Application.Cash.Ports;

type
  TCashUseCase = class
  protected
    FWork: IUnitOfWork;
    FRepository: ICashRepository;
    FRecords: IScopeDirectory;
    FAuthorizer: IAuthorizer;
    FSecurity: ISessionAuthenticator;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    function Load(const AContext: TAccessContext; const AId: string): TCashSession;
    procedure FillOpenTotals(var ASession: TCashSession);
    procedure DemandOwner(const AContext: TAccessContext; const ASession: TCashSession);
    function Reload(const AContext: TAccessContext; const AId: string): TCashSession;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: ICashRepository;
      const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator); virtual;
    destructor Destroy; override;
  end;

  TCashUseCaseClass = class of TCashUseCase;

implementation

uses
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Orders.Ports;

constructor TCashUseCase.Create(const AWork: IUnitOfWork; const ARepository: ICashRepository;
  const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
end;

destructor TCashUseCase.Destroy;
begin
  inherited;
end;

procedure TCashUseCase.Fail(const E: Exception);
begin
  if not FWork.IsActive then
    Exit;
  if (E is EAccessForbidden) or (E is ESessionDenied) then
    FWork.Commit
  else
    FWork.Rollback;
end;

function TCashUseCase.Start(const AToken, AEstablishmentId, APermission, ARequestId,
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

function TCashUseCase.Load(const AContext: TAccessContext; const AId: string): TCashSession;
begin
  if not IsCanonicalId(LowerCase(AId)) or
    not FRepository.Find(AContext.Scope.EstablishmentId, LowerCase(AId), Result) then
    raise ERecordNotFound.Create('not_found');
  if Result.IsOpen then
    FillOpenTotals(Result);
end;

procedure TCashUseCase.FillOpenTotals(var ASession: TCashSession);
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

procedure TCashUseCase.DemandOwner(const AContext: TAccessContext; const ASession: TCashSession);
begin
  // Caixa de outro operador: só a gerência.
  if ASession.OperatorId <> AContext.Identity.UserId then
    FAuthorizer.Demand(AContext.Identity, 'cash.manage', AContext.Scope, False, AContext.RequestId,
      AContext.Origin);
end;

function TCashUseCase.Reload(const AContext: TAccessContext; const AId: string): TCashSession;
begin
  Result := Load(AContext, AId);
  FWork.Commit;
end;

end.
