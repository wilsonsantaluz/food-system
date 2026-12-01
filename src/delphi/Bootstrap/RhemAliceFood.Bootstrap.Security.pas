unit RhemAliceFood.Bootstrap.Security;

// Composição da autenticação (ADR-0012), compartilhada pelo servidor e pelo AdminTool.
// Objetos de processo: libsodium (semáforo interno), relógio, política de sessão e hash
// "dummy" de login. Por requisição: um TSecurityService com sua própria conexão.

interface

uses
  RhemAliceFood.Application.Services.Security, RhemAliceFood.Infrastructure.Context.Database;

type
  TIdentityServiceFactory = class(TInterfacedObject, ISecurityServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FHasher: IPasswordHasher;
    FTokens: ITokenGenerator;
    FClock: IClock;
    FPolicy: TSessionPolicy;
    FDummyHash: string;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ALibraryPath: string);
    // O chamador é dono do serviço devolvido.
    function CreateService: TSecurityService;
    function PasswordHasher: IPasswordHasher;
    property Clock: IClock read FClock;
    property Tokens: ITokenGenerator read FTokens;
    property Policy: TSessionPolicy read FPolicy;
  end;

implementation

uses
  RhemAliceFood.Application.Interfaces.UnitOfWork,
  RhemAliceFood.Infrastructure.Repositories.Identity,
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
end;

function TIdentityServiceFactory.CreateService: TSecurityService;
var
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
  Repository: IIdentityRepository;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  Work := Database;
  Repository := TIdentityRepository.Create(Database.Connection);
  Result := TSecurityService.Create(Work, Repository, FHasher, FTokens, FClock, FPolicy, FDummyHash);
end;

function TIdentityServiceFactory.PasswordHasher: IPasswordHasher;
begin
  Result := FHasher;
end;

end.
