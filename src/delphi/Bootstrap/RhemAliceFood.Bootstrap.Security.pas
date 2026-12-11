unit RhemAliceFood.Bootstrap.Security;

// Composição da autenticação (ADR-0012), compartilhada pelo servidor e pelo AdminTool.
// Objetos de processo: libsodium (semáforo interno), relógio, política de sessão e hash
// "dummy" de login. Cada caso de uso recebe a própria conexão; o chamador é dono dele.

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Identity.AuthenticateSession, RhemAliceFood.Application.Identity.SignIn,
  RhemAliceFood.Application.Identity.SignOut, RhemAliceFood.Application.Identity.SessionHandoff,
  RhemAliceFood.Application.Identity.BootstrapAdministrator,
  RhemAliceFood.Application.Identity.RecoverAdministrator, RhemAliceFood.Infrastructure.Core.Database;

type
  TIdentityServiceFactory = class(TInterfacedObject, IIdentityFactory)
  private
    FConfig: TDatabaseConfig;
    FHasher: IPasswordHasher;
    FTokens: ITokenGenerator;
    FClock: IClock;
    FPolicy: TSessionPolicy;
    FDummyHash: string;
    FHandoffs: THandoffStore;
    procedure Open(out AWork: IUnitOfWork; out ARepository: IIdentityRepository);
  public
    constructor Create(const AConfig: TDatabaseConfig; const ALibraryPath: string);
    function CreateAuthenticator: ISessionAuthenticator;
    function CreateAuthenticateSession: TAuthenticateSession;
    function CreateSignIn: TSignIn;
    function CreateSignOut: TSignOut;
    function CreateSessionHandoff: TSessionHandoff;
    function CreateBootstrapAdministrator: TBootstrapAdministrator;
    function CreateRecoverAdministrator: TRecoverAdministrator;
    function PasswordHasher: IPasswordHasher;
    destructor Destroy; override;
    property Clock: IClock read FClock;
    property Tokens: ITokenGenerator read FTokens;
    property Policy: TSessionPolicy read FPolicy;
  end;

implementation

uses
  RhemAliceFood.Infrastructure.Identity.Repository,
  RhemAliceFood.Infrastructure.Security.Sodium;

constructor TIdentityServiceFactory.Create(const AConfig: TDatabaseConfig; const ALibraryPath: string);
var
  Crypto: TSodiumCrypto;
begin
  inherited Create;
  FConfig := AConfig;
  FPolicy := TSessionPolicy.FromEnvironment;
  Crypto := TSodiumCrypto.Create(ALibraryPath);
  FHasher := Crypto;
  FTokens := Crypto;
  FClock := TSystemClock.Create;
  FDummyHash := FHasher.HashPassword(FTokens.NewToken);
  FHandoffs := THandoffStore.Create;
end;

destructor TIdentityServiceFactory.Destroy;
begin
  FHandoffs.Free;
  inherited;
end;

procedure TIdentityServiceFactory.Open(out AWork: IUnitOfWork; out ARepository: IIdentityRepository);
var
  Database: TDbUnitOfWork;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  AWork := Database;
  ARepository := TIdentityRepository.Create(Database.Connection);
end;

function TIdentityServiceFactory.CreateAuthenticateSession: TAuthenticateSession;
var
  Work: IUnitOfWork;
  Repository: IIdentityRepository;
begin
  Open(Work, Repository);
  Result := TAuthenticateSession.Create(Work, Repository, FClock, FPolicy);
end;

function TIdentityServiceFactory.CreateAuthenticator: ISessionAuthenticator;
begin
  Result := CreateAuthenticateSession;
end;

function TIdentityServiceFactory.CreateSignIn: TSignIn;
var
  Work: IUnitOfWork;
  Repository: IIdentityRepository;
begin
  Open(Work, Repository);
  Result := TSignIn.Create(Work, Repository, FHasher, FTokens, FClock, FPolicy, FDummyHash);
end;

function TIdentityServiceFactory.CreateSignOut: TSignOut;
var
  Work: IUnitOfWork;
  Repository: IIdentityRepository;
begin
  Open(Work, Repository);
  Result := TSignOut.Create(Work, Repository, FClock,
    TAuthenticateSession.Create(Work, Repository, FClock, FPolicy));
end;

function TIdentityServiceFactory.CreateSessionHandoff: TSessionHandoff;
var
  Work: IUnitOfWork;
  Repository: IIdentityRepository;
begin
  Open(Work, Repository);
  Result := TSessionHandoff.Create(Work, Repository, FTokens, FClock, FPolicy, FHandoffs,
    TAuthenticateSession.Create(Work, Repository, FClock, FPolicy));
end;

function TIdentityServiceFactory.CreateBootstrapAdministrator: TBootstrapAdministrator;
var
  Work: IUnitOfWork;
  Repository: IIdentityRepository;
begin
  Open(Work, Repository);
  Result := TBootstrapAdministrator.Create(Work, Repository, FHasher, FClock);
end;

function TIdentityServiceFactory.CreateRecoverAdministrator: TRecoverAdministrator;
var
  Work: IUnitOfWork;
  Repository: IIdentityRepository;
begin
  Open(Work, Repository);
  Result := TRecoverAdministrator.Create(Work, Repository, FHasher, FClock);
end;

function TIdentityServiceFactory.PasswordHasher: IPasswordHasher;
begin
  Result := FHasher;
end;

end.
