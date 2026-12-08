unit RhemAliceFood.Application.Fiscal.RetransmitFiscalDocument;

// Caso de uso: RetransmitFiscalDocument.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Entities.FiscalSettings, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Application.Fiscal.DocumentUseCase;

type
  TRetransmitFiscalDocument = class(TFiscalDocumentUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TFiscalDocument;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Fiscal,
  RhemAliceFood.Domain.Rules.Printing;

function TRetransmitFiscalDocument.Execute(const AToken, AEstablishmentId, AId, ARequestId,
  AOrigin: string): TFiscalDocument;
var Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'fiscal.emit', ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) then raise ERecordNotFound.Create('not_found');
    FRecords.Audit('fiscal.retransmit', LowerCase(AId), Context);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
  Result := RetransmitDocument(Context, LowerCase(AId));
end;

end.
