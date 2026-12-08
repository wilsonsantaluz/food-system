unit RhemAliceFood.Application.Fiscal.SaveFiscalLogo;

// Logotipo da empresa no DANFE: PNG, JPEG ou BMP até 512 KB (companies.write / companies.read).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Entities.FiscalSettings, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Application.Fiscal.DocumentUseCase;

type
  TSaveFiscalLogo = class(TFiscalDocumentUseCase)
  public
    procedure Execute(const AToken, ACompanyId, AMediaType: string; const AContent: TBytes;
      const ARequestId, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Fiscal,
  RhemAliceFood.Domain.Rules.Printing;

function LogoMediaType(const AContent: TBytes): string;
begin
  Result := '';
  if (Length(AContent) > 8) and (AContent[0] = $89) and (AContent[1] = $50) and (AContent[2] = $4E) and
    (AContent[3] = $47) then
    Result := 'image/png'
  else if (Length(AContent) > 3) and (AContent[0] = $FF) and (AContent[1] = $D8) and (AContent[2] = $FF) then
    Result := 'image/jpeg'
  else if (Length(AContent) > 2) and (AContent[0] = $42) and (AContent[1] = $4D) then
    Result := 'image/bmp';
end;

procedure TSaveFiscalLogo.Execute(const AToken, ACompanyId, AMediaType: string; const AContent: TBytes;
  const ARequestId, AOrigin: string);
var Context: TAccessContext;
begin
  Context := StartCompany(AToken, ACompanyId, 'companies.write', ARequestId, AOrigin);
  try
    if (Length(AContent) = 0) or (Length(AContent) > 512 * 1024) then
      raise EDomainValidation.Create('invalid_field:data_base64');
    // O tipo vem do conteúdo (assinatura do arquivo), não do que o cliente declarou.
    if (LogoMediaType(AContent) = '') or (LogoMediaType(AContent) <> AMediaType) then
      raise EDomainValidation.Create('invalid_field:media_type');
    FRepository.SaveLogo(Context.Scope.CompanyId, AMediaType, AContent, Context.Identity.UserId);
    FRecords.Audit('companies.logo', Context.Scope.CompanyId, Context);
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
