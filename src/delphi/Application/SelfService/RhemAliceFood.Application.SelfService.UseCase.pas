unit RhemAliceFood.Application.SelfService.UseCase;

// Estado e passos comuns dos casos de uso (TableTerminals).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports;

function NewId: string;

type
  TTableTerminalUseCase = class
  protected
    FWork: IUnitOfWork;
    FRepository: ITableTerminalRepository;
    FRecords: IScopeDirectory;
    FCatalog: ICatalogViews;
    FAuthorizer: IAuthorizer;
    FSecurity: ISessionAuthenticator;
    FTokens: ITokenGenerator;
    FClock: IClock;
    FOrders: IOrderRepository;
    FImages: IImageStore;
    FHasher: IPasswordHasher;
    FPinKey: IPinLookupKey;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    function Load(const AContext: TAccessContext; const AId: string): TTableTerminal;
    procedure LockOrFail(const AContext: TAccessContext; const AId: string);
    procedure ValidateFields(const AContext: TAccessContext; const AName: string);
    function Identity(const ASecret: string; out AIdentity: TTerminalIdentity): Boolean;
    function IdentityKind(const ASecret, AKind: string; out AIdentity: TTerminalIdentity): Boolean;
    function PairAs(const ACode, APlatform, AModel, ARequestId, AOrigin, AKind: string;
      out ASecret: string): TTerminalIdentity;
    function CurrentAs(const ASecret, ARequestId, AOrigin, AKind: string): TTerminalIdentity;
    function BeginTablet(const ASecret: string): TRecordScope;
    function BeginTabletIdentity(const ASecret: string): TTerminalIdentity;
    function ChangeRequest(const AToken, AEstablishmentId, AId, AAction, ARequestId, AOrigin: string): TServiceRequest;
    function SalonMenu(const AScope: TRecordScope; const AAt: string): TArray<TMenuViewItem>;
    function StartAttendance(const ASecret, APin, ATableCode, ARequestId, AOrigin: string;
      out ACreated: Boolean): TAttendanceSession;
  public
    // AOrders/AImages: só as rotas do cardápio do tablet os usam (Fase 9.3).
    constructor Create(const AWork: IUnitOfWork; const ARepository: ITableTerminalRepository;
      const ARecords: IScopeDirectory; const ACatalog: ICatalogViews; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
      const ATokens: ITokenGenerator; const AClock: IClock; const AOrders: IOrderRepository = nil;
      const AImages: IImageStore = nil; const AHasher: IPasswordHasher = nil;
      const APinKey: IPinLookupKey = nil); virtual;
    destructor Destroy; override;
    function Current(const ASecret, ARequestId, AOrigin: string): TTerminalIdentity;
  end;

  TTableTerminalUseCaseClass = class of TTableTerminalUseCase;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

const
  PairingKey = 'tablet.pair';
  AttendanceKey = 'tablet.attendance';

function AddDaysText(const AAt: string; const ADays: Integer): string;
var Value: TDateTime;
begin
  Result := AAt;
  if (ADays > 0) and TryISO8601ToDate(AAt, Value, True) then
    Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', IncDay(Value, ADays));
end;

function NewId: string;
begin
  Result := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
end;

{ TTableTerminalService }

constructor TTableTerminalUseCase.Create(const AWork: IUnitOfWork; const ARepository: ITableTerminalRepository;
  const ARecords: IScopeDirectory; const ACatalog: ICatalogViews; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
  const ATokens: ITokenGenerator; const AClock: IClock; const AOrders: IOrderRepository;
  const AImages: IImageStore; const AHasher: IPasswordHasher; const APinKey: IPinLookupKey);
begin
  inherited Create;
  FOrders := AOrders;
  FImages := AImages;
  FHasher := AHasher;
  FPinKey := APinKey;
  FWork := AWork;
  FRepository := ARepository;
  FRecords := ARecords;
  FCatalog := ACatalog;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
  FTokens := ATokens;
  FClock := AClock;
end;

destructor TTableTerminalUseCase.Destroy;
begin
  inherited;
end;

procedure TTableTerminalUseCase.Fail(const E: Exception);
begin
  if not FWork.IsActive then
    Exit;
  // Negações são auditadas: a transação é confirmada para manter o registro.
  if (E is EAccessForbidden) or (E is ESessionDenied) or (E is EPairingRejected) or (E is EPairingThrottled) or
    (E is EAttendanceRejected) or (E is EAttendanceThrottled) then
    FWork.Commit
  else
    FWork.Rollback;
end;

function TTableTerminalUseCase.Start(const AToken, AEstablishmentId, APermission, ARequestId,
  AOrigin: string): TAccessContext;
