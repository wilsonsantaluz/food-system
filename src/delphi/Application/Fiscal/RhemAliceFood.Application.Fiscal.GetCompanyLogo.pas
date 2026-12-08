unit RhemAliceFood.Application.Fiscal.GetCompanyLogo;

// Caso de uso: GetCompanyLogo.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Fiscal.Settings, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Application.Fiscal.DocumentUseCase;

type
  TGetCompanyLogo = class(TFiscalDocumentUseCase)
  public
    function Execute(const AToken, ACompanyId, ARequestId, AOrigin: string; out AMediaType: string): TBytes;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Fiscal.Rules,
  RhemAliceFood.Domain.Printing.Rules;

function TGetCompanyLogo.Execute(const AToken, ACompanyId, ARequestId, AOrigin: string;
  out AMediaType: string): TBytes;
var Context: TAccessContext;
begin
  Context := StartCompany(AToken, ACompanyId, 'companies.read', ARequestId, AOrigin);
  try
    if not FRepository.ReadLogo(Context.Scope.CompanyId, AMediaType, Result) then
      raise ERecordNotFound.Create('not_found');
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
