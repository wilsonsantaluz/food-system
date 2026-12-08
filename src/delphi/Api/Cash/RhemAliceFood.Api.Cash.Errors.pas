unit RhemAliceFood.Api.Cash.Errors;

// Exceções da feature Cash no contrato HTTP.

interface

implementation

uses
  System.SysUtils, RhemAliceFood.Api.Core.Errors,
  RhemAliceFood.Application.Cash.Ports;

function Handle(const E: Exception; const AReply: TErrorReply): Boolean;
begin
  Result := True;
  if E is ECashConflict then AReply.Fail(409, E.Message)
  else
    Result := False;
end;

initialization
  RegisterErrorHandler(Handle);

end.
