unit RhemAliceFood.Application.Fiscal.DeleteFiscalLogo;

// Caso de uso: DeleteFiscalLogo.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Entities.FiscalSettings, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Application.Fiscal.DocumentUseCase;

type
  TDeleteFiscalLogo = class(TFiscalDocumentUseCase)
  public
    procedure Execute(const AToken, ACompanyId, ARequestId, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Fiscal,
  RhemAliceFood.Domain.Rules.Printing;

procedure TDeleteFiscalLogo.Execute(const AToken, ACompanyId, ARequestId, AOrigin: string);
var Context: TAccessContext;
begin
  Context := StartCompany(AToken, ACompanyId, 'companies.write', ARequestId, AOrigin);
  try
    FRepository.DeleteLogo(Context.Scope.CompanyId);
    FRecords.Audit('companies.logo_delete', Context.Scope.CompanyId, Context);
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
