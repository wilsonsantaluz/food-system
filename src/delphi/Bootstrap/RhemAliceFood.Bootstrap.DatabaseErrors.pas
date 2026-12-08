unit RhemAliceFood.Bootstrap.DatabaseErrors;

// Falhas do banco no contrato HTTP.

interface

implementation

uses
  System.SysUtils, RhemAliceFood.Api.Core.Errors, RhemAliceFood.Infrastructure.Core.DatabaseErrors;

function Handle(const E: Exception; const AReply: TErrorReply): Boolean;
var
  Detail: string;
  Failure: TDatabaseFailure;
begin
  Failure := ClassifyDatabaseError(E, Detail);
  Result := Failure <> dfNone;
  if not Result then
    Exit;
  AReply.Log.Error(AReply.RequestId + ' ' + Detail);
  // Banco temporariamente ocupado ou indisponível: o cliente pode repetir.
  if Failure = dfBusy then
    AReply.FailAndRetry(503, 'database_busy', 1)
  else
    AReply.Fail(500, 'internal_error');
end;

initialization
  RegisterErrorHandler(Handle);

end.
