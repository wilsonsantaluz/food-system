unit RhemAliceFood.Api.PublicPanel.Errors;

// Exceções da feature PublicPanel no contrato HTTP.

interface

implementation

uses
  System.SysUtils, RhemAliceFood.Api.Core.Errors,
  RhemAliceFood.Application.PublicPanel.Ports;

function Handle(const E: Exception; const AReply: TErrorReply): Boolean;
begin
  Result := True;
  if E is EPublicPanelNotFound then AReply.Fail(404, 'public_unavailable')
  else if E is EPublicPanelConflict then AReply.Fail(409, E.Message)
  else if E is EPublicPanelThrottled then
    AReply.FailAndRetry(429, 'tracking_temporarily_limited', EPublicPanelThrottled(E).RetryAfter)
  else
    Result := False;
end;

initialization
  RegisterErrorHandler(Handle);

end.
