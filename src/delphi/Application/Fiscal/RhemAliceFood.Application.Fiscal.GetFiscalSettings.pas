unit RhemAliceFood.Application.Fiscal.GetFiscalSettings;

// Caso de uso: GetFiscalSettings.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Entities.FiscalSettings,
  RhemAliceFood.Application.Fiscal.SettingsPorts, RhemAliceFood.Application.Fiscal.SettingsUseCase;

type
  TGetFiscalSettings = class(TFiscalSettingsUseCase)
  public
    function Execute(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TFiscalSettings;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TGetFiscalSettings.Execute(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TFiscalSettings;
begin
  Start(AToken, LowerCase(AEstablishmentId), False, ARequestId, AOrigin);
  try
    Result := Load(LowerCase(AEstablishmentId));
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
