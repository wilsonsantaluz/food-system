unit RhemAliceFood.Application.Fiscal.SaveFiscalCertificate;

// Caso de uso: SaveFiscalCertificate.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Entities.FiscalSettings,
  RhemAliceFood.Application.Fiscal.SettingsPorts, RhemAliceFood.Application.Fiscal.SettingsUseCase;

type
  TSaveFiscalCertificate = class(TFiscalSettingsUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const APfx: TBytes; const APassword: string;
      const ARequestId, AOrigin: string): TFiscalSettings;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TSaveFiscalCertificate.Execute(const AToken, AEstablishmentId: string; const APfx: TBytes;
  const APassword: string; const ARequestId, AOrigin: string): TFiscalSettings;
var
  Context: TAccessContext;
  Info: TCertificateInfo;
  Cnpj: string;
begin
  // O PFX é aberto antes da transação (operação local, sem bloquear o banco).
  try
    Info := FInspector.Inspect(APfx, APassword);
  except
    on E: ECertificateInvalid do
      raise EDomainValidation.Create(E.Message);
  end;
  Context := Start(AToken, LowerCase(AEstablishmentId), True, ARequestId, AOrigin);
  try
    Load(Context.Scope.EstablishmentId);
    Cnpj := FRepository.EstablishmentCnpj(Context.Scope.EstablishmentId);
    if (Cnpj <> '') and (Info.Document <> Cnpj) then
      raise EDomainValidation.Create('certificate_document_mismatch');
    if Info.ExpiresAt <= UtcNowIso then
      raise EDomainValidation.Create('certificate_expired');
    FRepository.SaveCertificate(Context.Scope.EstablishmentId, FVault.Protect(APfx),
      FVault.Protect(TEncoding.UTF8.GetBytes(APassword)), Info);
    FRecords.Audit('fiscal.certificate.save', Context.Scope.EstablishmentId, Context);
    Result := Load(Context.Scope.EstablishmentId);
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
