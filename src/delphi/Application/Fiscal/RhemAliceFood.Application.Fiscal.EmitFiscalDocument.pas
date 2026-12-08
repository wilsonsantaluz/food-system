unit RhemAliceFood.Application.Fiscal.EmitFiscalDocument;

// AAutomatic: chamada pelo pagamento que quitou o pedido (exige só payments.write; com a NFC-e
// desligada não faz nada).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Entities.FiscalSettings, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Application.Fiscal.DocumentUseCase;

type
  TEmitFiscalDocument = class(TFiscalDocumentUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AOrderId: string; const AAutomatic: Boolean;
      const ARequestId, AOrigin: string; out AFound: Boolean): TFiscalDocument;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Fiscal,
  RhemAliceFood.Domain.Rules.Printing;

function TEmitFiscalDocument.Execute(const AToken, AEstablishmentId, AOrderId: string; const AAutomatic: Boolean;
  const ARequestId, AOrigin: string; out AFound: Boolean): TFiscalDocument;
var
  Context: TAccessContext;
  Order: TOrder;
  Settings: TFiscalSettings;
  Cnpj: string;
  Pfx, Password, Csc: TBytes;
  Request: TNfceRequest;
  Creds: TFiscalCredentials;
  Series, Number: Integer;
  Permission: string;
begin
  AFound := False;
  if AAutomatic then Permission := 'payments.write' else Permission := 'fiscal.emit';
  Context := Start(AToken, AEstablishmentId, Permission, ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AOrderId)) or
      not FOrders.Find(Context.Scope.EstablishmentId, LowerCase(AOrderId), True, Order) then
      raise ERecordNotFound.Create('not_found');
    // gb_dfe: nota já emitida (com ou sem protocolo) não é emitida de novo; retransmite-se.
    if FRepository.FindByOrder(Context.Scope.EstablishmentId, Order.Id, Result) then
    begin
      AFound := True;
      FWork.Commit;
      Exit;
    end;
    if Order.Status <> osPaid then
      raise EOrderConflict.Create('order_not_paid');
    if not FSettings.Find(Context.Scope.EstablishmentId, Settings) or not Settings.NfceEnabled then
    begin
      if AAutomatic then
      begin
        FWork.Commit;
        Result := Default(TFiscalDocument);
        Exit;
      end;
      raise EOrderConflict.Create('nfce_disabled');
    end;
    LoadEmitter(Context.Scope.EstablishmentId, Settings, Cnpj, Pfx, Password, Csc);
    if not FRepository.ReserveNumber(Context.Scope.EstablishmentId, Series, Number) then
      raise EOrderConflict.Create('nfce_disabled');
    Request := BuildRequest(Order, FRepository.ItemTaxes(Order.CompanyId, Order.Id), Cnpj, Series, Number);
    Result := Default(TFiscalDocument);
    Result.Id := NewId;
    Result.CompanyId := Order.CompanyId;
    Result.EstablishmentId := Order.EstablishmentId;
    Result.OrderId := Order.Id;
    Result.OrderNumber := Order.Number;
    Result.Model := 65;
    Result.Series := Series;
    Result.Number := Number;
    if Settings.Production then Result.Environment := 1 else Result.Environment := 2;
    Result.EmissionType := 1;
    Result.Status := 'pending';
    Result.IssuedAt := UtcNowText;
    Result.TotalCents := Request.TotalCents;
    Result.CustomerDocument := Order.CustomerDocument;
    Result.Version := 1;
    FRepository.Insert(Result);
    FRecords.Audit('fiscal.emit', Result.Id, Context);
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
    Process(Result, Request, Settings, Creds, Context.Identity.UserId);
  finally
    Wipe(Creds);
  end;
  Result := Reload(Result.EstablishmentId, Result.Id);
end;

end.
