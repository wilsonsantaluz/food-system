unit RhemAliceFood.Application.SelfService.Services;

// Autoatendimento (Floor, ADR-0028): terminais (tablets e painéis), pareamento, atendimento da
// mesa, cardápio do tablet e chamados. Um serviço coeso; cada operação abre e fecha a própria
// transação (Start/Fail: negações de pareamento e de atendimento são auditadas e confirmadas).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Domain.Floor.Entities;


type
  TSelfServiceService = class
  strict private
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
    function ActiveTabs(const AIdentity: TTerminalIdentity; out ASession: TAttendanceSession): TTableTabs;
    procedure BindTab(const ASession: TAttendanceSession; const AOrderId: string;
      const AAlreadyAsked: Boolean);
    function StartAttendance(const ASecret, APin, ATableCode, ARequestId, AOrigin: string;
      out ACreated: Boolean): TAttendanceSession;
  public
    // AOrders/AImages: só as rotas do cardápio do tablet os usam (Fase 9.3).
    constructor Create(const AWork: IUnitOfWork; const ARepository: ITableTerminalRepository;
      const ARecords: IScopeDirectory; const ACatalog: ICatalogViews; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
      const ATokens: ITokenGenerator; const AClock: IClock; const AOrders: IOrderRepository = nil;
      const AImages: IImageStore = nil; const AHasher: IPasswordHasher = nil;
      const APinKey: IPinLookupKey = nil);
    destructor Destroy; override;
    function Current(const ASecret, ARequestId, AOrigin: string): TTerminalIdentity;
    function AcknowledgeServiceRequest(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TServiceRequest;
    function AddTerminal(const ACaller: TCaller; const AEstablishmentId: string; const AName: string; const AActive: Boolean; const AKind: string = 'tablet'): TTableTerminal;
    procedure AuthorizeBackup(const ACaller: TCaller; const AEstablishmentId: string);
    procedure AuthorizeDeployment(const ACaller: TCaller; const AEstablishmentId: string);
    function CancelServiceRequest(const ACaller: TCaller; const ASecret: string; const AId: string): TServiceRequest;
    function CreateServiceRequest(const ACaller: TCaller; const ASecret: string; const AKind: string; const AAttendanceId, ATabCode: string; out ACreated: Boolean): TServiceRequest;
    // Confere o código digitado no tablet: livre, em uso, inativo ou desconhecido (com sugestões). Nunca
    // devolve dados da comanda de outro cliente.
    function CheckTabCard(const ACaller: TCaller; const ASecret, ACode: string): TTabCardCheck;
    function GeneratePairingCode(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TPairingCode;
    function GenerateTableCode(const ACaller: TCaller; const AEstablishmentId: string; const ATableId: string): TTableCode;
    function GetCurrentDisplay(const ACaller: TCaller; const ASecret: string): TTerminalIdentity;
    function GetCurrentTerminal(const ACaller: TCaller; const ASecret: string): TTerminalIdentity;
    function GetDisplayLogo(const ACaller: TCaller; const ASecret: string; out AMediaType: string): TBytes;
    function GetTableSession(const ACaller: TCaller; const ASecret: string): TTabletSessionState;
    function GetTabletLogo(const ACaller: TCaller; const ASecret: string; out AMediaType: string): TBytes;
    function GetTabletMenu(const ACaller: TCaller; const ASecret: string): TTabletMenu;
    function GetTabletProductImage(const ACaller: TCaller; const ASecret: string; const AImageId: string; const AIfNoneMatch: string; out AMediaType: string; out AETag: string; out ANotModified: Boolean): TBytes;
    function GetTabletProductOptions(const ACaller: TCaller; const ASecret: string; const AProductId: string): TArray<TOptionGroup>;
    function GetTabletSettings(const ACaller: TCaller; const AEstablishmentId: string): Boolean;
    function GetTerminal(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TTableTerminal;
    function IdentifyTabletCustomer(const ACaller: TCaller; const ASecret: string; const ACpf: string): Boolean;
    function ListServiceRequests(const ACaller: TCaller; const AEstablishmentId: string; const AOpenOnly: Boolean): TArray<TServiceRequest>;
    function ListTabletRequests(const ACaller: TCaller; const ASecret: string): TArray<TServiceRequest>;
    function ListTerminals(const ACaller: TCaller; const AEstablishmentId: string; const AQuery: TTerminalListQuery; out ATotal: Int64): TArray<TTableTerminal>;
    function PairDisplay(const ACaller: TCaller; const ACode: string; const APlatform: string; const AModel: string; out ASecret: string): TTerminalIdentity;
    function PairTerminal(const ACaller: TCaller; const ACode: string; const APlatform: string; const AModel: string; out ASecret: string): TTerminalIdentity;
    procedure RemoveTerminal(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AExpectedVersion: Integer);
    function ResolveServiceRequest(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TServiceRequest;
    function RevokeTerminal(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TTableTerminal;
    function SaveTabletSettings(const ACaller: TCaller; const AEstablishmentId: string; const ASelfOpen: Boolean): Boolean;
    procedure SkipTabletCustomer(const ACaller: TCaller; const ASecret: string);
    function StartTableSession(const ACaller: TCaller; const ASecret: string; const APin: string; const ATableCode: string; out ACreated: Boolean): TAttendanceSession;
    // Várias comandas na mesa: o mesmo tablet lista, abre e troca de comanda.
    function ListTableTabs(const ACaller: TCaller; const ASecret: string): TTableTabs;
    function OpenTableTab(const ACaller: TCaller; const ASecret, AName, APin: string): TTableTabs;
    function SelectTableTab(const ACaller: TCaller; const ASecret, AOrderId: string): TTableTabs;
    function UpdateTerminal(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AName: string; const AActive: Boolean; const AExpectedVersion: Integer): TTableTerminal;
  end;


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

{ TSelfServiceService }

constructor TSelfServiceService.Create(const AWork: IUnitOfWork; const ARepository: ITableTerminalRepository;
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

destructor TSelfServiceService.Destroy;
begin
  inherited;
end;

procedure TSelfServiceService.Fail(const E: Exception);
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

function TSelfServiceService.Start(const AToken, AEstablishmentId, APermission, ARequestId,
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

function TSelfServiceService.Load(const AContext: TAccessContext; const AId: string): TTableTerminal;
begin
  if not IsCanonicalId(LowerCase(AId)) or
    not FRepository.Find(AContext.Scope.EstablishmentId, LowerCase(AId), UtcNowText, Result) then
    raise ERecordNotFound.Create('not_found');
end;

procedure TSelfServiceService.LockOrFail(const AContext: TAccessContext; const AId: string);
begin
  if not IsCanonicalId(LowerCase(AId)) or not FRepository.Lock(AContext.Scope.EstablishmentId, LowerCase(AId)) then
    raise ERecordNotFound.Create('not_found');
end;

procedure TSelfServiceService.ValidateFields(const AContext: TAccessContext; const AName: string);
begin
  if Trim(AName) = '' then
    raise EDomainValidation.Create('required_field:name');
  if Length(Trim(AName)) > 60 then
    raise EDomainValidation.Create('invalid_field:name');
end;

function TSelfServiceService.StartAttendance(const ASecret, APin, ATableCode, ARequestId, AOrigin: string;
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

function TSelfServiceService.PairAs(const ACode, APlatform, AModel, ARequestId, AOrigin, AKind: string;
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

function TSelfServiceService.IdentityKind(const ASecret, AKind: string;
  out AIdentity: TTerminalIdentity): Boolean;
begin
  Result := TTerminalRules.ValidSecret(ASecret) and
    FRepository.Identify(SecretHash(ASecret), AKind, UtcNowText, AIdentity);
end;

function TSelfServiceService.Identity(const ASecret: string; out AIdentity: TTerminalIdentity): Boolean;
begin
  Result := IdentityKind(ASecret, 'tablet', AIdentity);
end;

function TSelfServiceService.CurrentAs(const ASecret, ARequestId, AOrigin, AKind: string): TTerminalIdentity;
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

function TSelfServiceService.Current(const ASecret, ARequestId, AOrigin: string): TTerminalIdentity;
begin
  Result := CurrentAs(ASecret, ARequestId, AOrigin, 'tablet');
end;

// Abre a transação e devolve a filial/empresa da credencial (401 se não vale mais).
function TSelfServiceService.BeginTablet(const ASecret: string): TRecordScope;
var
  Identity_: TTerminalIdentity;
begin
  Identity_ := BeginTabletIdentity(ASecret);
  Result.CompanyId := Identity_.CompanyId;
  Result.EstablishmentId := Identity_.EstablishmentId;
end;

function TSelfServiceService.BeginTabletIdentity(const ASecret: string): TTerminalIdentity;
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

function TSelfServiceService.SalonMenu(const AScope: TRecordScope; const AAt: string): TArray<TMenuViewItem>;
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
function TSelfServiceService.ChangeRequest(const AToken, AEstablishmentId, AId, AAction, ARequestId,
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

function TSelfServiceService.AcknowledgeServiceRequest(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TServiceRequest;
begin
  Result := ChangeRequest(ACaller.Token, AEstablishmentId, AId, 'acknowledge', ACaller.RequestId, ACaller.Origin);
end;

function TSelfServiceService.AddTerminal(const ACaller: TCaller; const AEstablishmentId: string; const AName: string; const AActive: Boolean; const AKind: string): TTableTerminal;
var
  Context: TAccessContext;
  Terminal: TTableTerminal;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'terminals.write', ACaller.RequestId, ACaller.Origin);
  try
    if (AKind <> 'tablet') and (AKind <> 'display') then
      raise EDomainValidation.Create('invalid_field:kind');
    ValidateFields(Context, AName);
    Terminal := Default(TTableTerminal);
    Terminal.Id := NewId;
    Terminal.CompanyId := Context.Scope.CompanyId;
    Terminal.EstablishmentId := Context.Scope.EstablishmentId;
    // A mesa não faz parte do cadastro (Fase 9.9): vem sempre da sessão iniciada pelo garçom.
    Terminal.TableId := '';
    Terminal.Nickname := Trim(AName);
    Terminal.AutoName := False;
    Terminal.Name := Terminal.Nickname;
    Terminal.Kind := AKind;
    Terminal.Active := AActive;
    Terminal.Version := 1;
    Terminal.UpdatedAt := UtcNowText;
    FRepository.Insert(Terminal);
    FRecords.Audit('terminals.create', Terminal.Id, Context);
    Result := Load(Context, Terminal.Id);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TSelfServiceService.AuthorizeBackup(const ACaller: TCaller; const AEstablishmentId: string);
begin
  Start(ACaller.Token, AEstablishmentId, 'users.write', ACaller.RequestId, ACaller.Origin);
  try
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TSelfServiceService.AuthorizeDeployment(const ACaller: TCaller; const AEstablishmentId: string);
begin
  Start(ACaller.Token, AEstablishmentId, 'terminals.read', ACaller.RequestId, ACaller.Origin);
  try
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.CancelServiceRequest(const ACaller: TCaller; const ASecret: string; const AId: string): TServiceRequest;
var
  Identity_: TTerminalIdentity;
  Request: TServiceRequest;
  Next: string;
begin
  Identity_ := BeginTabletIdentity(ASecret);
  try
    // Chamado de outra mesa (ou filial) não existe para este tablet.
    if not IsCanonicalId(LowerCase(AId)) or not FRepository.LockRequest(Identity_.EstablishmentId, LowerCase(AId)) or
      not FRepository.FindRequest(Identity_.EstablishmentId, LowerCase(AId), Request) or
      (Request.TableId <> Identity_.TableId) then
      raise ERecordNotFound.Create('not_found');
    Next := TTerminalRules.RequestTransition(Request.Status, 'cancel');
    if Next = '' then
      raise ETerminalConflict.Create('service_request_not_pending');
    FRepository.SaveRequestStatus(Request.Id, Next, '', UtcNowText);
    FRepository.AuditTablet('tablet.service_requests.cancel', 'success', Identity_.CompanyId,
      Identity_.EstablishmentId, Identity_.TerminalId, ACaller.RequestId, ACaller.Origin, FClock.UnixSeconds);
    if not FRepository.FindRequest(Identity_.EstablishmentId, Request.Id, Result) then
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

function TSelfServiceService.CreateServiceRequest(const ACaller: TCaller; const ASecret: string; const AKind: string; const AAttendanceId, ATabCode: string; out ACreated: Boolean): TServiceRequest;
var
  Identity_: TTerminalIdentity;
  Request: TServiceRequest;
  Attendance, Current, Key: string;
  Card: TTabCardRef;
begin
  ACreated := False;
  if FOrders = nil then
    raise ENotSupportedException.Create('tablet_requests_not_configured');
  if not TTerminalRules.ValidRequestKind(AKind) then
    raise EDomainValidation.Create('invalid_field:kind');
  Attendance := LowerCase(AAttendanceId);
  if (Attendance <> '') and not IsCanonicalId(Attendance) then
    raise EDomainValidation.Create('invalid_field:attendance_id');
  Identity_ := BeginTabletIdentity(ASecret);
  try
    if Identity_.TableId = '' then
      raise ETerminalConflict.Create('attendance_required');
    // O terminal fica travado: dois toques simultâneos não criam dois chamados.
    if not FRepository.Lock(Identity_.EstablishmentId, Identity_.TerminalId) then
      raise ETerminalDenied.Create('invalid_terminal');
    Key := TTabCardRules.Key(ATabCode);
    if AKind <> 'bill' then
      Key := '';
    if Key <> '' then
    begin
      // Cartão-comanda: a conta é da comanda do código, em qualquer mesa; ela vem para a mesa do tablet.
      Card := FOrders.ResolveTabCard(Identity_.EstablishmentId, Key);
      if not Card.Found then
        raise ETabCardRejected.Create('tab_card_unknown',
          TTabCardRules.Suggest(Key, FOrders.ActiveTabCodes(Identity_.EstablishmentId)));
      if not Card.Active then
        raise ETabCardRejected.Create('tab_card_inactive', nil);
      if Card.OpenOrderId = '' then
        raise ETerminalConflict.Create('attendance_required');
      Current := Card.OpenOrderId;
      if not FOrders.Lock(Identity_.EstablishmentId, Current) then
        raise ETerminalConflict.Create('attendance_changed');
      FOrders.MoveToTable(Identity_.EstablishmentId, Current, Identity_.TableId);
    end
    else if FOrders.TabCardsInUse(Identity_.EstablishmentId) then
    begin
      // Com cartões a comanda é a do código: só a conta o exige; garçom e ajuda são da mesa.
      if AKind = 'bill' then
        raise EDomainValidation.Create('required_field:tab_code');
      Current := '';
    end
    else
    begin
      Current := Identity_.AttendanceId;
      if Current = '' then
        Current := FOrders.CurrentTableOrder(Identity_.EstablishmentId, Identity_.TableId);
      if Attendance <> Current then
        raise ETerminalConflict.Create('attendance_changed');
      if (AKind = 'bill') and (Current = '') then
        raise ETerminalConflict.Create('attendance_required');
    end;
    if FRepository.FindOpenRequest(Identity_.EstablishmentId, Identity_.TableId, AKind, Current, Result) then
    begin
      FWork.Commit;
      Exit;
    end;
    Request := Default(TServiceRequest);
    Request.Id := NewId;
    Request.CompanyId := Identity_.CompanyId;
    Request.EstablishmentId := Identity_.EstablishmentId;
    Request.TableId := Identity_.TableId;
    Request.TerminalId := Identity_.TerminalId;
    Request.OrderId := Current;
    Request.Kind := AKind;
    Request.Status := 'pending';
    Request.CreatedAt := UtcNowText;
    FRepository.InsertRequest(Request);
    FRepository.AuditTablet('tablet.service_requests.' + AKind, 'success', Identity_.CompanyId,
      Identity_.EstablishmentId, Identity_.TerminalId, ACaller.RequestId, ACaller.Origin, FClock.UnixSeconds);
    if not FRepository.FindRequest(Identity_.EstablishmentId, Request.Id, Result) then
      raise ERecordNotFound.Create('not_found');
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

function TSelfServiceService.CheckTabCard(const ACaller: TCaller; const ASecret, ACode: string): TTabCardCheck;
var
  Identity_: TTerminalIdentity;
  Key: string;
  Card: TTabCardRef;
begin
  if FOrders = nil then
    raise ENotSupportedException.Create('tablet_requests_not_configured');
  Result := Default(TTabCardCheck);
  Key := TTabCardRules.Key(ACode);
  if Length(ACode) > TTabCardRules.MaxCodeLength * 2 then
    Key := '';
  Identity_ := BeginTabletIdentity(ASecret);
  try
    Card := Default(TTabCardRef);
    if Key <> '' then
      Card := FOrders.ResolveTabCard(Identity_.EstablishmentId, Key);
    if not Card.Found then
    begin
      Result.State := tcUnknown;
      Result.Suggestions := TTabCardRules.Suggest(Key, FOrders.ActiveTabCodes(Identity_.EstablishmentId));
    end
    else
    begin
      Result.Code := Card.Code;
      if not Card.Active then
        Result.State := tcInactive
      else if Card.OpenOrderId <> '' then
        Result.State := tcInUse
      else
        Result.State := tcFree;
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

function TSelfServiceService.GeneratePairingCode(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TPairingCode;
var
  Context: TAccessContext;
  Terminal: TTableTerminal;
  Now: string;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'terminals.write', ACaller.RequestId, ACaller.Origin);
  try
    LockOrFail(Context, AId);
    Terminal := Load(Context, AId);
    if not Terminal.Active then
      raise ETerminalConflict.Create('terminal_inactive');
    if not Terminal.TableActive then
      raise ETerminalConflict.Create('table_inactive');
    Now := UtcNowText;
    // Um código válido por terminal: o novo substitui os anteriores. A credencial atual continua
    // valendo até o código ser usado (reparear não derruba o tablet antes da troca).
    FRepository.CancelCodes(Terminal.Id, Now);
    Result.Code := TTerminalRules.CodeFromRandom(FTokens.NewToken);
    Result.ExpiresAt := TTerminalRules.AddSeconds(Now, PairingCodeSeconds);
    FRepository.InsertCode(NewId, Terminal.Id, SecretHash(Result.Code), Result.ExpiresAt, Context.Identity.UserId, Now);
    FRecords.Audit('terminals.pairing_code', Terminal.Id, Context);
    Result.Terminal := Load(Context, Terminal.Id);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.GenerateTableCode(const ACaller: TCaller; const AEstablishmentId: string; const ATableId: string): TTableCode;
var
  Context: TAccessContext;
  TableId: string;
  TableActive: Boolean;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'floor.write', ACaller.RequestId, ACaller.Origin);
  try
    TableId := LowerCase(ATableId);
    Result := Default(TTableCode);
    if not IsCanonicalId(TableId) or
      not FRepository.TableDetails(Context.Scope.EstablishmentId, TableId, Result.TableIdentification,
        Result.RoomName, TableActive) then
      raise ERecordNotFound.Create('not_found');
    if not TableActive then
      raise ETerminalConflict.Create('table_inactive');
    // O código é o identificador já cadastrado da mesa; não há geração nem alteração.
    Result.Code := Result.TableIdentification;
    Result.TableId := TableId;
    Result.CreatedAt := UtcNowText;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.GetCurrentDisplay(const ACaller: TCaller; const ASecret: string): TTerminalIdentity;
begin
  Result := CurrentAs(ASecret, ACaller.RequestId, ACaller.Origin, 'display');
end;

function TSelfServiceService.GetCurrentTerminal(const ACaller: TCaller; const ASecret: string): TTerminalIdentity;
begin
  Result := Current(ASecret, ACaller.RequestId, ACaller.Origin);
end;

function TSelfServiceService.GetDisplayLogo(const ACaller: TCaller; const ASecret: string; out AMediaType: string): TBytes;
var
  Identity_: TTerminalIdentity;
begin
  FWork.BeginTransaction;
  try
    if not IdentityKind(ASecret, 'display', Identity_) then
      raise ETerminalDenied.Create('invalid_terminal');
    if not FRepository.ReadLogo(Identity_.CompanyId, AMediaType, Result) then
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

function TSelfServiceService.GetTableSession(const ACaller: TCaller; const ASecret: string): TTabletSessionState;
var
  Identity_: TTerminalIdentity;
  Now: string;
begin
  Identity_ := BeginTabletIdentity(ASecret);
  try
    Result := Default(TTabletSessionState);
    Now := UtcNowText;
    // Comanda paga/encerrada libera o aparelho; a sessão ativa é a única que vale.
    FRepository.EndStaleSessions(Identity_.TerminalId, Now);
    if not FRepository.FindActiveSession(Identity_.TerminalId, Result.Session) then
    begin
      Result.Session := Default(TAttendanceSession);
      // Fase 9.9: sem sessão válida nenhuma operação de consumidor é liberada; terminais
      // legados com mesa fixa também precisam do PIN do garçom e do código da mesa.
      Result.Required := True;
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

function TSelfServiceService.GetTabletLogo(const ACaller: TCaller; const ASecret: string; out AMediaType: string): TBytes;
var
  Identity_: TTerminalIdentity;
begin
  FWork.BeginTransaction;
  try
    if not Identity(ASecret, Identity_) then
      raise ETerminalDenied.Create('invalid_terminal');
    if not FRepository.ReadLogo(Identity_.CompanyId, AMediaType, Result) then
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

function TSelfServiceService.GetTabletMenu(const ACaller: TCaller; const ASecret: string): TTabletMenu;
var
  Scope: TRecordScope;
begin
  Scope := BeginTablet(ASecret);
  try
    Result.At := UtcNowText;
    Result.Items := SalonMenu(Scope, Result.At);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.GetTabletProductImage(const ACaller: TCaller; const ASecret: string; const AImageId: string; const AIfNoneMatch: string; out AMediaType: string; out AETag: string; out ANotModified: Boolean): TBytes;
var
  Scope: TRecordScope;
  Item: TMenuViewItem;
  Image: TProductImage;
  Found: Boolean;
begin
  if FImages = nil then
    raise ENotSupportedException.Create('tablet_images_not_configured');
  Scope := BeginTablet(ASecret);
  try
    Found := False;
    if IsCanonicalId(LowerCase(AImageId)) then
      for Item in SalonMenu(Scope, UtcNowText) do
        if Item.ImageId = LowerCase(AImageId) then
        begin
          Found := True;
          Break;
        end;
    if not Found or not FCatalog.FindImage(Scope.CompanyId, LowerCase(AImageId), Image) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
  AMediaType := Image.MediaType;
  AETag := '"' + Image.Sha256 + '"';
  ANotModified := TTerminalRules.ETagMatches(AIfNoneMatch, AETag);
  if ANotModified then
    Result := nil
  else
    Result := FImages.Load(Image.Id);
end;

function TSelfServiceService.GetTabletProductOptions(const ACaller: TCaller; const ASecret: string; const AProductId: string): TArray<TOptionGroup>;
var
  Scope: TRecordScope;
  Item: TMenuViewItem;
  Menu: TArray<TMenuViewItem>;
  Found: Boolean;
  G, O: Integer;
begin
  if FOrders = nil then
    raise ENotSupportedException.Create('tablet_options_not_configured');
  Scope := BeginTablet(ASecret);
  try
    Found := False;
    Menu := SalonMenu(Scope, UtcNowText);
    if IsCanonicalId(LowerCase(AProductId)) then
      for Item in Menu do
        if (Item.ProductId = LowerCase(AProductId)) and Item.HasPrice then
        begin
          Found := True;
          Break;
        end;
    if not Found then
      raise ERecordNotFound.Create('not_found');
    Result := FOrders.OptionGroups(Scope.CompanyId, LowerCase(AProductId));
    // Fase 9.4: sabores de grupo 'average' levam o preço vigente do produto no salão (o preço do
    // item é a média; o envio recalcula com as mesmas regras do Desktop).
    for G := 0 to High(Result) do
      if Result[G].Pricing = 'average' then
        for O := 0 to High(Result[G].Options) do
          for Item in Menu do
            if (Item.ProductId = Result[G].Options[O].ProductId) and Item.HasPrice then
            begin
              Result[G].Options[O].HasPrice := True;
              Result[G].Options[O].PriceCents := Item.AmountCents;
              Break;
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

function TSelfServiceService.GetTabletSettings(const ACaller: TCaller; const AEstablishmentId: string): Boolean;
var
  Context: TAccessContext;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'terminals.read', ACaller.RequestId, ACaller.Origin);
  try
    Result := FRepository.ReadSelfOpen(Context.Scope.EstablishmentId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.GetTerminal(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TTableTerminal;
var
  Context: TAccessContext;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'terminals.read', ACaller.RequestId, ACaller.Origin);
  try
    Result := Load(Context, AId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.IdentifyTabletCustomer(const ACaller: TCaller; const ASecret: string; const ACpf: string): Boolean;
const
  CustomerKey = 'tablet.cpf';
var
  Identity_: TTerminalIdentity;
  Session: TAttendanceSession;
  Order: TOrder;
  Contact: TCustomerContact;
  Digits, Now, AttemptKey: string;
  C: Char;
  Unix: Int64;
  Attempt: TLoginAttempt;
begin
  Result := False;
  FWork.BeginTransaction;
  try
    Unix := FClock.UnixSeconds;
    Now := UtcNowText;
    if not Identity(ASecret, Identity_) then
      raise ETerminalDenied.Create('invalid_terminal');
    if not FRepository.FindActiveSession(Identity_.TerminalId, Session) then
      raise ETerminalConflict.Create('attendance_required');
    // Limite por terminal e IP: o CPF não vira oráculo de cadastro.
    AttemptKey := CustomerKey + ':' + Identity_.TerminalId;
    Attempt := FRepository.ReadAttempt(AttemptKey, ACaller.Origin);
    if Attempt.BlockedUntil > Unix then
    begin
      FRepository.AuditTablet('tablet.customer', 'limited', Identity_.CompanyId,
        Identity_.EstablishmentId, Identity_.TerminalId, ACaller.RequestId, ACaller.Origin, Unix);
      raise EAttendanceThrottled.Create(Attempt.BlockedUntil - Unix);
    end;
    if (Attempt.WindowStart = 0) or (Unix - Attempt.WindowStart >= PairingWindowSeconds) then
    begin
      Attempt.WindowStart := Unix;
      Attempt.Failures := 0;
      Attempt.BlockedUntil := 0;
    end;
    Digits := '';
    for C in ACpf do
      if CharInSet(C, ['0'..'9']) then
        Digits := Digits + C;
    if (Length(Digits) <> 11) or not TOrderRules.ValidCustomerDocument(Digits) then
    begin
      Inc(Attempt.Failures);
      if Attempt.Failures >= PairingMaxFailures then
        Attempt.BlockedUntil := Unix + PairingBlockSeconds;
      FRepository.SaveAttempt(AttemptKey, ACaller.Origin, Attempt);
      FRepository.AuditTablet('tablet.customer', 'denied', Identity_.CompanyId,
        Identity_.EstablishmentId, Identity_.TerminalId, ACaller.RequestId, ACaller.Origin, Unix);
      FWork.Commit;
      raise EDomainValidation.Create('invalid_field:cpf');
    end;
    if not FRepository.FindCustomerByDocument(Identity_.CompanyId, Digits, Contact) then
    begin
      // CPF desconhecido: segue sem identificação, sem criar cadastro fictício.
      Inc(Attempt.Failures);
      if Attempt.Failures >= PairingMaxFailures then
        Attempt.BlockedUntil := Unix + PairingBlockSeconds;
      FRepository.SaveAttempt(AttemptKey, ACaller.Origin, Attempt);
      // outcome aceito pelo CHECK da auditoria; o código do CPF desconhecido não é registrado.
      FRepository.AuditTablet('tablet.customer', 'denied', Identity_.CompanyId,
        Identity_.EstablishmentId, Identity_.TerminalId, ACaller.RequestId, ACaller.Origin, Unix);
      FWork.Commit;
      Exit;
    end;
    FRepository.ClearAttempt(AttemptKey, ACaller.Origin);
    if (FOrders = nil) or not FOrders.Lock(Identity_.EstablishmentId, Session.OrderId) or
      not FOrders.Find(Identity_.EstablishmentId, Session.OrderId, False, Order) then
      raise EOrderConflict.Create('attendance_changed');
    if (Order.TableId <> Session.TableId) or (Order.Status <> osOpen) then
      raise EOrderConflict.Create('attendance_changed');
    if Order.CustomerId <> '' then
    begin
      if not SameText(Order.CustomerId, Contact.Id) then
        raise ETerminalConflict.Create('customer_locked');
    end
    else
    begin
      // CRM: o CPF do cliente não altera o CPF da nota fiscal (customer_document).
      Order.CustomerId := Contact.Id;
      Order.CustomerName := Contact.Name;
      Order.CustomerPhone := Contact.Phone;
      Inc(Order.Version);
      FOrders.Update(Order);
    end;
    Result := True;
    FRepository.AuditTablet('tablet.customer', 'success', Identity_.CompanyId,
      Identity_.EstablishmentId, Identity_.TerminalId, ACaller.RequestId, ACaller.Origin, Unix);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.ListServiceRequests(const ACaller: TCaller; const AEstablishmentId: string; const AOpenOnly: Boolean): TArray<TServiceRequest>;
var
  Context: TAccessContext;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'service_requests.read', ACaller.RequestId, ACaller.Origin);
  try
    Result := FRepository.ListRequests(Context.Scope.EstablishmentId, '', AOpenOnly);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.ListTabletRequests(const ACaller: TCaller; const ASecret: string): TArray<TServiceRequest>;
var
  Identity_: TTerminalIdentity;
  Request: TServiceRequest;
  Current: string;
begin
  if FOrders = nil then
    raise ENotSupportedException.Create('tablet_requests_not_configured');
  Identity_ := BeginTabletIdentity(ASecret);
  try
    // Fase 9.7: sem sessão de mesa não há chamado; a tela de início cuida do garçom.
    if Identity_.TableId = '' then
    begin
      FWork.Commit;
      Exit;
    end;
    // Só os do atendimento atual (ou feitos sem comanda): o chamado de um atendimento encerrado não
    // aparece para a próxima pessoa da mesa, mas continua na lista do funcionário até ser resolvido.
    Current := Identity_.AttendanceId;
    if Current = '' then
      Current := FOrders.CurrentTableOrder(Identity_.EstablishmentId, Identity_.TableId);
    Result := nil;
    for Request in FRepository.ListRequests(Identity_.EstablishmentId, Identity_.TableId, True) do
      if (Request.OrderId = '') or (Request.OrderId = Current) then
        Result := Result + [Request];
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.ListTerminals(const ACaller: TCaller; const AEstablishmentId: string; const AQuery: TTerminalListQuery; out ATotal: Int64): TArray<TTableTerminal>;
var
  Context: TAccessContext;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'terminals.read', ACaller.RequestId, ACaller.Origin);
  try
    if (AQuery.Page < 1) or (AQuery.PageSize < 1) or (AQuery.PageSize > 100) then
      raise EDomainValidation.Create('invalid_field:page_size');
    if ((AQuery.RoomId <> '') and not IsCanonicalId(AQuery.RoomId)) then
      raise EDomainValidation.Create('invalid_field:room_id');
    if ((AQuery.TableId <> '') and not IsCanonicalId(AQuery.TableId)) then
      raise EDomainValidation.Create('invalid_field:table_id');
    Result := FRepository.List(Context.Scope.EstablishmentId, UtcNowText, AQuery, ATotal);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.PairDisplay(const ACaller: TCaller; const ACode: string; const APlatform: string; const AModel: string; out ASecret: string): TTerminalIdentity;
begin
  Result := PairAs(ACode, APlatform, AModel, ACaller.RequestId, ACaller.Origin, 'display', ASecret);
end;

function TSelfServiceService.PairTerminal(const ACaller: TCaller; const ACode: string; const APlatform: string; const AModel: string; out ASecret: string): TTerminalIdentity;
begin
  Result := PairAs(ACode, APlatform, AModel, ACaller.RequestId, ACaller.Origin, 'tablet', ASecret);
end;

procedure TSelfServiceService.RemoveTerminal(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AExpectedVersion: Integer);
var
  Context: TAccessContext;
  Terminal: TTableTerminal;
  Session: TAttendanceSession;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'terminals.write', ACaller.RequestId, ACaller.Origin);
  try
    LockOrFail(Context, AId);
    Terminal := Load(Context, AId);
    if (AExpectedVersion > 0) and (Terminal.Version <> AExpectedVersion) then
      raise EVersionConflict.Create('version_conflict');
    if FRepository.FindActiveSession(Terminal.Id, Session) then
      raise ETerminalConflict.Create('active_attendance');
    if FRepository.HasHistory(Terminal.Id) then
      raise ETerminalConflict.Create('record_in_use');
    FRepository.PurgeTerminal(Terminal.Id, UtcNowText);
    FRecords.Audit('terminals.delete', Terminal.Id, Context);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.ResolveServiceRequest(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TServiceRequest;
begin
  Result := ChangeRequest(ACaller.Token, AEstablishmentId, AId, 'resolve', ACaller.RequestId, ACaller.Origin);
end;

function TSelfServiceService.RevokeTerminal(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TTableTerminal;
var
  Context: TAccessContext;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'terminals.write', ACaller.RequestId, ACaller.Origin);
  try
    LockOrFail(Context, AId);
    FRepository.RevokeCredentials(LowerCase(AId), UtcNowText, Context.Identity.UserId, 'revoked');
    FRepository.CancelCodes(LowerCase(AId), UtcNowText);
    FRepository.EndSessionsOfTerminal(LowerCase(AId), UtcNowText, 'revoked');
    FRecords.Audit('terminals.revoke', LowerCase(AId), Context);
    Result := Load(Context, AId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.SaveTabletSettings(const ACaller: TCaller; const AEstablishmentId: string; const ASelfOpen: Boolean): Boolean;
var
  Context: TAccessContext;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'terminals.write', ACaller.RequestId, ACaller.Origin);
  try
    FRepository.SaveSelfOpen(Context.Scope.EstablishmentId, ASelfOpen);
    FRecords.Audit('terminals.settings', Context.Scope.EstablishmentId, Context);
    Result := FRepository.ReadSelfOpen(Context.Scope.EstablishmentId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TSelfServiceService.SkipTabletCustomer(const ACaller: TCaller; const ASecret: string);
var
  Identity_: TTerminalIdentity;
  Session: TAttendanceSession;
begin
  FWork.BeginTransaction;
  try
    if not Identity(ASecret, Identity_) then
      raise ETerminalDenied.Create('invalid_terminal');
    if not FRepository.FindActiveSession(Identity_.TerminalId, Session) then
      raise ETerminalConflict.Create('attendance_required');
    FRepository.SaveCustomerSkipped(Session.Id, UtcNowText);
    FRepository.AuditTablet('tablet.customer', 'success', Identity_.CompanyId,
      Identity_.EstablishmentId, Identity_.TerminalId, ACaller.RequestId, ACaller.Origin, FClock.UnixSeconds);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.StartTableSession(const ACaller: TCaller; const ASecret: string; const APin: string; const ATableCode: string; out ACreated: Boolean): TAttendanceSession;
begin
  Result := StartAttendance(ASecret, APin, ATableCode, ACaller.RequestId, ACaller.Origin, ACreated);
end;

// Sessão ativa do tablet e as comandas abertas da mesa dela.
function TSelfServiceService.ActiveTabs(const AIdentity: TTerminalIdentity;
  out ASession: TAttendanceSession): TTableTabs;
var
  I: Integer;
begin
  FRepository.EndStaleSessions(AIdentity.TerminalId, UtcNowText);
  if not FRepository.FindActiveSession(AIdentity.TerminalId, ASession) then
    raise ETerminalConflict.Create('attendance_required');
  Result.Tabs := FRepository.ListTableTabs(AIdentity.EstablishmentId, ASession.TableId);
  for I := 0 to High(Result.Tabs) do
    Result.Tabs[I].Current := Result.Tabs[I].OrderId = ASession.OrderId;
  Result.SelfOpen := FRepository.ReadSelfOpen(AIdentity.EstablishmentId);
  Result.CodeRequired := (FOrders <> nil) and FOrders.TabCardsInUse(AIdentity.EstablishmentId);
end;

// A troca encerra a sessão e abre outra na comanda escolhida (mesmo garçom, mesa e terminal).
procedure TSelfServiceService.BindTab(const ASession: TAttendanceSession; const AOrderId: string;
  const AAlreadyAsked: Boolean);
var
  Next: TAttendanceSession;
begin
  if ASession.OrderId = AOrderId then
    Exit;
  FRepository.EndSession(ASession.Id, UtcNowText, 'tab_switched');
  Next := ASession;
  Next.Id := NewId;
  Next.OrderId := AOrderId;
  Next.OpenedAt := UtcNowText;
  FRepository.InsertSession(Next);
  // Voltar a uma comanda que já existe não repete a pergunta do CPF; comanda nova pergunta.
  if AAlreadyAsked then
    FRepository.SaveCustomerSkipped(Next.Id, Next.OpenedAt);
end;

function TSelfServiceService.ListTableTabs(const ACaller: TCaller; const ASecret: string): TTableTabs;
var
  Identity_: TTerminalIdentity;
  Session: TAttendanceSession;
begin
  Identity_ := BeginTabletIdentity(ASecret);
  try
    Result := ActiveTabs(Identity_, Session);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.SelectTableTab(const ACaller: TCaller; const ASecret, AOrderId: string): TTableTabs;
var
  Identity_: TTerminalIdentity;
  Session: TAttendanceSession;
  Tab: TTableTab;
  Found: Boolean;
begin
  Identity_ := BeginTabletIdentity(ASecret);
  try
    if not FRepository.Lock(Identity_.EstablishmentId, Identity_.TerminalId) then
      raise ETerminalDenied.Create('invalid_terminal');
    Found := False;
    for Tab in ActiveTabs(Identity_, Session).Tabs do
      if Tab.OrderId = LowerCase(AOrderId) then
        Found := True;
    if not Found then
      raise ERecordNotFound.Create('not_found');
    BindTab(Session, LowerCase(AOrderId), True);
    Result := ActiveTabs(Identity_, Session);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

// Autoatendimento ligado: o consumidor abre a comanda. Desligado: exige o PIN de um garçom.
function TSelfServiceService.OpenTableTab(const ACaller: TCaller; const ASecret, AName, APin: string): TTableTabs;
var
  Identity_: TTerminalIdentity;
  Session: TAttendanceSession;
  Tabs: TTableTabs;
  Order: TOrder;
  Name, PinHmac, EmployeeId, EmployeeName, PinHash, AttemptKey: string;
  Attempt: TLoginAttempt;
  LegacyMatch: Boolean;
  Unix: Int64;
begin
  if (FOrders = nil) or (FHasher = nil) then
    raise ENotSupportedException.Create('tablet_tabs_not_configured');
  Name := Trim(AName);
  if not TOrderRules.ValidTabName(Name, True) then
    raise EDomainValidation.Create('invalid_field:name');
  Identity_ := BeginTabletIdentity(ASecret);
  try
    if not FRepository.Lock(Identity_.EstablishmentId, Identity_.TerminalId) then
      raise ETerminalDenied.Create('invalid_terminal');
    Tabs := ActiveTabs(Identity_, Session);
    if TOrderRules.TabLimitReached(Length(Tabs.Tabs)) then
      raise ETerminalConflict.Create('tab_limit');
    EmployeeId := Session.EmployeeId;
    if not Tabs.SelfOpen then
    begin
      if not TTerminalRules.ValidPin(APin) then
        raise EDomainValidation.Create('invalid_field:pin');
      Unix := FClock.UnixSeconds;
      AttemptKey := AttendanceKey + ':' + Identity_.TerminalId;
      Attempt := FRepository.ReadAttempt(AttemptKey, ACaller.Origin);
      if Attempt.BlockedUntil > Unix then
        raise EAttendanceThrottled.Create(Attempt.BlockedUntil - Unix);
      if (Attempt.WindowStart = 0) or (Unix - Attempt.WindowStart >= PairingWindowSeconds) then
      begin
        Attempt.WindowStart := Unix;
        Attempt.Failures := 0;
        Attempt.BlockedUntil := 0;
      end;
      PinHmac := '';
      if (FPinKey <> nil) and FPinKey.Available then
        PinHmac := FPinKey.Hmac(APin);
      if not FRepository.FindEmployeePin(Identity_.CompanyId, Identity_.EstablishmentId, PinHmac, SecretHash(APin),
        EmployeeId, EmployeeName, PinHash, LegacyMatch) or not FHasher.VerifyPassword(PinHash, APin) then
      begin
        Inc(Attempt.Failures);
        if Attempt.Failures >= PairingMaxFailures then
          Attempt.BlockedUntil := Unix + PairingBlockSeconds;
        FRepository.SaveAttempt(AttemptKey, ACaller.Origin, Attempt);
        raise EAttendanceRejected.Create('invalid_credentials');
      end;
      FRepository.ClearAttempt(AttemptKey, ACaller.Origin);
    end;
    Order := Default(TOrder);
    Order.Id := NewId;
    Order.CompanyId := Identity_.CompanyId;
    Order.EstablishmentId := Identity_.EstablishmentId;
    Order.Channel := 'salon';
    Order.TableId := Session.TableId;
    Order.TabName := Name;
    Order.ServiceFeeBps := FOrders.ServiceFeeBps(Identity_.EstablishmentId);
    Order.Status := osOpen;
    Order.EstimatedMinutes := -1;
    Order.BusinessDate := LocalBusinessDate;
    Order.Number := FOrders.NextNumber(Identity_.EstablishmentId, Order.BusinessDate);
    Order.OpenedBy := EmployeeId;
    Order.AttendantId := EmployeeId;
    Order.OpenedAt := UtcNowText;
    Order.Version := 1;
    try
      FOrders.Insert(Order);
    except
      on E: EOrderConflict do
        if E.Message = 'table_occupied' then
          raise ETerminalConflict.Create('tab_name_taken')
        else
          raise;
    end;
    BindTab(Session, Order.Id, False);
    FRepository.AuditTablet('tablet.tabs.open', 'success', Identity_.CompanyId, Identity_.EstablishmentId,
      Identity_.TerminalId, ACaller.RequestId, ACaller.Origin, FClock.UnixSeconds);
    Result := ActiveTabs(Identity_, Session);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TSelfServiceService.UpdateTerminal(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AName: string; const AActive: Boolean; const AExpectedVersion: Integer): TTableTerminal;
var
  Context: TAccessContext;
  Terminal: TTableTerminal;
  Reason: string;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'terminals.write', ACaller.RequestId, ACaller.Origin);
  try
    LockOrFail(Context, AId);
    Terminal := Load(Context, AId);
    if Terminal.Version <> AExpectedVersion then
      raise EVersionConflict.Create('version_conflict');
    ValidateFields(Context, AName);
    // Inativar encerra a credencial do dispositivo e os códigos pendentes: o tablet volta ao
    // pareamento na próxima requisição. O cadastro não altera a mesa (derivada da sessão).
    Reason := '';
    if Terminal.Active and not AActive then
      Reason := 'inactivated';
    Terminal.Nickname := Trim(AName);
    Terminal.AutoName := False;
    Terminal.Name := Terminal.Nickname;
    Terminal.Active := AActive;
    Terminal.Version := Terminal.Version + 1;
    Terminal.UpdatedAt := UtcNowText;
    FRepository.Update(Terminal);
    if Reason <> '' then
    begin
      FRepository.RevokeCredentials(Terminal.Id, UtcNowText, Context.Identity.UserId, Reason);
      FRepository.CancelCodes(Terminal.Id, UtcNowText);
    end;
    if not AActive then
      FRepository.EndSessionsOfTerminal(Terminal.Id, UtcNowText, 'inactivated');
    FRecords.Audit('terminals.update', Terminal.Id, Context);
    Result := Load(Context, Terminal.Id);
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
