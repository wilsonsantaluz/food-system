unit RhemAliceFood.Application.Identity.AuthenticateSession;

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports;

type
  TAuthenticateSession = class(TInterfacedObject, ISessionAuthenticator)
  private
    FWork: IUnitOfWork;
    FRepository: IIdentityRepository;
    FClock: IClock;
    FPolicy: TSessionPolicy;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IIdentityRepository;
      const AClock: IClock; const APolicy: TSessionPolicy);
    destructor Destroy; override;
    function Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
  end;

implementation

uses
  System.SysUtils, System.Hash, RhemAliceFood.Application.Core.Errors;

constructor TAuthenticateSession.Create(const AWork: IUnitOfWork; const ARepository: IIdentityRepository;
  const AClock: IClock; const APolicy: TSessionPolicy);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FClock := AClock;
  FPolicy := APolicy;
end;

destructor TAuthenticateSession.Destroy;
begin
  // Repositório antes do contexto, que libera a conexão.
  FRepository := nil;
  FWork := nil;
  inherited;
end;

function TAuthenticateSession.Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
var
  Session: TStoredSession;
  User: TSecurityUser;
  Now: Int64;
  Valid: Boolean;
  C: Char;
begin
  // Caminho de leitura sem o lock global de identidade (decisão de 2026-11-29): requisições
  // autenticadas não se enfileiram mais umas atrás das outras. last_used_at é gravado no máximo
  // a cada SessionTouchSeconds; a expiração por inatividade fica com essa precisão.
  Session := Default(TStoredSession);
  Valid := Length(AToken) = 64;
  for C in AToken do
    Valid := Valid and CharInSet(C, ['0'..'9', 'a'..'f']);
  FWork.BeginTransaction;
  try
    if Valid then
      Valid := FRepository.FindSession(LowerCase(THashSHA2.GetHashString(AToken)), Session);
    // Relógio lido depois da sessão: um toque concorrente já confirmado nunca fica no "futuro".
    Now := FClock.UnixSeconds;
    if Valid then
      Valid := (Session.RevokedAt = 0) and (Session.ExpiresAt > Now) and
        (Session.LastUsedAt <= Now) and (Now - Session.LastUsedAt < FPolicy.IdleSeconds);
    if Valid then
      Valid := FRepository.FindUserById(Session.UserId, User);
    if Valid then
      Valid := User.Active;
    if Valid then
    begin
      if Now - Session.LastUsedAt >= SessionTouchSeconds then
        FRepository.TouchSession(Session.TokenHash, Now);
      Result.UserId := User.Id;
      Result.Login := User.Login;
      Result.DisplayName := User.DisplayName;
      Result.TokenHash := Session.TokenHash;
    end
    else
    begin
      if Session.TokenHash <> '' then
        FRepository.RevokeSession(Session.TokenHash, Now);
      FRepository.Audit('security.session', 'denied', '', ARequestId, AOrigin, Now, Session.UserId);
    end;
    FWork.Commit;
  except
    if FWork.IsActive then
      FWork.Rollback;
    raise;
  end;
  if not Valid then
    raise ESessionDenied.Create('invalid_session');
end;

end.
