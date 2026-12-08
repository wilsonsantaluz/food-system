unit RhemAliceFood.Application.Fiscal.ListFiscalInvalidations;

// Caso de uso: ListFiscalInvalidations.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Entities.FiscalSettings, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Application.Fiscal.DocumentUseCase;

type
  TListFiscalInvalidations = class(TFiscalDocumentUseCase)
  public
    function Execute(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TArray<TFiscalInvalidation>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Fiscal,
  RhemAliceFood.Domain.Rules.Printing;

function TListFiscalInvalidations.Execute(const AToken, AEstablishmentId, ARequestId,
  AOrigin: string): TArray<TFiscalInvalidation>;
var Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'fiscal.read', ARequestId, AOrigin);
  try
    Result := FRepository.Invalidations(Context.Scope.EstablishmentId);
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
