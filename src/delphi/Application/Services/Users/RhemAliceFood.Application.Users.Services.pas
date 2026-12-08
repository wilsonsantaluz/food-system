unit RhemAliceFood.Application.Users.Services;

// Fluxo comum: autenticar -> transação -> autorizar (instalação) -> executar -> commit.

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Users.Ports,
  RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Application.Users.Types,
  RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Random;

type
  TUserService = class
  strict private
    FAuthorizer: IAuthorizer;
    FSessions: ISessionAuthenticator;
    FWork: IUnitOfWork;
    FRepository: IUserRepository;
    FHasher: IPasswordHasher;
    FClock: IClock;
    FRandom: ISecureRandom;
    FRecovery: IAccountRecovery;
    FPinKey: IPinLookupKey;
    // Gestão de acesso: somente vínculos de instalação.
    procedure Run(const AToken, APermission, ARequestId, AOrigin: string; const AAction: TProc<TAccessContext>);
    // Transação sem sessão (fluxos públicos e consultas do próprio usuário).
    procedure InTransaction(const AAction: TProc);
    function Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
    // Id normalizado; ERecordNotFound quando não é um UUID.
    class function RecordId(const AId: string): string; static;
    class function NewId: string; static;
    class function CleanName(const AText: string; const AMax: Integer): string; static;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator; const AHasher: IPasswordHasher;
      const AClock: IClock; const ARandom: ISecureRandom; const ARecovery: IAccountRecovery;
      const APinKey: IPinLookupKey);
    destructor Destroy; override;
    procedure ClearPin(const ACaller: TCaller; const AId: string);
    procedure CompletePasswordReset(const ACaller: TCaller; const AToken: string; const ANewPassword: string);
    function CreateUser(const ACaller: TCaller; const ALogin: string; const ADisplayName: string; const APassword: string; const AEmail: string): TUserView;
    procedure DeleteUser(const ACaller: TCaller; const AId: string);
    function GeneratePin(const ACaller: TCaller; const AId: string): string;
    function GetMyContexts(const ACaller: TCaller): TUserContexts;
    function GetUser(const ACaller: TCaller; const AId: string): TUserView;
    function InviteUser(const ACaller: TCaller; const ALogin: string; const ADisplayName: string; const AEmail: string): TUserView;
    function ListUsers(const ACaller: TCaller; const ASearch: string; const AActive: Integer; const APage: Integer; const APageSize: Integer): TUserPage;
    procedure RequestPasswordReset(const ALogin: string);
    procedure ResetUserPassword(const ACaller: TCaller; const AId: string; const APassword: string);
    procedure SetPin(const ACaller: TCaller; const AId: string; const APin: string);
    function UpdateUser(const ACaller: TCaller; const AId: string; const ADisplayName: string; const AActive: Boolean; const AExpectedVersion: Integer): TUserView;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Core.Transactions,
  RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Identity.Credentials,
  RhemAliceFood.Domain.Core.Exceptions,
  System.Classes,
  System.SyncObjs,
  System.DateUtils,
  RhemAliceFood.Domain.SelfService.TerminalRules;

var
  ResetGate: TCriticalSection;
  ResetLast: TStringList;

function AllowResetRequest(const ALogin: string): Boolean;
var
  Index: Integer;
  Last, NowUnix: Int64;
begin
  ResetGate.Enter;
  try
    NowUnix := DateTimeToUnix(TTimeZone.Local.ToUniversalTime(Now), False);
    Index := ResetLast.IndexOfName(ALogin);
    Last := 0;
    if Index >= 0 then Last := StrToInt64Def(ResetLast.ValueFromIndex[Index], 0);
    if (Last > 0) and (NowUnix - Last < 60) then Exit(False);
    if Index >= 0 then ResetLast.Delete(Index);
    ResetLast.Add(ALogin + '=' + IntToStr(NowUnix));
    Result := True;
  finally
    ResetGate.Leave;
  end;
end;

constructor TUserService.Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator; const AHasher: IPasswordHasher;
      const AClock: IClock; const ARandom: ISecureRandom; const ARecovery: IAccountRecovery;
      const APinKey: IPinLookupKey);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FAuthorizer := AAuthorizer;
  FSessions := ASessions;
  FHasher := AHasher;
  FClock := AClock;
  FRandom := ARandom;
  FRecovery := ARecovery;
  FPinKey := APinKey;
end;

