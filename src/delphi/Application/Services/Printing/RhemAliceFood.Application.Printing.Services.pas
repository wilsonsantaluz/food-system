unit RhemAliceFood.Application.Printing.Services;

// Impressão (transversal, ADR-0028): fila de impressão, tickets da comanda, recibo de rastreio,
// resultado informado pelo Desktop e reimpressão.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Domain.Printing.Rules, RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Core.Service;

type
  TPrintService = class
  strict private
    FWork: IUnitOfWork;
    FRepository: IPrintRepository;
    FOrders: IOrderRepository;
    FRecords: IScopeDirectory;
    FAuthorizer: IAuthorizer;
    FSecurity: ISessionAuthenticator;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    function LoadJob(const AContext: TAccessContext; const AId: string): TPrintJob;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IPrintRepository;
      const AOrders: IOrderRepository; const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer;
      const ASecurity: ISessionAuthenticator);
    destructor Destroy; override;
    function GetPrintJob(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TPrintJob;
    function ListPrintJobs(const ACaller: TCaller; const AEstablishmentId: string; const AStatus: string; const AOrderId: string; const ALimit: Integer): TArray<TPrintJob>;
    function PrintOrderTicket(const ACaller: TCaller; const AEstablishmentId: string; const AOrderId: string; const AKind: string): TArray<TPrintJob>;
    function PrintTrackingReceipt(const ACaller: TCaller; const AEstablishmentId: string; const AOrderId: string; const ABaseUrl: string; const ATrackingToken: string): TPrintJob;
    function ReportPrintJob(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AStatus: string; const AError: string): TPrintJob;
    function ReprintJob(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TPrintJob;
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

function UtcNowText: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"',
    TTimeZone.Local.ToUniversalTime(Now));
end;

{ TPrintService }

constructor TPrintService.Create(const AWork: IUnitOfWork; const ARepository: IPrintRepository;
  const AOrders: IOrderRepository; const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer;
  const ASecurity: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FOrders := AOrders;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
end;

destructor TPrintService.Destroy;
begin
  inherited;
end;

procedure TPrintService.Fail(const E: Exception);
begin
  if not FWork.IsActive then Exit;
  if (E is EAccessForbidden) or (E is ESessionDenied) then FWork.Commit else FWork.Rollback;
end;

function TPrintService.Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
  CompanyId, Establishment: string;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Establishment := LowerCase(AEstablishmentId);
    if not IsCanonicalId(Establishment) or not FRecords.ResolveEstablishment(Establishment, CompanyId) then
      raise ERecordNotFound.Create('not_found');
    Scope.EstablishmentId := Establishment;
    Scope.CompanyId := CompanyId;
    Result := FAuthorizer.Demand(Identity, APermission, Scope, False, ARequestId, AOrigin);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TPrintService.LoadJob(const AContext: TAccessContext; const AId: string): TPrintJob;
begin
  if not IsCanonicalId(LowerCase(AId)) or
    not FRepository.FindJob(AContext.Scope.EstablishmentId, LowerCase(AId), Result) then
    raise ERecordNotFound.Create('not_found');
end;

function TPrintService.GetPrintJob(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TPrintJob;
var Context: TAccessContext;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'print_jobs.read', ACaller.RequestId, ACaller.Origin);
  try
    Result := LoadJob(Context, AId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TPrintService.ListPrintJobs(const ACaller: TCaller; const AEstablishmentId: string; const AStatus: string; const AOrderId: string; const ALimit: Integer): TArray<TPrintJob>;
var Context: TAccessContext;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'print_jobs.read', ACaller.RequestId, ACaller.Origin);
  try
    if (AStatus <> '') and (AStatus <> 'open') and (AStatus <> 'pending') and (AStatus <> 'printed') and
      (AStatus <> 'failed') then
      raise EDomainValidation.Create('invalid_field:status');
    if (AOrderId <> '') and not IsCanonicalId(LowerCase(AOrderId)) then
      raise EDomainValidation.Create('invalid_field:order_id');
    if (ALimit < 1) or (ALimit > 200) then
      raise EDomainValidation.Create('invalid_field:limit');
    Result := FRepository.ListJobs(Context.Scope.EstablishmentId, AStatus, LowerCase(AOrderId), ALimit);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TPrintService.PrintOrderTicket(const ACaller: TCaller; const AEstablishmentId: string; const AOrderId: string; const AKind: string): TArray<TPrintJob>;
var
  Context: TAccessContext;
  Order: TOrder;
  Kind: TTicketKind;
  Job: TPrintJob;
  Ticket: TTicket;
  Payment: TOrderPayment;
  Line: TTicketPayment;
  Sent: TArray<string>;
  Item: TOrderItem;
  I: Integer;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'print_jobs.write', ACaller.RequestId, ACaller.Origin);
  try
    if not TPrintRules.ParseKind(AKind, Kind) then
      raise EDomainValidation.Create('invalid_field:kind');
    if not IsCanonicalId(LowerCase(AOrderId)) or
      not FOrders.Find(Context.Scope.EstablishmentId, LowerCase(AOrderId), True, Order) then
      raise ERecordNotFound.Create('not_found');
    if Kind = tkProduction then
    begin
      Sent := nil;
      for Item in Order.Items do
        if (Item.Kind = 'product') and (Item.Status = isSent) then Sent := Sent + [Item.Id];
      if Length(Sent) = 0 then
        raise EOrderConflict.Create('nothing_sent');
      // Reimpressão manual da produção: vai para os setores mesmo sem impressão automática.
      Result := EnqueueProduction(FRepository, Order, Sent, 'manual', True, False, Context.Identity.UserId);
    end
    else
    begin
      if Order.Status = osCancelled then
        raise EOrderConflict.Create('order_cancelled');
      if (Kind = tkReceipt) and (Length(Order.Payments) = 0) then
        raise EOrderConflict.Create('nothing_paid');
      Job := NewJob(Order, TPrintRules.KindText(Kind), 'manual', Context.Identity.UserId, False);
      Ticket := TicketFor(FRepository, Order, Kind, False, Job.Columns);
      Ticket.CompanyName := FRepository.CompanyName(Order.CompanyId);
      Ticket.Lines := TicketLines(Order, nil, True);
      Ticket.SubtotalCents := Order.SubtotalCents;
      Ticket.ServiceFeeCents := Order.ServiceFeeCents;
      Ticket.DeliveryFeeCents := Order.DeliveryFeeCents;
      Ticket.DiscountCents := Order.DiscountCents;
      Ticket.TotalCents := Order.TotalCents;
      Ticket.PaidCents := Order.PaidCents;
      Ticket.ChangeCents := Order.ChangeCents;
      for Payment in Order.Payments do
      begin
        Line.Description := Payment.MethodDescription;
        Line.AmountCents := Payment.AmountCents;
        Ticket.Payments := Ticket.Payments + [Line];
      end;
      Job.Content := TPrintRules.Build(Ticket);
      FRepository.InsertJob(Job);
      Result := [Job];
    end;
    FRecords.Audit('print_jobs.' + TPrintRules.KindText(Kind), Order.Id, Context);
    for I := 0 to High(Result) do
      Result[I] := LoadJob(Context, Result[I].Id);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TPrintService.PrintTrackingReceipt(const ACaller: TCaller; const AEstablishmentId: string; const AOrderId: string; const ABaseUrl: string; const ATrackingToken: string): TPrintJob;
var
  Context: TAccessContext;
  Order: TOrder;
  Job: TPrintJob;
  Base, Url, Code, Company: string;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'print_jobs.write', ACaller.RequestId, ACaller.Origin);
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

