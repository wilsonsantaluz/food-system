unit RhemAliceFood.Application.Users.RequestPasswordReset;

// Recuperação sem sessão: resposta sempre genérica e no máximo um pedido por minuto por login.

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Users.Ports,
  RhemAliceFood.Application.Users.Types,
  RhemAliceFood.Application.Users.UseCase,
  RhemAliceFood.Application.Identity.Ports;

type
  TRequestPasswordReset = class(TUserUseCase)
  private
    FRecovery: IAccountRecovery;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const ARecovery: IAccountRecovery);
    procedure Execute(const ALogin: string);
  end;

implementation

uses
  System.Classes,
  System.SyncObjs,
  System.DateUtils,
  RhemAliceFood.Application.Identity.Credentials;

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

constructor TRequestPasswordReset.Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const ARecovery: IAccountRecovery);
begin
  inherited Create(AWork, ARepository, AAuthorizer, ASessions);
  FRecovery := ARecovery;
end;

procedure TRequestPasswordReset.Execute(const ALogin: string);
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

initialization
  ResetGate := TCriticalSection.Create;
  ResetLast := TStringList.Create;

finalization
  ResetLast.Free;
  ResetGate.Free;

end.