destructor TUserService.Destroy;
begin
  FPinKey := nil;
  FRecovery := nil;
  FRandom := nil;
  FClock := nil;
  FHasher := nil;
  FSessions := nil;
  FAuthorizer := nil;
  FRepository := nil;
  FWork := nil;
  inherited;
end;

function TUserService.Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
begin
  Result := FSessions.Authenticate(AToken, AOrigin, ARequestId);
end;

procedure TUserService.InTransaction(const AAction: TProc);
begin
  FWork.BeginTransaction;
  try
    AAction();
    FWork.Commit;
  except
    on E: Exception do
    begin
      EndFailedTransaction(FWork, E);
      raise;
    end;
  end;
end;

procedure TUserService.Run(const AToken, APermission, ARequestId, AOrigin: string;
  const AAction: TProc<TAccessContext>);
var
  Identity: TSessionIdentity;
begin
  Identity := Authenticate(AToken, AOrigin, ARequestId);
  InTransaction(
    procedure
    begin
      AAction(FAuthorizer.Demand(Identity, APermission, Default(TRecordScope), False, ARequestId, AOrigin));
    end);
end;

class function TUserService.RecordId(const AId: string): string;
begin
  Result := LowerCase(AId);
  if not IsCanonicalId(Result) then
    raise ERecordNotFound.Create('not_found');
end;

class function TUserService.NewId: string;
begin
  Result := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
end;

class function TUserService.CleanName(const AText: string; const AMax: Integer): string;
var
  C: Char;
begin
  Result := Trim(AText);
  if (Result = '') or (Length(Result) > AMax) then
    raise ESecurityValidation.Create('invalid_name');
  for C in Result do
    if Ord(C) < 32 then
      raise ESecurityValidation.Create('invalid_name');
end;

procedure TUserService.ClearPin(const ACaller: TCaller; const AId: string);
begin
  Run(ACaller.Token, 'users.write', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    var
      User: TUserView;
    begin
      if not FRepository.FindUser(RecordId(AId), User) then
        raise ERecordNotFound.Create('not_found');
      FRepository.ClearPin(User.Id, FClock.UnixSeconds);
      FRepository.Audit('users.pin_clear', User.Id, AContext);
    end);
end;

procedure TUserService.CompletePasswordReset(const ACaller: TCaller; const AToken: string; const ANewPassword: string);
var
  UserId, Hash: string;
begin
  if FRecovery = nil then
    raise ESecurityValidation.Create('recovery_unavailable');
  TCredentials.ValidatePassword(ANewPassword);
  if not FRecovery.ConsumeReset(AToken, UserId) then
    raise ESecurityValidation.Create('invalid_or_expired_token');
  Hash := FHasher.HashPassword(ANewPassword);
  InTransaction(
    procedure
    var
      User: TUserView;
      Context: TAccessContext;
      Now: Int64;
    begin
      if not FRepository.FindUser(UserId, User) or not User.Active then
        raise ESecurityValidation.Create('invalid_or_expired_token');
      Now := FClock.UnixSeconds;
      FRepository.ReplacePassword(User.Id, Hash, Now);
      FRepository.RevokeSessions(User.Id, Now);
      Context := Default(TAccessContext);
      Context.Identity.UserId := User.Id;
      Context.Permission := 'users.password_recovery';
      Context.RequestId := ACaller.RequestId;
      Context.Origin := ACaller.Origin;
      Context.At := Now;
      FRepository.Audit('users.password_recovered', User.Id, Context);
    end);
end;

function TUserService.CreateUser(const ACaller: TCaller; const ALogin: string; const ADisplayName: string; const APassword: string; const AEmail: string): TUserView;
var
  User, Created: TUserView;
  Hash: string;
