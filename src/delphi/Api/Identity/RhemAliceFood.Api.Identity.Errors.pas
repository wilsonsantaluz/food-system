unit RhemAliceFood.Api.Identity.Errors;

// Exceções da feature Identity no contrato HTTP.

interface

implementation

uses
  System.SysUtils, RhemAliceFood.Api.Core.Errors,
  RhemAliceFood.Application.Identity.Types;

function Handle(const E: Exception; const AReply: TErrorReply): Boolean;
begin
  Result := True;
  if E is ESignInDenied then
  begin
    AReply.Response.AddHeader('WWW-Authenticate', 'Bearer');
    AReply.Fail(401, 'invalid_credentials');
  end
  else if E is ESignInThrottled then
    AReply.FailAndRetry(429, 'login_temporarily_limited', ESignInThrottled(E).RetryAfter)
  else if E is ESecurityBusy then
    AReply.FailAndRetry(503, 'security_busy', 1)
  else if E is ESecurityValidation then AReply.Fail(422, E.Message)
  else if E is EBootstrapUnavailable then AReply.Fail(409, E.Message)
  else
    Result := False;
end;

initialization
  RegisterErrorHandler(Handle);

end.
