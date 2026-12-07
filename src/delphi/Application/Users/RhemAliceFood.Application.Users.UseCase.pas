unit RhemAliceFood.Application.Users.UseCase;

// Fluxo comum: autenticar -> transação -> autorizar (instalação) -> executar -> commit.

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Users.Ports;

type
  TUserUseCase = class
  private
    FAuthorizer: IAuthorizer;
    FSessions: ISessionAuthenticator;
  protected
    FWork: IUnitOfWork;
    FRepository: IUserRepository;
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
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Core.Transactions,
  RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Domain.Rules.Resources;

constructor TUserUseCase.Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FAuthorizer := AAuthorizer;
  FSessions := ASessions;
end;

destructor TUserUseCase.Destroy;
begin
  FSessions := nil;
  FAuthorizer := nil;
  FRepository := nil;
  FWork := nil;
  inherited;
end;

function TUserUseCase.Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
begin
  Result := FSessions.Authenticate(AToken, AOrigin, ARequestId);
end;

procedure TUserUseCase.InTransaction(const AAction: TProc);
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

procedure TUserUseCase.Run(const AToken, APermission, ARequestId, AOrigin: string;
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

class function TUserUseCase.RecordId(const AId: string): string;
begin
  Result := LowerCase(AId);
  if not IsCanonicalId(Result) then
    raise ERecordNotFound.Create('not_found');
end;

class function TUserUseCase.NewId: string;
begin
  Result := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
end;

class function TUserUseCase.CleanName(const AText: string; const AMax: Integer): string;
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

end.