var
  Identity_: TSessionIdentity;
  Scope: TRecordScope;
  CompanyId, Establishment: string;
begin
  Identity_ := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Establishment := LowerCase(AEstablishmentId);
    if not IsCanonicalId(Establishment) or not FRecords.ResolveEstablishment(Establishment, CompanyId) then
      raise ERecordNotFound.Create('not_found');
    Scope.EstablishmentId := Establishment;
    Scope.CompanyId := CompanyId;
    Result := FAuthorizer.Demand(Identity_, APermission, Scope, False, ARequestId, AOrigin);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalUseCase.Load(const AContext: TAccessContext; const AId: string): TTableTerminal;
begin
  if not IsCanonicalId(LowerCase(AId)) or
    not FRepository.Find(AContext.Scope.EstablishmentId, LowerCase(AId), UtcNowText, Result) then
    raise ERecordNotFound.Create('not_found');
end;

procedure TTableTerminalUseCase.LockOrFail(const AContext: TAccessContext; const AId: string);
begin
  if not IsCanonicalId(LowerCase(AId)) or not FRepository.Lock(AContext.Scope.EstablishmentId, LowerCase(AId)) then
    raise ERecordNotFound.Create('not_found');
end;

procedure TTableTerminalUseCase.ValidateFields(const AContext: TAccessContext; const AName: string);
begin
  if Trim(AName) = '' then
    raise EDomainValidation.Create('required_field:name');
  if Length(Trim(AName)) > 60 then
    raise EDomainValidation.Create('invalid_field:name');
end;

function TTableTerminalUseCase.StartAttendance(const ASecret, APin, ATableCode, ARequestId, AOrigin: string;
  out ACreated: Boolean): TAttendanceSession;
var
  Identity_: TTerminalIdentity;
  Code, TableId, TableIdentification, RoomName, PinHmac, LegacyLookup, EmployeeId, EmployeeName, PinHash: string;
  OrderId, Now, AttemptKey: string;
  Unix: Int64;
  Attempt: TLoginAttempt;
  TableActive, TableFound, EmployeeFound, LegacyMatch: Boolean;
  Session: TAttendanceSession;
  Order: TOrder;