function TPrintService.ReportPrintJob(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AStatus: string; const AError: string): TPrintJob;
var
  Context: TAccessContext;
  Job: TPrintJob;
  Error: string;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'print_jobs.write', ACaller.RequestId, ACaller.Origin);
  try
    if (AStatus <> 'printed') and (AStatus <> 'failed') then
      raise EDomainValidation.Create('invalid_field:status');
    Error := Trim(AError);
    if AStatus = 'printed' then Error := '';
    if Length(Error) > 250 then Error := Copy(Error, 1, 250);
    if not IsCanonicalId(LowerCase(AId)) or not FRepository.LockJob(Context.Scope.EstablishmentId, LowerCase(AId)) then
      raise ERecordNotFound.Create('not_found');
    Job := LoadJob(Context, AId);
    if Job.Status = 'printed' then
      raise EOrderConflict.Create('job_already_printed');
    FRepository.SaveResult(Job.Id, AStatus, Error, Context.Identity.UserId, UtcNowText);
    FRecords.Audit('print_jobs.' + AStatus, Job.Id, Context);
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

function TPrintService.ReprintJob(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TPrintJob;
const
  Mark = '*** REIMPRESSÃO ***';
var
  Context: TAccessContext;
  Source: TPrintJob;
  Width: Integer;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'print_jobs.write', ACaller.RequestId, ACaller.Origin);
  try
    Source := LoadJob(Context, AId);
    Result := Source;
    Result.Id := NewId;
    Result.Origin := 'manual';
    Result.Status := 'pending';
    Result.Reprint := True;
    Result.ReprintOf := Source.Id;
    Result.Attempts := 0;
    Result.LastError := '';
    Result.PrintedBy := '';
    Result.PrintedAt := '';
    Result.CreatedBy := Context.Identity.UserId;
    // O texto é o mesmo do original (o pedido pode ter mudado), com a marca no topo.
    // Trabalho de rastreio: volta ao marcador antes de persistir; o token é cifrado de novo.
    if Source.TrackingToken <> '' then
      Result.Content := Result.Content.Replace(Source.TrackingToken, '{{TRACKING_TOKEN}}');
    if Pos(Mark, Source.Content) = 0 then
    begin
      Width := Source.Columns;
      Result.Content := StringOfChar(' ', (Width - Length(Mark)) div 2) + Mark + sLineBreak + Result.Content;
    end;
    FRepository.InsertJob(Result);
    FRecords.Audit('print_jobs.reprint', Result.Id, Context);
    Result := LoadJob(Context, Result.Id);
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