begin
  User := Default(TUserView);
  User.Login := TCredentials.NormalizeLogin(ALogin);
  User.DisplayName := CleanName(ADisplayName, 160);
  User.Email := Trim(AEmail);
  if (User.Email <> '') and ((Pos('@', User.Email) = 0) or (Length(User.Email) > 160)) then
    raise ESecurityValidation.Create('invalid_email');
  TCredentials.ValidatePassword(APassword);
  User.Id := NewId;
  User.Active := True;
  User.Version := 1;
  // Hash Argon2id antes de abrir a transação (operação lenta por projeto).
  Hash := FHasher.HashPassword(APassword);
  Run(ACaller.Token, 'users.write', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    begin
      FRepository.InsertUser(User, Hash, FClock.UnixSeconds);
      FRepository.Audit('users.create', User.Id, AContext);
      if not FRepository.FindUser(User.Id, Created) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Created;
end;

procedure TUserService.DeleteUser(const ACaller: TCaller; const AId: string);
begin
  Run(ACaller.Token, 'users.write', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    var
      User: TUserView;
    begin
      if not FRepository.FindUser(RecordId(AId), User) then
        raise ERecordNotFound.Create('not_found');
      if SameText(User.Id, AContext.Identity.UserId) then
        raise ERecordInUse.Create('own_user');
      if FRepository.IsLastAdministrator(User.Id) then
        raise ERecordInUse.Create('last_administrator');
      if FRepository.UserHasHistory(User.Id) then
        raise ERecordInUse.Create('record_in_use');
      FRepository.DeleteUserAccount(User.Id);
      FRepository.Audit('users.delete', User.Id, AContext);
    end);
end;

function TUserService.GeneratePin(const ACaller: TCaller; const AId: string): string;
var
  Pin: string;
begin
  if (FPinKey = nil) or not FPinKey.Available then
    raise ESecurityValidation.Create('pin_key_unavailable');
  Run(ACaller.Token, 'users.write', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    var
      User: TUserView;
      Hash: string;
      Attempt: Integer;
    begin
      if not FRepository.FindUser(RecordId(AId), User) then
        raise ERecordNotFound.Create('not_found');
      Hash := '';
      for Attempt := 1 to 25 do
      begin
        Pin := FRandom.Digits(6);
        if Hash = '' then
          Hash := FHasher.HashPassword(Pin);
        try
          // Unicidade no escopo do lookup (instalação); colisão repete a geração.
          FRepository.ReplacePin(User.Id, FPinKey.Hmac(Pin), Hash, FClock.UnixSeconds);
          Break;
        except
          on E: ERecordDuplicate do
            if Attempt = 25 then
              raise ESecurityValidation.Create('pin_generation_failed');
        end;
      end;
      FRepository.Audit('users.pin_generated', User.Id, AContext);
    end);
  Result := Pin;
end;

function TUserService.GetMyContexts(const ACaller: TCaller): TUserContexts;
var
  Identity: TSessionIdentity;
  Contexts: TUserContexts;
begin
  Identity := Authenticate(ACaller.Token, ACaller.Origin, ACaller.RequestId);
  InTransaction(
    procedure
    begin
      Contexts := FRepository.Contexts(Identity.UserId);
    end);
  Result := Contexts;
  Result.UserId := Identity.UserId;
  Result.Login := Identity.Login;
  Result.DisplayName := Identity.DisplayName;
end;

function TUserService.GetUser(const ACaller: TCaller; const AId: string): TUserView;
var
  User: TUserView;
begin
  Run(ACaller.Token, 'users.read', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.FindUser(RecordId(AId), User) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := User;
end;

function TUserService.InviteUser(const ACaller: TCaller; const ALogin: string; const ADisplayName: string; const AEmail: string): TUserView;
var
  User, Created: TUserView;
  Hash, InviteToken: string;
begin
  User := Default(TUserView);
  User.Login := TCredentials.NormalizeLogin(ALogin);
  User.DisplayName := CleanName(ADisplayName, 160);
  User.Email := Trim(AEmail);
  if (User.Email = '') or (Pos('@', User.Email) = 0) or (Length(User.Email) > 160) then
    raise ESecurityValidation.Create('invalid_email');
  // Senha interna aleatória: nunca é exibida nem enviada; o convite define a senha real.
  Hash := FHasher.HashPassword('invite-' + FRandom.Digits(32));
  User.Id := NewId;
  User.Active := True;
  User.Version := 1;
  Run(ACaller.Token, 'users.write', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    begin
      FRepository.InsertUser(User, Hash, FClock.UnixSeconds);
      FRepository.Audit('users.invite', User.Id, AContext);
      if not FRepository.FindUser(User.Id, Created) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Created;
  // O envio é fora da transação; falha de SMTP deixa o convite reenviável.
  InviteToken := FRecovery.IssueInvite(User.Id);
  FRecovery.SendInvite(User.Email, User.DisplayName, User.Login, InviteToken);
end;

function TUserService.ListUsers(const ACaller: TCaller; const ASearch: string; const AActive: Integer; const APage: Integer; const APageSize: Integer): TUserPage;
var
  Page: TUserPage;
begin
  if (APage < 1) or (APageSize < 1) or (APageSize > 100) or (AActive < -1) or (AActive > 1) or
    (Length(ASearch) > 120) then
    raise EResourceValidation.Create('invalid_filter');
  Run(ACaller.Token, 'users.read', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    begin
      Page := FRepository.ListUsers(ASearch, AActive, APage, APageSize);
    end);
  Result := Page;
end;

procedure TUserService.RequestPasswordReset(const ALogin: string);
var
  User: TUserView;
  Found: Boolean;
  Token: string;
begin
  if (FRecovery = nil) or (Trim(ALogin) = '') or (Length(ALogin) > 120) then
    Exit;
  if not AllowResetRequest(LowerCase(Trim(ALogin))) then
    Exit;
  InTransaction(
    procedure
    begin
      Found := FRepository.FindUserByLogin(TCredentials.NormalizeLogin(ALogin), User) and User.Active;
    end);
  // Resposta genérica: login inexistente não revela nada e não gera e-mail.
  if not Found then
    Exit;
  Token := FRecovery.IssueReset(User.Id);
  // Sem e-mail no cadastro, o administrador usa a redefinição assistida no Desktop.
  if User.Email <> '' then
    FRecovery.SendReset(User.Email, User.DisplayName, Token);
end;

procedure TUserService.ResetUserPassword(const ACaller: TCaller; const AId: string; const APassword: string);
var
  Hash: string;
begin
  TCredentials.ValidatePassword(APassword);
  Hash := FHasher.HashPassword(APassword);
  Run(ACaller.Token, 'users.write', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    var
      User: TUserView;
      Now: Int64;
    begin
      if not FRepository.FindUser(RecordId(AId), User) then
        raise ERecordNotFound.Create('not_found');
      Now := FClock.UnixSeconds;
      FRepository.ReplacePassword(User.Id, Hash, Now);
      FRepository.RevokeSessions(User.Id, Now);
      FRepository.Audit('users.password_reset', User.Id, AContext);
    end);
end;

procedure TUserService.SetPin(const ACaller: TCaller; const AId: string; const APin: string);
var
  Hash: string;
begin
  // PIN do garçom: 6 dígitos; o lookup HMAC acha o funcionário e o Argon2id confirma.
  if not TTerminalRules.ValidPin(APin) then
    raise ESecurityValidation.Create('invalid_field:pin');
  if (FPinKey = nil) or not FPinKey.Available then
    raise ESecurityValidation.Create('pin_key_unavailable');
  Hash := FHasher.HashPassword(APin);
  Run(ACaller.Token, 'users.write', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    var
      User: TUserView;
    begin
      if not FRepository.FindUser(RecordId(AId), User) then
        raise ERecordNotFound.Create('not_found');
      try
        FRepository.ReplacePin(User.Id, FPinKey.Hmac(APin), Hash, FClock.UnixSeconds);
      except
        // ux_users_pin_hmac: PIN individual na instalação (não revela de quem é).
        on E: ERecordDuplicate do
          raise ESecurityValidation.Create('pin_in_use');
      end;
      FRepository.Audit('users.pin_set', User.Id, AContext);
    end);
end;

function TUserService.UpdateUser(const ACaller: TCaller; const AId: string; const ADisplayName: string; const AActive: Boolean; const AExpectedVersion: Integer): TUserView;
var
  Updated: TUserView;
begin
  Run(ACaller.Token, 'users.write', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    var
      User: TUserView;
      Now: Int64;
    begin
      if not FRepository.FindUser(RecordId(AId), User) then
        raise ERecordNotFound.Create('not_found');
      if User.Version <> AExpectedVersion then
        raise ERecordConflict.Create('version_conflict');
      if not AActive and (User.Id = AContext.Identity.UserId) then
        raise ESecurityValidation.Create('cannot_deactivate_self');
      User.DisplayName := CleanName(ADisplayName, 160);
      User.Active := AActive;
      Now := FClock.UnixSeconds;
      if not FRepository.UpdateUser(User, AExpectedVersion, Now) then
        raise ERecordConflict.Create('version_conflict');
      // Usuário inativado perde as sessões imediatamente.
      if not AActive then
        FRepository.RevokeSessions(User.Id, Now);
      FRepository.Audit('users.update', User.Id, AContext);
      if not FRepository.FindUser(User.Id, Updated) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Updated;
end;

initialization
  ResetGate := TCriticalSection.Create;
  ResetLast := TStringList.Create;

finalization
  ResetLast.Free;
  ResetGate.Free;

end.