begin
  ACreated := False;
  Result := Default(TAttendanceSession);
  // Formato antes da transação: PIN de 6 dígitos e o identificador da mesa.
  if not TTerminalRules.ValidPin(APin) then
    raise EDomainValidation.Create('invalid_field:pin');
  Code := TTerminalRules.NormalizeTableCode(ATableCode);
  if Code = '' then
    raise EDomainValidation.Create('invalid_field:table_code');
  FWork.BeginTransaction;
  try
    Unix := FClock.UnixSeconds;
    Now := UtcNowText;
    if not Identity(ASecret, Identity_) then
      raise ETerminalDenied.Create('invalid_terminal');
    // Fase 9.9: o limite é por terminal E IP; um aparelho não bloqueia os demais da filial.
    AttemptKey := AttendanceKey + ':' + Identity_.TerminalId;
    Attempt := FRepository.ReadAttempt(AttemptKey, AOrigin);
    if Attempt.BlockedUntil > Unix then
    begin
      FRepository.AuditAttendance('tablet.attendance.start', 'limited', Identity_.CompanyId,
        Identity_.EstablishmentId, Identity_.TerminalId, '', ARequestId, AOrigin, Unix);
      raise EAttendanceThrottled.Create(Attempt.BlockedUntil - Unix);
    end;
    if (Attempt.WindowStart = 0) or (Unix - Attempt.WindowStart >= PairingWindowSeconds) then
    begin
      Attempt.WindowStart := Unix;
      Attempt.Failures := 0;
      Attempt.BlockedUntil := 0;
    end;
    // O terminal fica travado: dois toques simultâneos não abrem duas sessões/comandas.
    if not FRepository.Lock(Identity_.EstablishmentId, Identity_.TerminalId) then
      raise ETerminalDenied.Create('invalid_terminal');
    TableFound := FRepository.FindTableByCode(Identity_.EstablishmentId, Code, TableId,
      TableIdentification, RoomName, TableActive);
    // HMAC (Fase 9.9) primeiro; o lookup SHA-256 legado continua aceito e é migrado na mesma
    // transação após a verificação Argon2id, sem invalidar PINs silenciosamente.
    PinHmac := '';
    if (FPinKey <> nil) and FPinKey.Available then
      PinHmac := FPinKey.Hmac(APin);
    LegacyLookup := SecretHash(APin);
    EmployeeFound := FRepository.FindEmployeePin(Identity_.CompanyId, Identity_.EstablishmentId, PinHmac,
      LegacyLookup, EmployeeId, EmployeeName, PinHash, LegacyMatch) and (FHasher <> nil) and
      FHasher.VerifyPassword(PinHash, APin);
    if not TableFound or not TableActive or not EmployeeFound then
    begin
      Inc(Attempt.Failures);
      if Attempt.Failures >= PairingMaxFailures then
        Attempt.BlockedUntil := Unix + PairingBlockSeconds;
      FRepository.SaveAttempt(AttemptKey, AOrigin, Attempt);
      FRepository.AuditAttendance('tablet.attendance.start', 'denied', Identity_.CompanyId,
        Identity_.EstablishmentId, Identity_.TerminalId, '', ARequestId, AOrigin, Unix);
      // Resposta única: não revela se o funcionário, o PIN ou a mesa existem.
      if TableFound and not TableActive then
        raise EAttendanceRejected.Create('table_inactive');
      raise EAttendanceRejected.Create('invalid_credentials');
    end;
    FRepository.ClearAttempt(AttemptKey, AOrigin);
    // Migração autenticada: o PIN antigo só é convertido depois de o Argon2id confirmar o valor.
    if LegacyMatch and (PinHmac <> '') then
      FRepository.SavePinHmac(EmployeeId, PinHmac, Now, Unix);
    FRepository.EndStaleSessions(Identity_.TerminalId, Now);
    if FRepository.FindActiveSession(Identity_.TerminalId, Session) then
    begin
      if Session.TableId = TableId then
      begin
        if Session.EmployeeId <> EmployeeId then
          // Outro funcionário assume a mesma mesa: a sessão anterior termina e a nova nasce.
          FRepository.EndSession(Session.Id, Now, 'assumed')
        else
        begin
          // Reenvio idempotente do mesmo garçom na mesma mesa.
          FRepository.AuditAttendance('tablet.attendance.start', 'success', Identity_.CompanyId,
            Identity_.EstablishmentId, Identity_.TerminalId, EmployeeId, ARequestId, AOrigin, Unix);
          Result := Session;
          FWork.Commit;
          Exit;
        end;
      end
      else
      begin
        FRepository.EndSession(Session.Id, Now, 'switched');
        FRepository.AuditAttendance('tablet.attendance.switch', 'success', Identity_.CompanyId,
          Identity_.EstablishmentId, Identity_.TerminalId, Session.EmployeeId, ARequestId, AOrigin, Unix);
      end;
    end;
    // A comanda de salão da mesa: a aberta continua (o garçom assume) ou uma nova é aberta.
    OrderId := FOrders.CurrentTableOrder(Identity_.EstablishmentId, TableId);
    if OrderId = '' then
    begin
      Order := Default(TOrder);
      Order.Id := NewId;
      Order.CompanyId := Identity_.CompanyId;
      Order.EstablishmentId := Identity_.EstablishmentId;
      Order.Channel := 'salon';
      Order.TableId := TableId;
      Order.ServiceFeeBps := FOrders.ServiceFeeBps(Identity_.EstablishmentId);
      Order.Status := osOpen;
      Order.EstimatedMinutes := -1;
      Order.BusinessDate := LocalBusinessDate;
      Order.Number := FOrders.NextNumber(Identity_.EstablishmentId, Order.BusinessDate);
      Order.OpenedBy := EmployeeId;
      Order.AttendantId := EmployeeId;
      Order.OpenedAt := Now;
      Order.Version := 1;
      try
        FOrders.Insert(Order);
        OrderId := Order.Id;
      except
        on E: EOrderConflict do
        begin
          // Outro garçom/terminal abriu a mesa ao mesmo tempo: usa a comanda dele.
          if E.Message <> 'table_occupied' then
            raise;
          OrderId := FOrders.CurrentTableOrder(Identity_.EstablishmentId, TableId);
          if OrderId = '' then
            raise EOrderConflict.Create('attendance_changed');
        end;
      end;
    end;
    if not FOrders.Lock(Identity_.EstablishmentId, OrderId) or
      not FOrders.Find(Identity_.EstablishmentId, OrderId, True, Order) then
      raise EOrderConflict.Create('attendance_changed');
    if (Order.Channel <> 'salon') or (Order.TableId <> TableId) then
      raise EOrderConflict.Create('attendance_changed');
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('attendance_closed');
    if Order.AttendantId <> EmployeeId then
    begin
      // Comanda existente: registra o funcionário responsável (rastreabilidade da gorjeta).
      Order.AttendantId := EmployeeId;
      Inc(Order.Version);
      FOrders.Update(Order);
    end;
    Result.Id := NewId;
    Result.CompanyId := Identity_.CompanyId;
    Result.EstablishmentId := Identity_.EstablishmentId;
    Result.TerminalId := Identity_.TerminalId;
    Result.TableId := TableId;
    Result.TableIdentification := TableIdentification;
    Result.RoomName := RoomName;
    Result.EmployeeId := EmployeeId;
    Result.EmployeeName := EmployeeName;
    Result.OrderId := Order.Id;
    Result.OrderNumber := Order.Number;
    Result.Status := TOrderRules.StatusText(Order.Status);
    Result.OpenedAt := Now;
    FRepository.InsertSession(Result);
    FRepository.AuditAttendance('tablet.attendance.start', 'success', Identity_.CompanyId,
      Identity_.EstablishmentId, Identity_.TerminalId, EmployeeId, ARequestId, AOrigin, Unix);
    ACreated := True;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalUseCase.PairAs(const ACode, APlatform, AModel, ARequestId, AOrigin, AKind: string;
  out ASecret: string): TTerminalIdentity;
