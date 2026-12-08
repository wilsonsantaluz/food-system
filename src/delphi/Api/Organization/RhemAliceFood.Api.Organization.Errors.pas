unit RhemAliceFood.Api.Organization.Errors;

// Exceções da feature Organization no contrato HTTP.

interface

implementation

uses
  System.SysUtils, RhemAliceFood.Api.Core.Errors,
  RhemAliceFood.Application.Organization.Types,
  RhemAliceFood.Api.Organization.Controller;

function Handle(const E: Exception; const AReply: TErrorReply): Boolean;
begin
  Result := True;
  if E is EOrganizationForbidden then AReply.Fail(403, E.Message)
  else if E is EOrganizationNotFound then AReply.Fail(404, 'not_found')
  else if E is EOrganizationBadRequest then AReply.Fail(400, E.Message)
  else if E is EOrganizationPreconditionRequired then AReply.Fail(428, E.Message)
  else
    Result := False;
end;

initialization
  RegisterErrorHandler(Handle);

end.
