unit RhemAliceFood.Application.Fiscal.ListFiscalDocuments;

// Caso de uso: ListFiscalDocuments.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Entities.FiscalSettings, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Application.Fiscal.DocumentUseCase;

type
  TListFiscalDocuments = class(TFiscalDocumentUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AStatus: string; const ALimit: Integer;
      const ARequestId, AOrigin: string): TArray<TFiscalDocument>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Fiscal,
  RhemAliceFood.Domain.Rules.Printing;

function TListFiscalDocuments.Execute(const AToken, AEstablishmentId, AStatus: string; const ALimit: Integer;
  const ARequestId, AOrigin: string): TArray<TFiscalDocument>;
var Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'fiscal.read', ARequestId, AOrigin);
  try
    if (AStatus <> '') and (IndexStr(AStatus, ['open', 'pending', 'contingency', 'authorized', 'rejected', 'denied',
      'cancelled']) < 0) then
      raise EDomainValidation.Create('invalid_field:status');
    if (ALimit < 1) or (ALimit > 200) then
      raise EDomainValidation.Create('invalid_field:limit');
    Result := FRepository.List(Context.Scope.EstablishmentId, AStatus, ALimit);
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