var
  Code, Now, Rejection, Blocker, CleanPlatform, CleanModel, ExpiresAt: string;
  Unix: Int64;
  Attempt: TLoginAttempt;
  Row: TPairingCodeRow;

  function Sanitized(const AText: string; const AMax: Integer): string;
  var
    C: Char;
  begin
    Result := '';
    for C in Trim(AText) do
      if (Ord(C) >= 32) and (Result.Length < AMax) then
        Result := Result + C;
  end;

begin
  ASecret := '';
  Row := Default(TPairingCodeRow);
  Code := TTerminalRules.NormalizeCode(ACode);
  FWork.BeginTransaction;
  try
    Unix := FClock.UnixSeconds;
    Now := UtcNowText;
    Attempt := FRepository.ReadAttempt(PairingKey, AOrigin);
    if Attempt.BlockedUntil > Unix then
    begin
      FRepository.AuditTablet('tablet.pair', 'limited', '', '', '', ARequestId, AOrigin, Unix);
      raise EPairingThrottled.Create(Attempt.BlockedUntil - Unix);
    end;
    if (Attempt.WindowStart = 0) or (Unix - Attempt.WindowStart >= PairingWindowSeconds) then
    begin
      Attempt.WindowStart := Unix;
      Attempt.Failures := 0;
      Attempt.BlockedUntil := 0;
    end;
    // A linha do código fica travada: dois tablets com o mesmo código não pareiam juntos.
    Rejection := '';
    if (Code = '') or not FRepository.FindCode(SecretHash(Code), Row) or (Row.CancelledAt <> '') then
      Rejection := 'pairing_code_invalid'
    else if Row.ConsumedAt <> '' then
      Rejection := 'pairing_code_used'
    else if Row.ExpiresAt <= Now then
      Rejection := 'pairing_code_expired';
    if Rejection <> '' then
    begin
      Inc(Attempt.Failures);
      if Attempt.Failures >= PairingMaxFailures then
        Attempt.BlockedUntil := Unix + PairingBlockSeconds;
      FRepository.SaveAttempt(PairingKey, AOrigin, Attempt);
      FRepository.AuditTablet('tablet.pair', 'denied', '', '', Row.TerminalId, ARequestId, AOrigin, Unix);
      raise EPairingRejected.Create(Rejection);
    end;
    // Código correto, mas o terminal ou a mesa foram inativados depois de gerá-lo.
    Blocker := FRepository.PairingBlocker(Row.TerminalId, AKind);
    if Blocker <> '' then
    begin
      FRepository.AuditTablet('tablet.pair', 'denied', '', '', Row.TerminalId, ARequestId, AOrigin, Unix);
      raise EPairingRejected.Create(Blocker);
    end;
    if not FRepository.ConsumeCode(Row.Id, Now) then
      raise EPairingRejected.Create('pairing_code_used');
    // Reparear: a credencial anterior (outro aparelho ou reinstalação) deixa de valer.
    FRepository.RevokeCredentials(Row.TerminalId, Now, '', 'repaired');
    ASecret := FTokens.NewToken;
    ExpiresAt := '';
    if AKind = 'display' then
      ExpiresAt := AddDaysText(Now, FRepository.PanelCredentialDays(Row.TerminalId));
    FRepository.InsertCredential(NewId, Row.TerminalId, SecretHash(ASecret), Now, ExpiresAt);
    FRepository.Touch(Row.TerminalId, Now);
    // O pareamento não altera o nome escolhido no gerenciamento, inclusive em cadastros legados.
    CleanPlatform := Sanitized(APlatform, 40);
    CleanModel := Sanitized(AModel, 80);
    FRepository.SaveDeviceMetadata(Row.TerminalId, CleanPlatform, CleanModel);
    FRepository.ClearAttempt(PairingKey, AOrigin);
    if not FRepository.Identify(SecretHash(ASecret), AKind, UtcNowText, Result) then
      raise EPairingRejected.Create('terminal_inactive');
    FRepository.AuditTablet('tablet.pair', 'success', Result.CompanyId, Result.EstablishmentId, Result.TerminalId,
      ARequestId, AOrigin, Unix);
    FWork.Commit;
  except
    on E: Exception do
    begin
      ASecret := '';
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalUseCase.IdentityKind(const ASecret, AKind: string;
  out AIdentity: TTerminalIdentity): Boolean;
