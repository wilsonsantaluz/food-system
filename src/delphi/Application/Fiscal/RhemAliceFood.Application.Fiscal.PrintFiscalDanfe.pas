unit RhemAliceFood.Application.Fiscal.PrintFiscalDanfe;

// Caso de uso: PrintFiscalDanfe.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Fiscal.Settings, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Application.Fiscal.DocumentUseCase;

type
  TPrintFiscalDanfe = class(TFiscalDocumentUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TFiscalDocument;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Fiscal.Rules,
  RhemAliceFood.Domain.Printing.Rules;

function TPrintFiscalDanfe.Execute(const AToken, AEstablishmentId, AId, ARequestId,
  AOrigin: string): TFiscalDocument;
var
  Context: TAccessContext;
  Order: TOrder;
  Settings: TFiscalSettings;
  Cnpj: string;
  Pfx, Password, Csc: TBytes;
  Request: TNfceRequest;
begin
  Context := Start(AToken, AEstablishmentId, 'print_jobs.write', ARequestId, AOrigin);
  try
    Result := LoadDocument(Context, AId);
    if (Result.Status <> 'authorized') and (Result.Status <> 'contingency') then
      raise EOrderConflict.Create('document_not_authorized');
    if not FOrders.Find(Context.Scope.EstablishmentId, Result.OrderId, True, Order) then
      raise ERecordNotFound.Create('not_found');
    LoadEmitter(Context.Scope.EstablishmentId, Settings, Cnpj, Pfx, Password, Csc);
    Request := BuildRequest(Order, FRepository.ItemTaxes(Order.CompanyId, Order.Id), Cnpj, Result.Series,
      Result.Number);
    try
      Request.IssuedAt := ISO8601ToDate(Result.IssuedAt, False);
    except
      on EConvertError do ;
    end;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
  EnqueueDanfe(Result, Request, Settings, True, Context.Identity.UserId);
end;

end.
