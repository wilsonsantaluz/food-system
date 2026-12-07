unit RhemAliceFood.Application.Identity.Types;

// Registros, política de sessão e falhas da autenticação.

interface

uses
  System.SysUtils;

const
  // Intervalo mínimo entre gravações de sessions.last_used_at (precisão da inatividade).
  SessionTouchSeconds = 60;

type
  ESecurityValidation = class(Exception);
  ESignInDenied = class(Exception);
  EBootstrapUnavailable = class(Exception);
  ESecurityBusy = class(Exception);

  ESignInThrottled = class(Exception)
  private
    FRetryAfter: Integer;
  public
    constructor Create(const ARetryAfter: Integer);
    property RetryAfter: Integer read FRetryAfter;
  end;

  TSessionPolicy = record
    AbsoluteSeconds, IdleSeconds: Integer;
    class function FromEnvironment: TSessionPolicy; static;
  end;

  TSecurityUser = record
    Id, Login, DisplayName, PasswordHash: string;
    Active: Boolean;
    Version: Integer;
  end;

  TStoredSession = record
    TokenHash, UserId: string;
    IssuedAt, ExpiresAt, LastUsedAt, RevokedAt: Int64;
  end;

  TLoginAttempt = record
    WindowStart, BlockedUntil: Int64;
    Failures: Integer;
  end;

  TIssuedSession = record
    Token, UserId, DisplayName: string;
    ExpiresAt: Int64;
    IdleSeconds: Integer;
  end;

implementation

constructor ESignInThrottled.Create(const ARetryAfter: Integer);
begin
  inherited Create('login_temporarily_limited');
  FRetryAfter := ARetryAfter;
end;

class function TSessionPolicy.FromEnvironment: TSessionPolicy;
var
  Text: string;
begin
  Result.AbsoluteSeconds := 28800;
  Result.IdleSeconds := 1800;
  Text := GetEnvironmentVariable('RHEMALICE_FOOD_SESSION_ABSOLUTE_SECONDS');
  if (Text <> '') and not TryStrToInt(Text, Result.AbsoluteSeconds) then
    raise ESecurityValidation.Create('invalid_session_absolute_seconds');
  Text := GetEnvironmentVariable('RHEMALICE_FOOD_SESSION_IDLE_SECONDS');
  if (Text <> '') and not TryStrToInt(Text, Result.IdleSeconds) then
    raise ESecurityValidation.Create('invalid_session_idle_seconds');
  if (Result.AbsoluteSeconds < 60) or (Result.AbsoluteSeconds > 28800) or
    (Result.IdleSeconds < 60) or (Result.IdleSeconds > 1800) or
    (Result.IdleSeconds > Result.AbsoluteSeconds) then
    raise ESecurityValidation.Create('session_policy_out_of_approved_bounds');
end;

end.
