unit RhemAliceFood.Api.Production.Errors;

// Exceções da feature Production no contrato HTTP.

interface

implementation

uses
  System.SysUtils, RhemAliceFood.Api.Core.Errors,
  RhemAliceFood.Application.Production.Ports,
  RhemAliceFood.Domain.Production.Rules;

function Handle(const E: Exception; const AReply: TErrorReply): Boolean;
begin
  Result := True;
  if E is EProductionConflict then AReply.Fail(409, E.Message)
  else if E is EProductionRule then AReply.Fail(422, E.Message)
  else
    Result := False;
end;

initialization
  RegisterErrorHandler(Handle);

end.
