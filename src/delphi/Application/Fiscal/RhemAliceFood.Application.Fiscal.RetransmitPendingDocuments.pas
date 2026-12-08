unit RhemAliceFood.Application.Fiscal.RetransmitPendingDocuments;

// Caso de uso: RetransmitPendingDocuments.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Entities.FiscalSettings, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Application.Fiscal.DocumentUseCase;

type
  TRetransmitPendingDocuments = class(TFiscalDocumentUseCase)
  public
    function Execute(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TRetransmitSummary;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Fiscal,
  RhemAliceFood.Domain.Rules.Printing;

function TRetransmitPendingDocuments.Execute(const AToken, AEstablishmentId, ARequestId,
  AOrigin: string): TRetransmitSummary;
var
  Context: TAccessContext;
  Documents: TArray<TFiscalDocument>;
  Document: TFiscalDocument;
begin
  Result := Default(TRetransmitSummary);
  Context := Start(AToken, AEstablishmentId, 'fiscal.emit', ARequestId, AOrigin);
  try
    // Pendentes e contingências, mais antigos primeiro (rejeitadas pedem correção antes).
    Documents := FRepository.List(Context.Scope.EstablishmentId, 'open', 50);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
  for Document in Documents do
  begin
    Inc(Result.Processed);
    try
      case IndexStr(RetransmitDocument(Context, Document.Id).Status,
        ['authorized', 'contingency', 'pending', 'rejected', 'denied']) of
        0: Inc(Result.Authorized);
        1: Inc(Result.Contingency);
        2: Inc(Result.Pending);
      else
        Inc(Result.Rejected);
      end;
    except
      Inc(Result.Pending);
    end;
  end;
end;

end.