begin
  Result := TTerminalRules.ValidSecret(ASecret) and
    FRepository.Identify(SecretHash(ASecret), AKind, UtcNowText, AIdentity);
end;

function TTableTerminalUseCase.Identity(const ASecret: string; out AIdentity: TTerminalIdentity): Boolean;
begin
  Result := IdentityKind(ASecret, 'tablet', AIdentity);
end;

function TTableTerminalUseCase.CurrentAs(const ASecret, ARequestId, AOrigin, AKind: string): TTerminalIdentity;
var
  Now: string;
begin
  FWork.BeginTransaction;
  try
    if not IdentityKind(ASecret, AKind, Result) then
      raise ETerminalDenied.Create('invalid_terminal');
    Now := UtcNowText;
    if TTerminalRules.TouchDue(Result.LastSeenAt, Now) then
    begin
      FRepository.Touch(Result.TerminalId, Now);
      Result.LastSeenAt := Now;
    end;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalUseCase.Current(const ASecret, ARequestId, AOrigin: string): TTerminalIdentity;
begin
  Result := CurrentAs(ASecret, ARequestId, AOrigin, 'tablet');
end;

// Abre a transação e devolve a filial/empresa da credencial (401 se não vale mais).
function TTableTerminalUseCase.BeginTablet(const ASecret: string): TRecordScope;
var
  Identity_: TTerminalIdentity;
begin
  Identity_ := BeginTabletIdentity(ASecret);
  Result.CompanyId := Identity_.CompanyId;
  Result.EstablishmentId := Identity_.EstablishmentId;
end;

function TTableTerminalUseCase.BeginTabletIdentity(const ASecret: string): TTerminalIdentity;
begin
  FWork.BeginTransaction;
  try
    if not Identity(ASecret, Result) then
      raise ETerminalDenied.Create('invalid_terminal');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalUseCase.SalonMenu(const AScope: TRecordScope; const AAt: string): TArray<TMenuViewItem>;
var
  Rows: TArray<TMenuViewItem>;
  Keys: TArray<string>;
  I: Integer;
begin
  Rows := FCatalog.MenuView(AScope.CompanyId, AScope.EstablishmentId, 'salon', AAt);
  SetLength(Keys, Length(Rows));
  for I := 0 to High(Rows) do
    Keys[I] := Rows[I].ProductId;
  Result := nil;
  for I in TTerminalRules.FirstOccurrences(Keys) do
    Result := Result + [Rows[I]];
end;

// Confirmar (visto) ou resolver: a linha fica travada; outro funcionário que agiu antes vence
// (409 service_request_closed para quem chegou depois).
function TTableTerminalUseCase.ChangeRequest(const AToken, AEstablishmentId, AId, AAction, ARequestId,
  AOrigin: string): TServiceRequest;
var
  Context: TAccessContext;
  Request: TServiceRequest;
  Next: string;
begin
  Context := Start(AToken, AEstablishmentId, 'service_requests.write', ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) or not FRepository.LockRequest(Context.Scope.EstablishmentId, LowerCase(AId)) or
      not FRepository.FindRequest(Context.Scope.EstablishmentId, LowerCase(AId), Request) then
      raise ERecordNotFound.Create('not_found');
    Next := TTerminalRules.RequestTransition(Request.Status, AAction);
    if Next = '' then
      raise ETerminalConflict.Create('service_request_closed');
    FRepository.SaveRequestStatus(Request.Id, Next, Context.Identity.UserId, UtcNowText);
    FRecords.Audit('service_requests.' + AAction, Request.Id, Context);
    if not FRepository.FindRequest(Context.Scope.EstablishmentId, Request.Id, Result) then
      raise ERecordNotFound.Create('not_found');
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
