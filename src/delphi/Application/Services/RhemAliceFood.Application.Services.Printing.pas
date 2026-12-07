unit RhemAliceFood.Application.Services.Printing;

// Caso de uso: fila de impressão (Fase 6). O servidor só monta o texto (Domain.Rules.Printing)
// e guarda o trabalho em print_jobs; o Desktop do caixa consulta a fila, imprime em ESC/POS
// (impressora do Windows ou IP e porta do setor) e informa o resultado.
//
// - Envio à produção (Orders.Send): um trabalho por setor, só quando a filial tem setor ativo
//   (PR-03: impressão opcional). Item cuja categoria não tem setor vai num trabalho sem setor.
// - Manual: comanda de produção (reimpressão de tudo o que foi enviado), pré-conta e
//   comprovante de pagamento; reimpressão de qualquer trabalho marcada "REIMPRESSÃO" (PR-04).

interface

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Services.Security, RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Application.Services.Orders, RhemAliceFood.Domain.Rules.Printing;

type
  TPrintJob = record
    Id, CompanyId, EstablishmentId, OrderId, Kind, Origin, Status, ReprintOf: string;
    SectorId, SectorName, PrinterName, PrinterHost: string;
    // Fase 8: DANFE NFC-e (kind fiscal), impresso pelo Desktop a partir do XML da nota.
    FiscalDocumentId: string;
    Content, LastError, CreatedBy, CreatedAt, PrintedBy, PrintedAt: string;
    // Fase H: token de rastreio apenas em memória; persistido cifrado pelo repositório.
    TrackingToken: string;
    // Fase 9.4: comanda gerada por envio do tablet (CreatedBy vazio).
    TerminalId: string;
    OrderNumber, PrinterPort, Columns, Attempts: Integer;
    Reprint: Boolean;
  end;

  TProductionSector = record
    Id, Name: string;
    Columns: Integer;
  end;

  // Setor de produção de cada item principal do pedido (pela categoria do produto).
  TItemSector = record
    ItemId, SectorId: string;
  end;

  IPrintRepository = interface
    ['{5B0D7C21-94E3-4A6F-8C12-3F9E6A1D2B47}']
    function ActiveSectors(const AEstablishmentId: string): TArray<TProductionSector>;
    function ItemSectors(const AEstablishmentId, AOrderId: string): TArray<TItemSector>;
    function UserName(const AUserId: string): string;
    function CompanyName(const ACompanyId: string): string;
    procedure InsertJob(const AJob: TPrintJob);
    procedure PurgeTracking(const AEstablishmentId, ABefore: string);
    function FindJob(const AEstablishmentId, AId: string; out AJob: TPrintJob): Boolean;
    // Trava o trabalho até o fim da transação; False se não existir na filial.
    function LockJob(const AEstablishmentId, AId: string): Boolean;
    function ListJobs(const AEstablishmentId, AStatus, AOrderId: string; const ALimit: Integer): TArray<TPrintJob>;
    procedure SaveResult(const AId, AStatus, AError, AUserId, AAt: string);
  end;

  // Implementa a fila que o serviço de pedidos chama ao enviar itens à produção.
  TProductionQueue = class(TInterfacedObject, IOrderPrintQueue)
  private
    FRepository: IPrintRepository;
  public
    constructor Create(const ARepository: IPrintRepository);
    procedure OrderSent(const AOrder: TOrder; const AItemIds: TArray<string>; const AUserId: string;
      const ATerminalId: string = '');
  end;

  TPrintService = class
  private
    FWork: IUnitOfWork;
    FRepository: IPrintRepository;
    FOrders: IOrderRepository;
    FRecords: IRecordRepository;
    FAuthorizer: IAuthorizer;
    FSecurity: TSecurityService;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    function LoadJob(const AContext: TAccessContext; const AId: string): TPrintJob;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IPrintRepository;
      const AOrders: IOrderRepository; const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer;
      ASecurity: TSecurityService);
    destructor Destroy; override;
    // AStatus: '' (todos), open (pending + failed), pending, printed ou failed. AOrderId opcional. Mais antigos primeiro.
    function List(const AToken, AEstablishmentId, AStatus, AOrderId: string; const ALimit: Integer;
      const ARequestId, AOrigin: string): TArray<TPrintJob>;
    function Read(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TPrintJob;
    // Resultado informado pelo Desktop: printed (final) ou failed (pode tentar de novo).
    function Report(const AToken, AEstablishmentId, AId, AStatus, AError, ARequestId, AOrigin: string): TPrintJob;
    function Reprint(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TPrintJob;
    // Impressão manual do pedido: production, bill ou receipt.
    function PrintOrder(const AToken, AEstablishmentId, AOrderId, AKind, ARequestId, AOrigin: string): TArray<TPrintJob>;
    // Fase G: comprovante não fiscal de acompanhamento (balcão/retirada), com QR e link do pedido.
    // O token já foi emitido pelo serviço do painel; nada aqui toca XML, NFC-e ou dados fiscais.
    function TrackingReceipt(const AToken, AEstablishmentId, AOrderId, ABaseUrl, ATrackingToken,
      ARequestId, AOrigin: string): TPrintJob;
  end;

  IPrintServiceFactory = interface
    ['{A3E1F6B8-2C47-4D90-9B5A-7E8C0D1F2A63}']
    function CreatePrintService: TPrintService;
  end;

// Monta e grava os trabalhos de produção dos itens informados (principais; os subitens vão junto).
// ARequireSectors: sem setor ativo na filial, não gera nada (impressão automática opcional).
function EnqueueProduction(const ARepository: IPrintRepository; const AOrder: TOrder;
  const AItemIds: TArray<string>; const AOrigin: string; const AReprint, ARequireSectors: Boolean;
  const AUserId: string; const ATerminalId: string = ''): TArray<TPrintJob>;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  System.DateUtils, System.Generics.Collections, RhemAliceFood.Domain.Exceptions,
  RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Resources;

function NewId: string;
begin
  Result := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
end;

function Contains(const AList: TArray<string>; const AValue: string): Boolean;
var Value: string;
begin
  for Value in AList do
    if Value = AValue then Exit(True);
  Result := False;
end;

function AddressText(const AAddress: TDeliveryAddress): string;

  procedure Join(const APart, ASeparator: string);
  begin
    if APart = '' then Exit;
    if Result <> '' then Result := Result + ASeparator;
    Result := Result + APart;
  end;

begin
  Result := '';
  Join(AAddress.Street, '');
  Join(AAddress.Number, ', ');
  Join(AAddress.Complement, ' - ');
  Join(AAddress.District, ' - ');
  Join(AAddress.City, ' - ');
  Join(AAddress.State, '/');
  Join(AAddress.Reference, '. Ref.: ');
end;

// Cabeçalho comum a todos os tipos, a partir do pedido.
function TicketFor(const ARepository: IPrintRepository; const AOrder: TOrder; const AKind: TTicketKind;
  const AReprint: Boolean; const AColumns: Integer): TTicket;
begin
  Result := Default(TTicket);
  Result.Kind := AKind;
  Result.Reprint := AReprint;
  Result.Columns := AColumns;
  Result.Number := AOrder.Number;
  Result.ChannelLabel := TPrintRules.ChannelLabel(AOrder.Channel);
  Result.When := FormatDateTime('dd/mm/yyyy hh:nn', Now);
  Result.Table := AOrder.TableIdentification;
  Result.CustomerName := AOrder.CustomerName;
  Result.CustomerPhone := AOrder.CustomerPhone;
  if AOrder.Channel = 'delivery' then
  begin
    Result.Address := AddressText(AOrder.DeliveryAddress);
    if AOrder.CourierId <> '' then Result.Courier := ARepository.UserName(AOrder.CourierId);
  end;
  Result.Note := AOrder.Note;
  Result.CallNumber := AOrder.CallNumber;
end;

// Linhas do pedido: cada item principal seguido dos seus adicionais e inclusos.
function TicketLines(const AOrder: TOrder; const AItemIds: TArray<string>; const AAll: Boolean): TArray<TTicketLine>;
var
  Item, Child: TOrderItem;
  Line: TTicketLine;
begin
  Result := nil;
  for Item in AOrder.Items do
  begin
    if (Item.Kind <> 'product') or (Item.Status = isCancelled) then Continue;
    if not AAll and not Contains(AItemIds, Item.Id) then Continue;
    Line := Default(TTicketLine);
    Line.Quantity := Item.Quantity; Line.Description := Item.Description; Line.Note := Item.Note;
    Line.Kind := 'product'; Line.TotalCents := Item.TotalCents;
    Result := Result + [Line];
    for Child in AOrder.Items do
      if (Child.ParentItemId = Item.Id) and (Child.Status <> isCancelled) then
      begin
        Line := Default(TTicketLine);
        Line.Quantity := Child.Quantity; Line.Description := Child.Description; Line.Note := Child.Note;
        Line.Kind := Child.Kind; Line.TotalCents := Child.TotalCents;
        Result := Result + [Line];
      end;
  end;
end;

function NewJob(const AOrder: TOrder; const AKind, AOrigin, AUserId: string; const AReprint: Boolean): TPrintJob;
begin
  Result := Default(TPrintJob);
  Result.Id := NewId;
  Result.CompanyId := AOrder.CompanyId;
  Result.EstablishmentId := AOrder.EstablishmentId;
  Result.OrderId := AOrder.Id;
  Result.OrderNumber := AOrder.Number;
  Result.Kind := AKind;
  Result.Origin := AOrigin;
  Result.Status := 'pending';
  Result.Reprint := AReprint;
  Result.CreatedBy := AUserId;
  Result.Columns := 48;
end;

function EnqueueProduction(const ARepository: IPrintRepository; const AOrder: TOrder;
  const AItemIds: TArray<string>; const AOrigin: string; const AReprint, ARequireSectors: Boolean;
  const AUserId: string; const ATerminalId: string): TArray<TPrintJob>;
var
  Sectors: TArray<TProductionSector>;
  Map: TArray<TItemSector>;
  Groups: TDictionary<string, TArray<string>>;
  Order: TList<string>;
  Item: TOrderItem;
  Entry: TItemSector;
  Sector: TProductionSector;
  SectorId: string;
  Ids: TArray<string>;
  Job: TPrintJob;
  Ticket: TTicket;
begin
  Result := nil;
  Sectors := ARepository.ActiveSectors(AOrder.EstablishmentId);
  if ARequireSectors and (Length(Sectors) = 0) then Exit;
  Map := ARepository.ItemSectors(AOrder.EstablishmentId, AOrder.Id);
  Groups := TDictionary<string, TArray<string>>.Create;
  Order := TList<string>.Create;
  try
    // Agrupa os itens principais por setor, na ordem em que os setores aparecem no pedido.
    for Item in AOrder.Items do
    begin
      if (Item.Kind <> 'product') or (Item.Status = isCancelled) or not Contains(AItemIds, Item.Id) then Continue;
      SectorId := '';
      for Entry in Map do
        if Entry.ItemId = Item.Id then SectorId := Entry.SectorId;
      if not Groups.TryGetValue(SectorId, Ids) then
      begin
        Ids := nil;
        Order.Add(SectorId);
      end;
      Groups.AddOrSetValue(SectorId, Ids + [Item.Id]);
    end;
    for SectorId in Order do
    begin
      Job := NewJob(AOrder, 'production', AOrigin, AUserId, AReprint);
      Job.TerminalId := ATerminalId;
      Job.SectorId := SectorId;
      Job.SectorName := 'Produção';
      for Sector in Sectors do
        if Sector.Id = SectorId then
        begin
          Job.SectorName := Sector.Name;
          Job.Columns := Sector.Columns;
        end;
      Ticket := TicketFor(ARepository, AOrder, tkProduction, AReprint, Job.Columns);
      Ticket.SectorName := Job.SectorName;
      // A cozinha sabe que o pedido veio do tablet da mesa (Fase 9.4).
      if ATerminalId <> '' then
        Ticket.ChannelLabel := Ticket.ChannelLabel + ' (tablet)';
      Ticket.Lines := TicketLines(AOrder, Groups[SectorId], False);
      Job.Content := TPrintRules.Build(Ticket);
      ARepository.InsertJob(Job);
      Result := Result + [Job];
    end;
  finally
    Order.Free;
    Groups.Free;
  end;
end;

{ TProductionQueue }

constructor TProductionQueue.Create(const ARepository: IPrintRepository);
begin
  inherited Create;
  FRepository := ARepository;
end;

procedure TProductionQueue.OrderSent(const AOrder: TOrder; const AItemIds: TArray<string>; const AUserId,
  ATerminalId: string);
begin
  EnqueueProduction(FRepository, AOrder, AItemIds, 'auto', False, True, AUserId, ATerminalId);
end;

{ TPrintService }

constructor TPrintService.Create(const AWork: IUnitOfWork; const ARepository: IPrintRepository;
  const AOrders: IOrderRepository; const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer;
  ASecurity: TSecurityService);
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
  FSecurity.Free;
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

function TPrintService.List(const AToken, AEstablishmentId, AStatus, AOrderId: string; const ALimit: Integer;
  const ARequestId, AOrigin: string): TArray<TPrintJob>;
var Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'print_jobs.read', ARequestId, AOrigin);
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

function TPrintService.Read(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TPrintJob;
var Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'print_jobs.read', ARequestId, AOrigin);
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

function TPrintService.Report(const AToken, AEstablishmentId, AId, AStatus, AError, ARequestId,
  AOrigin: string): TPrintJob;
var
  Context: TAccessContext;
  Job: TPrintJob;
  Error: string;
begin
  Context := Start(AToken, AEstablishmentId, 'print_jobs.write', ARequestId, AOrigin);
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

function TPrintService.Reprint(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TPrintJob;
const
  Mark = '*** REIMPRESSÃO ***';
var
  Context: TAccessContext;
  Source: TPrintJob;
  Width: Integer;
begin
  Context := Start(AToken, AEstablishmentId, 'print_jobs.write', ARequestId, AOrigin);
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

function TPrintService.PrintOrder(const AToken, AEstablishmentId, AOrderId, AKind, ARequestId,
  AOrigin: string): TArray<TPrintJob>;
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
  Context := Start(AToken, AEstablishmentId, 'print_jobs.write', ARequestId, AOrigin);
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

function UtcNowText: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"',
    TTimeZone.Local.ToUniversalTime(Now));
end;

function HoursAgoText(const AHours: Integer): string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"',
    TTimeZone.Local.ToUniversalTime(IncHour(Now, -AHours)));
end;

function TPrintService.TrackingReceipt(const AToken, AEstablishmentId, AOrderId, ABaseUrl, ATrackingToken,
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
