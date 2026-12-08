unit RhemAliceFood.Application.Fiscal.CheckFiscalService;

// Consulta o status do serviço da SEFAZ da UF da filial com o certificado dela.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Entities.FiscalSettings,
  RhemAliceFood.Application.Fiscal.SettingsPorts, RhemAliceFood.Application.Fiscal.SettingsUseCase;

type
  TCheckFiscalService = class(TFiscalSettingsUseCase)
  public
    function Execute(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TFiscalServiceStatus;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TCheckFiscalService.Execute(const AToken, AEstablishmentId, ARequestId,
  AOrigin: string): TFiscalServiceStatus;
var
  Settings: TFiscalSettings;
  Pfx, Password, Csc: TBytes;
  Credentials: TFiscalCredentials;
begin
  Start(AToken, LowerCase(AEstablishmentId), False, ARequestId, AOrigin);
  try
    Settings := Load(LowerCase(AEstablishmentId));
    if Settings.State = '' then
      raise EDomainValidation.Create('fiscal_required:state');
    if not FRepository.ReadSecrets(Settings.EstablishmentId, Pfx, Password, Csc) then
      raise EDomainValidation.Create('fiscal_required:certificate');
    // A SEFAZ é chamada fora da transação (ADR-0013): o banco não fica preso à rede.
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
  Credentials.Pfx := FVault.Unprotect(Pfx);
  try
    Credentials.Password := TEncoding.UTF8.GetString(FVault.Unprotect(Password));
    if Length(Csc) > 0 then
      Credentials.CscToken := TEncoding.UTF8.GetString(FVault.Unprotect(Csc));
    Result := FProvider.ServiceStatus(Settings, Credentials);
  finally
    if Length(Credentials.Pfx) > 0 then
      FillChar(Credentials.Pfx[0], Length(Credentials.Pfx), 0);
    Credentials.Password := '';
    Credentials.CscToken := '';
  end;
end;

end.
