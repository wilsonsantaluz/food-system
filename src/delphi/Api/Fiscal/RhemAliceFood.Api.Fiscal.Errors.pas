unit RhemAliceFood.Api.Fiscal.Errors;

// Exceções da feature Fiscal no contrato HTTP.

interface

implementation

uses
  System.SysUtils, RhemAliceFood.Api.Core.Errors,
  RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Application.Fiscal.DocumentPorts;

function Handle(const E: Exception; const AReply: TErrorReply): Boolean;
begin
  Result := True;
  if E is EFiscalPreconditionRequired then AReply.Fail(428, E.Message)
  else if E is EFiscalEventRejected then AReply.Fail(422, E.Message)
  else if E is EFiscalBuildFailed then AReply.Fail(422, 'fiscal_build_failed')
  else if E is EFiscalProviderUnavailable then
  begin
    // Detalhe técnico (SEFAZ/TLS/tempo) só no log; nunca contém certificado, senha ou CSC.
    AReply.Log.Error(Format('%s fiscal_provider_unavailable: %s',
      [AReply.RequestId, EFiscalProviderUnavailable(E).Detail]));
    AReply.Fail(502, 'fiscal_provider_unavailable');
  end
  else
    Result := False;
end;

initialization
  RegisterErrorHandler(Handle);

end.
