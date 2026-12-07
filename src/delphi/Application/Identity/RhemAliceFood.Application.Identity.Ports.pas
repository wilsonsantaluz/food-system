unit RhemAliceFood.Application.Identity.Ports;

// Portas da autenticação. IIdentityFactory entrega às outras features a sessão da requisição.

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Identity.Types;

type
  IPasswordHasher = interface
    ['{0958A467-A799-4947-B144-21932A0417C4}']
    function HashPassword(const APassword: string): string;
    function VerifyPassword(const AHash, APassword: string): Boolean;
  end;

  ITokenGenerator = interface
    ['{C8DC1B04-8960-46B3-9537-7D3870C7E9D6}']
    function NewToken: string;
  end;

  // Fase 9.9: busca do PIN por HMAC-SHA256 com segredo local protegido (não derivável do hash
  // Argon2id nem do antigo SHA-256). Disponível = o segredo local pôde ser carregado.
  IPinLookupKey = interface
    ['{5A7C1E63-4B90-4D2A-8F61-3C0D9E5B7A24}']
    function Hmac(const APin: string): string;
    function Available: Boolean;
  end;

  IClock = interface
    ['{014E890B-4D34-415D-891C-C75F714B3871}']
    function UnixSeconds: Int64;
  end;

  IIdentityRepository = interface
    ['{19099922-6ED6-4630-A702-CCBD77CE8A78}']
    procedure AcquireWriteLock;
    function BootstrapExists: Boolean;
    function UserCount: Integer;
    procedure InsertUser(const AUser: TSecurityUser; const ANow: Int64);
    function FindUserByLogin(const ALogin: string; out AUser: TSecurityUser): Boolean;
    function FindUserById(const AId: string; out AUser: TSecurityUser): Boolean;
    procedure InitializeBootstrap(const AUserId: string; const ANow: Int64);
    function InitialAdministratorId: string;
    procedure ReplacePassword(const AUserId, AHash: string; const ANow: Int64);
    function ReadAttempt(const AKey, AOrigin: string): TLoginAttempt;
    procedure SaveAttempt(const AKey, AOrigin: string; const AAttempt: TLoginAttempt);
    procedure ClearAttempt(const AKey, AOrigin: string);
    procedure InsertSession(const ASession: TStoredSession);
    function FindSession(const AHash: string; out ASession: TStoredSession): Boolean;
    procedure TouchSession(const AHash: string; const ANow: Int64);
    procedure RevokeSession(const AHash: string; const ANow: Int64);
    procedure RevokeUserSessions(const AUserId: string; const ANow: Int64);
    procedure Audit(const AAction, AOutcome, AActorId, ARequestId, AOrigin: string;
      const ANow: Int64; const AResourceId: string = '');
  end;

  IIdentityFactory = interface
    ['{DC382491-9050-4317-9D46-07048E013F26}']
    // Autenticador de uma requisição, com conexão própria.
    function CreateAuthenticator: ISessionAuthenticator;
    function PasswordHasher: IPasswordHasher;
  end;

implementation

end.
