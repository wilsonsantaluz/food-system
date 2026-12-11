unit RhemAliceFood.Application.Identity.SessionHandoff;

// Entrega de sessão do Desktop ao navegador: o Desktop (autenticado) pede um código de uso único e
// curto; o navegador o troca por uma sessão NOVA do mesmo usuário. O token do Desktop nunca viaja
// na URL. Os códigos ficam só na memória do processo (guardados como hash) e valem uma vez.

interface

uses
  System.SyncObjs, System.Generics.Collections,
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports;

const
  HandoffSeconds = 60;

type
  // Objeto de processo, compartilhado entre as requisições.
  THandoffStore = class
  private
    type
      TEntry = record
        UserId: string;
        ExpiresAt: Int64;
      end;
  private
    FLock: TCriticalSection;
    FEntries: TDictionary<string, TEntry>;
    procedure Prune(const ANow: Int64);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Put(const ACodeHash, AUserId: string; const ANow: Int64);
    // Remove o código ao consumi-lo; False se não existe ou expirou.
    function Take(const ACodeHash: string; const ANow: Int64; out AUserId: string): Boolean;
  end;

  TSessionHandoff = class
  private
    FWork: IUnitOfWork;
    FRepository: IIdentityRepository;
    FTokens: ITokenGenerator;
    FClock: IClock;
    FPolicy: TSessionPolicy;
    FStore: THandoffStore;
    FSessions: ISessionAuthenticator;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IIdentityRepository;
      const ATokens: ITokenGenerator; const AClock: IClock; const APolicy: TSessionPolicy;
      const AStore: THandoffStore; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    // Usuário autenticado pelo token informado: devolve o código de uso único.
    function Issue(const AToken, AOrigin, ARequestId: string): string;
    // Troca o código por uma sessão nova do mesmo usuário (ESignInDenied se inválido/usado/expirado).
    function Redeem(const ACode, AOrigin, ARequestId: string): TIssuedSession;
  end;

implementation

uses
  System.SysUtils, System.Hash;

const
  MaxPendingCodes = 256;

function HashOf(const ACode: string): string;
begin
  Result := LowerCase(THashSHA2.GetHashString(ACode));
end;

{ THandoffStore }

constructor THandoffStore.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FEntries := TDictionary<string, TEntry>.Create;
end;

destructor THandoffStore.Destroy;
begin
  FEntries.Free;
  FLock.Free;
  inherited;
end;

procedure THandoffStore.Prune(const ANow: Int64);
var
  Key: string;
  Expired: TArray<string>;
begin
  Expired := [];
  for Key in FEntries.Keys do
    if FEntries[Key].ExpiresAt <= ANow then
      Expired := Expired + [Key];
  for Key in Expired do
    FEntries.Remove(Key);
end;

procedure THandoffStore.Put(const ACodeHash, AUserId: string; const ANow: Int64);
var
  Entry: TEntry;
begin
  FLock.Enter;
  try
    Prune(ANow);
    if FEntries.Count >= MaxPendingCodes then
      raise ESecurityBusy.Create('handoff_busy');
    Entry.UserId := AUserId;
    Entry.ExpiresAt := ANow + HandoffSeconds;
    FEntries.AddOrSetValue(ACodeHash, Entry);
  finally
    FLock.Leave;
  end;
end;

function THandoffStore.Take(const ACodeHash: string; const ANow: Int64; out AUserId: string): Boolean;
var
  Entry: TEntry;
begin
  FLock.Enter;
  try
    Result := FEntries.TryGetValue(ACodeHash, Entry);
    if Result then
    begin
      FEntries.Remove(ACodeHash);
      Result := Entry.ExpiresAt > ANow;
      if Result then
        AUserId := Entry.UserId;
    end;
  finally
    FLock.Leave;
  end;
end;

{ TSessionHandoff }

constructor TSessionHandoff.Create(const AWork: IUnitOfWork; const ARepository: IIdentityRepository;
  const ATokens: ITokenGenerator; const AClock: IClock; const APolicy: TSessionPolicy;
  const AStore: THandoffStore; const ASessions: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FTokens := ATokens;
  FClock := AClock;
  FPolicy := APolicy;
  FStore := AStore;
  FSessions := ASessions;
end;

destructor TSessionHandoff.Destroy;
begin
  FSessions := nil;
  FRepository := nil;
  FWork := nil;
  inherited;
end;

function TSessionHandoff.Issue(const AToken, AOrigin, ARequestId: string): string;
var
  Identity: TSessionIdentity;
  Now: Int64;
begin
  Identity := FSessions.Authenticate(AToken, AOrigin, ARequestId);
  Result := FTokens.NewToken;
  FWork.BeginTransaction;
  try
    FRepository.AcquireWriteLock;
    Now := FClock.UnixSeconds;
    FStore.Put(HashOf(Result), Identity.UserId, Now);
    FRepository.Audit('security.handoff.issue', 'success', Identity.UserId, ARequestId, AOrigin, Now);
    FWork.Commit;
  except
    if FWork.IsActive then
      FWork.Rollback;
    raise;
  end;
end;

function TSessionHandoff.Redeem(const ACode, AOrigin, ARequestId: string): TIssuedSession;
var
  C: Char;
  UserId: string;
  User: TSecurityUser;
  Session: TStoredSession;
  Now: Int64;
  Valid: Boolean;
begin
  Valid := Length(ACode) = 64;
  for C in ACode do
    Valid := Valid and CharInSet(C, ['0'..'9', 'a'..'f']);
  FWork.BeginTransaction;
  try
    FRepository.AcquireWriteLock;
    Now := FClock.UnixSeconds;
    if Valid then
      Valid := FStore.Take(HashOf(ACode), Now, UserId);
    if Valid then
      Valid := FRepository.FindUserById(UserId, User) and User.Active;
    if Valid then
    begin
      Result.Token := FTokens.NewToken;
      Result.UserId := User.Id;
      Result.DisplayName := User.DisplayName;
      Result.ExpiresAt := Now + FPolicy.AbsoluteSeconds;
      Result.IdleSeconds := FPolicy.IdleSeconds;
      Session.TokenHash := HashOf(Result.Token);
      Session.UserId := User.Id;
      Session.IssuedAt := Now;
      Session.ExpiresAt := Result.ExpiresAt;
      Session.LastUsedAt := Now;
      Session.RevokedAt := 0;
      FRepository.InsertSession(Session);
      FRepository.Audit('security.handoff.redeem', 'success', User.Id, ARequestId, AOrigin, Now);
    end
    else
      FRepository.Audit('security.handoff.redeem', 'denied', '', ARequestId, AOrigin, Now);
    FWork.Commit;
  except
    if FWork.IsActive then
      FWork.Rollback;
    raise;
  end;
  if not Valid then
    raise ESignInDenied.Create('invalid_credentials');
end;

end.
