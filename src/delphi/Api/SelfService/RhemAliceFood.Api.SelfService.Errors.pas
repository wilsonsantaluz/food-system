unit RhemAliceFood.Api.SelfService.Errors;

// Exceções da feature SelfService no contrato HTTP.

interface

implementation

uses
  System.SysUtils, RhemAliceFood.Api.Core.Errors,
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.SelfService.Ports,
  RhemAliceFood.Api.SelfService.Controller;

function Handle(const E: Exception; const AReply: TErrorReply): Boolean;
begin
  Result := True;
  if E is ETerminalDenied then
  begin
    // Credencial do tablet ausente ou revogada: apaga o cookie; o tablet volta ao pareamento.
    ClearTerminalCookie(AReply.Request, AReply.Response);
    AReply.Fail(401, 'invalid_terminal');
  end
  else if E is EPairingThrottled then
    AReply.FailAndRetry(429, 'pairing_temporarily_limited', EPairingThrottled(E).RetryAfter)
  else if E is EPairingRejected then AReply.Fail(422, E.Message)
  else if E is EAttendanceThrottled then
    AReply.FailAndRetry(429, 'attendance_temporarily_limited', EAttendanceThrottled(E).RetryAfter)
  else if E is EAttendanceRejected then AReply.Fail(422, E.Message)
  else if E is ETerminalConflict then AReply.Fail(409, E.Message)
  else
    Result := False;
end;

initialization
  RegisterErrorHandler(Handle);

end.
