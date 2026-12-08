unit RhemAliceFood.Application.Fiscal.ConsultFiscalDocument;

// Caso de uso: ConsultFiscalDocument.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Entities.FiscalSettings, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Application.Fiscal.DocumentUseCase;

type
  TConsultFiscalDocument = class(TFiscalDocumentUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TFiscalEventResult;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Fiscal,
  RhemAliceFood.Domain.Rules.Printing;

function TConsultFiscalDocument.Execute(const AToken, AEstablishmentId, AId, ARequestId,
  AOrigin: string): TFiscalEventResult;
var
  Context: TAccessContext;
  Document: TFiscalDocument;
  Settings: TFiscalSettings;
  Cnpj: string;
  Pfx, Password, Csc: TBytes;
  Creds: TFiscalCredentials;
  Reply: TFiscalReply;
begin
  Context := Start(AToken, AEstablishmentId, 'fiscal.emit', ARequestId, AOrigin);
  try
    Document := LoadDocument(Context, AId);
    if Document.AccessKey = '' then
      raise EOrderConflict.Create('document_without_key');
    LoadEmitter(Context.Scope.EstablishmentId, Settings, Cnpj, Pfx, Password, Csc);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
  Creds := Credentials(Pfx, Password, Csc);
  try
    Reply := FProvider.ConsultNfce(Settings, Creds, Document.AccessKey);
  finally
    Wipe(Creds);
  end;
  case TFiscalRules.Classify(Reply.Code) of
    foAuthorized:
      if Document.Status <> 'authorized' then
      begin
        Document.Status := 'authorized';
        Document.Protocol := Reply.Protocol;
        Document.StatusCode := Reply.Code;
        Document.StatusReason := Copy(Reply.Reason, 1, 255);
        Document.AuthorizedAt := Reply.ReceivedAt;
        if Document.AuthorizedAt = '' then Document.AuthorizedAt := UtcNowText;
      end;
    foCancelled:
      if Document.Status <> 'cancelled' then
      begin
        Document.Status := 'cancelled';
        Document.CancelProtocol := Reply.Protocol;
        if Document.CancelledAt = '' then Document.CancelledAt := UtcNowText;
      end;
  end;
  Persist(Document, 'consult', Reply.Code, Reply.Reason, Reply.Protocol, Context.Identity.UserId);
  Result.Document := Reload(Document.EstablishmentId, Document.Id);
  Result.Code := Reply.Code;
  Result.Reason := Reply.Reason;
  Result.Protocol := Reply.Protocol;
end;

end.
