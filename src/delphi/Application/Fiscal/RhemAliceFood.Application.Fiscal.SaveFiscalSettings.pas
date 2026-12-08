unit RhemAliceFood.Application.Fiscal.SaveFiscalSettings;

// AExpectedVersion = 0 cria (só quando ainda não existe). ACscToken: '' mantém o atual.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Entities.FiscalSettings,
  RhemAliceFood.Application.Fiscal.SettingsPorts, RhemAliceFood.Application.Fiscal.SettingsUseCase;

type
  TSaveFiscalSettings = class(TFiscalSettingsUseCase)
  public
    function Execute(const AToken: string; const ASettings: TFiscalSettings; const ACscToken: string;
      const AClearCsc: Boolean; const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TFiscalSettings;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TSaveFiscalSettings.Execute(const AToken: string; const ASettings: TFiscalSettings;
  const ACscToken: string; const AClearCsc: Boolean; const AExpectedVersion: Integer;
  const ARequestId, AOrigin: string): TFiscalSettings;
var
  Context: TAccessContext;
  Current, Target: TFiscalSettings;
  Exists: Boolean;
  C: Char;
begin
  Context := Start(AToken, LowerCase(ASettings.EstablishmentId), True, ARequestId, AOrigin);
  try
    Target := ASettings;
    Target.EstablishmentId := Context.Scope.EstablishmentId;
    Target.CompanyId := Context.Scope.CompanyId;
    Exists := FRepository.Find(Target.EstablishmentId, Current);
    if Exists and (AExpectedVersion = 0) then
      raise EFiscalPreconditionRequired.Create('if_match_required');
    if not Exists and (AExpectedVersion <> 0) then
      raise ERecordNotFound.Create('not_found');
    if Exists and (Current.Version <> AExpectedVersion) then
      raise EVersionConflict.Create('version_conflict');
    if ACscToken <> '' then
    begin
      if (Length(ACscToken) < 16) or (Length(ACscToken) > 36) then
        raise EDomainValidation.Create('invalid_field:csc_token');
      for C in ACscToken do
        if not CharInSet(C, ['0'..'9', 'A'..'Z', 'a'..'z']) then
          raise EDomainValidation.Create('invalid_field:csc_token');
    end;
    // Indicadores de segredos vêm do estado gravado, nunca do cliente.
    Target.CscConfigured := (ACscToken <> '') or (Exists and Current.CscConfigured and not AClearCsc);
    Target.CertificateConfigured := Exists and Current.CertificateConfigured;
    if Exists then
    begin
      Target.CertificateSubject := Current.CertificateSubject;
      Target.CertificateDocument := Current.CertificateDocument;
      Target.CertificateExpiresAt := Current.CertificateExpiresAt;
    end;
    Target.Validate(FRepository.EstablishmentCnpj(Target.EstablishmentId), UtcNowIso);
    if Exists then
    begin
      if not FRepository.Update(Target, AExpectedVersion) then
        raise EVersionConflict.Create('version_conflict');
    end
    else
      FRepository.Insert(Target);
    if ACscToken <> '' then
      FRepository.SaveCscToken(Target.EstablishmentId, FVault.Protect(TEncoding.UTF8.GetBytes(ACscToken)), False)
    else if AClearCsc then
      FRepository.SaveCscToken(Target.EstablishmentId, nil, True);
    FRecords.Audit('fiscal.settings.save', Target.EstablishmentId, Context);
    Result := Load(Target.EstablishmentId);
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
