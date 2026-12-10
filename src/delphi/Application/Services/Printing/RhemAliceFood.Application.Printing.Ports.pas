unit RhemAliceFood.Application.Printing.Ports;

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
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Domain.Printing.Rules;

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




// Monta e grava os trabalhos de produção dos itens informados (principais; os subitens vão junto).
// ARequireSectors: sem setor ativo na filial, não gera nada (impressão automática opcional).
function EnqueueProduction(const ARepository: IPrintRepository; const AOrder: TOrder;
  const AItemIds: TArray<string>; const AOrigin: string; const AReprint, ARequireSectors: Boolean;
  const AUserId: string; const ATerminalId: string = ''): TArray<TPrintJob>;

function NewId: string;

function Contains(const AList: TArray<string>; const AValue: string): Boolean;

function AddressText(const AAddress: TDeliveryAddress): string;

function TicketFor(const ARepository: IPrintRepository; const AOrder: TOrder; const AKind: TTicketKind;
  const AReprint: Boolean; const AColumns: Integer): TTicket;

function TicketLines(const AOrder: TOrder; const AItemIds: TArray<string>; const AAll: Boolean): TArray<TTicketLine>;

function NewJob(const AOrder: TOrder; const AKind, AOrigin, AUserId: string; const AReprint: Boolean): TPrintJob;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Generics.Collections,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Core.Formats;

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
  Result.TabName := AOrder.TabName;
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

end.
