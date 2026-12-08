unit RhemAliceFood.Application.Printing.PrintTrackingReceipt;

// Fase G: comprovante não fiscal de acompanhamento (balcão/retirada), com QR e link do pedido.
// O token já foi emitido pelo serviço do painel; nada aqui toca XML, NFC-e ou dados fiscais.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Domain.Printing.Rules, RhemAliceFood.Application.Printing.Ports,
  RhemAliceFood.Application.Printing.UseCase;

type
  TPrintTrackingReceipt = class(TPrintUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AOrderId, ABaseUrl, ATrackingToken,
      ARequestId, AOrigin: string): TPrintJob;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Generics.Collections,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Core.Formats;

function HoursAgoText(const AHours: Integer): string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"',
    TTimeZone.Local.ToUniversalTime(IncHour(Now, -AHours)));
end;

function TPrintTrackingReceipt.Execute(const AToken, AEstablishmentId, AOrderId, ABaseUrl, ATrackingToken,
  ARequestId, AOrigin: string): TPrintJob;
var
  Context: TAccessContext;
  Order: TOrder;
  Job: TPrintJob;
  Base, Url, Code, Company: string;
begin
  Context := Start(AToken, AEstablishmentId, 'print_jobs.write', ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AOrderId)) or
      not FOrders.Find(Context.Scope.EstablishmentId, LowerCase(AOrderId), True, Order) then
      raise ERecordNotFound.Create('not_found');
    if (Order.Channel <> 'counter') and (Order.Channel <> 'pickup') then
      raise EOrderConflict.Create('tracking_not_supported');
    if Order.Status = osCancelled then
      raise EOrderConflict.Create('order_cancelled');
    if (ATrackingToken = '') or (Length(ATrackingToken) > 128) then
      raise EDomainValidation.Create('invalid_field:tracking_token');
    Base := Trim(ABaseUrl);
    while Base.EndsWith('/') do Base := Base.Substring(0, Base.Length - 1);
    if (Length(Base) > 220) or (Length(Base) < 8) or
      (not (Base.StartsWith('http://', True) or Base.StartsWith('https://', True))) or
      (Pos(' ', Base) > 0) or (Pos(#9, Base) > 0) then
      raise EDomainValidation.Create('invalid_field:base_url');
    Url := Base + '/rastreio#t={{TRACKING_TOKEN}}';
    if Order.CallNumber <> '' then Code := Order.CallNumber
    else Code := IntToStr(Order.Number);
    Company := FRepository.CompanyName(Order.CompanyId);
    Job := NewJob(Order, 'tracking', 'manual', Context.Identity.UserId, False);
    Job.TrackingToken := ATrackingToken;
    Job.Columns := 48;
    Job.Content :=
      'COMPROVANTE NAO FISCAL' + sLineBreak +
      'ACOMPANHAMENTO DO PEDIDO' + sLineBreak +
      StringOfChar('-', Job.Columns) + sLineBreak +
      Company + sLineBreak +
      'Pedido: ' + Code + sLineBreak +
      'Acompanhe pelo QR abaixo ou pelo link:' + sLineBreak +
      Url + sLineBreak +
      '[[QR:' + Url + ']]' + sLineBreak +
      'Use a camera do celular na rede do restaurante.' + sLineBreak +
      'Este comprovante nao e documento fiscal.' + sLineBreak +
      'Nao substitui a NFC-e.' + sLineBreak;
    FRepository.PurgeTracking(Order.EstablishmentId, HoursAgoText(30 * 24));
    FRepository.InsertJob(Job);
    FRecords.Audit('print_jobs.tracking', Order.Id, Context);
    Result := LoadJob(Context, Job.Id);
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
