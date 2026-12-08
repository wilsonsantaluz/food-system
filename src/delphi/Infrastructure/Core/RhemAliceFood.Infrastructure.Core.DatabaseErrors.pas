unit RhemAliceFood.Infrastructure.Core.DatabaseErrors;

// Classifica falhas do FireDAC. O detalhe para o log traz só tipo e código: nunca SQL,
// parâmetros ou dados.

interface

uses
  System.SysUtils;

type
  TDatabaseFailure = (dfNone, dfBusy, dfFailed);

function ClassifyDatabaseError(const E: Exception; out ADetail: string): TDatabaseFailure;

implementation

uses
  FireDAC.Stan.Error, FireDAC.Stan.Intf;

function ClassifyDatabaseError(const E: Exception; out ADetail: string): TDatabaseFailure;
begin
  ADetail := '';
  if E is EFDDBEngineException then
  begin
    ADetail := Format('%s kind=%d code=%d', [E.ClassName, Ord(EFDDBEngineException(E).Kind),
      EFDDBEngineException(E).ErrorCode]);
    if EFDDBEngineException(E).Kind in [ekRecordLocked, ekServerGone] then
      Result := dfBusy
    else
      Result := dfFailed;
  end
  else if E is EFDException then
  begin
    // Erro do FireDAC fora do driver (parâmetro, comando).
    ADetail := Format('%s fdcode=%d', [E.ClassName, EFDException(E).FDCode]);
    Result := dfFailed;
  end
  else
    Result := dfNone;
end;

end.
