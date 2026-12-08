unit RhemAliceFood.Application.Fiscal.GetFiscalDocument;

// Caso de uso: GetFiscalDocument.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Fiscal.Settings, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Application.Fiscal.DocumentUseCase;

type
  TGetFiscalDocument = class(TFiscalDocumentUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AWithXml: Boolean;
      const ARequestId, AOrigin: string): TFiscalDocument;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Fiscal.Rules,
  RhemAliceFood.Domain.Printing.Rules;

function TGetFiscalDocument.Execute(const AToken, AEstablishmentId, AId: string; const AWithXml: Boolean;
  const ARequestId, AOrigin: string): TFiscalDocument;
var Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'fiscal.read', ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) or
      not FRepository.Find(Context.Scope.EstablishmentId, LowerCase(AId), AWithXml, Result) then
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
