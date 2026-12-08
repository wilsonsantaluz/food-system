unit RhemAliceFood.Application.Fiscal.CancelFiscalDocument;

// Caso de uso: CancelFiscalDocument.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Entities.FiscalSettings, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Application.Fiscal.DocumentUseCase;

type
  TCancelFiscalDocument = class(TFiscalDocumentUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, AReason, ARequestId, AOrigin: string): TFiscalEventResult;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Fiscal,
  RhemAliceFood.Domain.Rules.Printing;

function TCancelFiscalDocument.Execute(const AToken, AEstablishmentId, AId, AReason, ARequestId,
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
  Context := Start(AToken, AEstablishmentId, 'fiscal.cancel', ARequestId, AOrigin);
  try
    try
      TFiscalRules.CheckJustification(AReason);
    except
      on E: EFiscalRule do raise EDomainValidation.Create(E.Message);
    end;
    Document := LoadDocument(Context, AId);
    if Document.Status <> 'authorized' then
      raise EOrderConflict.Create('document_not_authorized');
    LoadEmitter(Context.Scope.EstablishmentId, Settings, Cnpj, Pfx, Password, Csc);
    FRecords.Audit('fiscal.cancel', Document.Id, Context);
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
    Reply := FProvider.CancelNfce(Settings, Creds, Document.AccessKey, Document.Protocol, Trim(AReason));
  finally
    Wipe(Creds);
  end;
  if Reply.Code in [135, 136, 155] then
  begin
    Document.Status := 'cancelled';
    Document.CancelProtocol := Reply.Protocol;
    Document.CancelReason := Trim(AReason);
    Document.CancelledAt := Reply.ReceivedAt;
    if Document.CancelledAt = '' then Document.CancelledAt := UtcNowText;
  end;
  Persist(Document, 'cancel', Reply.Code, Reply.Reason, Reply.Protocol, Context.Identity.UserId);
  if Document.Status <> 'cancelled' then
    raise EFiscalEventRejected.Create(Format('fiscal_rejected:%d:%s', [Reply.Code, Reply.Reason]));
  Result.Document := Reload(Document.EstablishmentId, Document.Id);
  Result.Code := Reply.Code;
  Result.Reason := Reply.Reason;
  Result.Protocol := Reply.Protocol;
end;

end.
