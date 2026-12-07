unit RhemAliceFood.Application.Services.FiscalDocuments;

// Caso de uso: NFC-e do pedido (Fase 8). Fluxo herdado do gb_dfe (nfeserver), agora no sistema:
//
// 1. Transação curta: autoriza, confere o pedido pago e os parâmetros da filial, reserva o número
//    (establishment_fiscal.nfce_next_number, linha travada) e grava o documento "pending".
// 2. Fora da transação (ADR-0013): monta, assina e valida o XML; grava a chave e o XML antes de
//    enviar (se o processo cair, a nota não se perde); transmite.
// 3. Resposta:
//    100/150            autorizada: protocolo e nfeProc.
//    204/539            duplicidade: consulta a chave (ou a citada na mensagem, quando o código
//                       numérico diverge) e adota o protocolo, como o gb_dfe fazia.
//    sem comunicação,
//    108/109            contingência offline (tpEmis 9): a nota é refeita com dhCont/xJust, sai
//                       impressa e fica "contingency" até ser transmitida.
//    110/301/302        denegada (o número fica usado).
//    demais             rejeitada: código e motivo gravados; corrige-se o cadastro e retransmite
//                       com o mesmo número.
//    Falha ao montar    rejeitada sem código (dados fiscais do produto ou da filial).
// 4. Autorizada ou em contingência: o DANFE NFC-e entra na fila de impressão (kind fiscal).
//
// Retransmissão manual ou em lote (pendentes e contingências), consulta (detecta cancelamento),
// cancelamento (evento 110111) e inutilização de faixa. Pedido que nunca foi pago não emite.

interface

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Services.Security, RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Application.Services.Orders, RhemAliceFood.Application.Services.Printing,
  RhemAliceFood.Application.Services.FiscalSettings, RhemAliceFood.Domain.Entities.FiscalSettings;

type
  TFiscalDocument = record
    Id, CompanyId, EstablishmentId, OrderId, Status, AccessKey, IssuedAt, AuthorizedAt, Protocol: string;
    StatusReason, CustomerDocument, QrCode, ConsultUrl, CancelProtocol, CancelReason, CancelledAt: string;
    ContingencyAt, ContingencyReason, LastAttemptAt, CreatedAt, Xml: string;
    Model, Series, Number, Environment, EmissionType, StatusCode, Attempts, Version, OrderNumber: Integer;
    TotalCents: Int64;
  end;

  TFiscalInvalidation = record
    Id, Status, Reason, StatusReason, Protocol, CreatedAt: string;
    Series, FirstNumber, LastNumber, StatusCode, Environment: Integer;
  end;

  // Tributação resolvida de um item do pedido (product_fiscal → perfil do produto → perfil padrão).
  TItemTax = record
    ItemId, Ncm, Cest, Cfop, Origin, IcmsCst, PisCst, CofinsCst: string;
    IcmsRateBps, PisRateBps, CofinsRateBps: Integer;
  end;

  TRetransmitSummary = record
    Processed, Authorized, Contingency, Pending, Rejected: Integer;
  end;

  TFiscalEventResult = record
    Document: TFiscalDocument;
    Code: Integer;
    Reason, Protocol: string;
  end;

  // Recusa da SEFAZ num evento (cancelamento, inutilização): 422 com código e motivo.
  EFiscalEventRejected = class(Exception);

  IFiscalDocumentRepository = interface
    ['{3E7A1C95-2B48-4D0F-9A63-8C1E5F7D2B40}']
    function FindByOrder(const AEstablishmentId, AOrderId: string; out ADocument: TFiscalDocument): Boolean;
    function Find(const AEstablishmentId, AId: string; const AWithXml: Boolean; out ADocument: TFiscalDocument): Boolean;
    function Lock(const AEstablishmentId, AId: string): Boolean;
    function List(const AEstablishmentId, AStatus: string; const ALimit: Integer): TArray<TFiscalDocument>;
    // Trava a configuração da filial e reserva o próximo número (série e número).
    function ReserveNumber(const AEstablishmentId: string; out ASeries, ANumber: Integer): Boolean;
    function ItemTaxes(const ACompanyId, AOrderId: string): TArray<TItemTax>;
    procedure Insert(const ADocument: TFiscalDocument);
    procedure Save(const ADocument: TFiscalDocument);
    procedure InsertEvent(const AEstablishmentId, ADocumentId, AKind: string; const ACode: Integer;
      const AReason, AProtocol, AUserId: string);
    // Números usados (não rejeitados) dentro da faixa; para recusar inutilização de nota válida.
    function NumbersInUse(const AEstablishmentId: string; const ASeries, AFirst, ALast, AEnvironment: Integer): Integer;
    procedure InsertInvalidation(const ACompanyId, AEstablishmentId: string; const AInvalidation: TFiscalInvalidation;
      const AUserId: string);
    function Invalidations(const AEstablishmentId: string): TArray<TFiscalInvalidation>;
    // Logotipo da empresa (DANFE).
    procedure SaveLogo(const ACompanyId, AMediaType: string; const AContent: TBytes; const AUserId: string);
    function ReadLogo(const ACompanyId: string; out AMediaType: string; out AContent: TBytes): Boolean;
    procedure DeleteLogo(const ACompanyId: string);
  end;

  TFiscalDocumentService = class
  private
    FWork: IUnitOfWork;
    FRepository: IFiscalDocumentRepository;
    FSettings: IFiscalSettingsRepository;
    FOrders: IOrderRepository;
    FPrint: IPrintRepository;
    FRecords: IRecordRepository;
    FAuthorizer: IAuthorizer;
    FSecurity: TSecurityService;
    FVault: ISecretVault;
    FProvider: IFiscalProvider;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    function LoadDocument(const AContext: TAccessContext; const AId: string): TFiscalDocument;
    // Parâmetros, CNPJ e segredos cifrados da filial (dentro da transação).
    procedure LoadEmitter(const AEstablishmentId: string; out ASettings: TFiscalSettings; out ACnpj: string;
      out APfx, APassword, ACsc: TBytes);
    function Credentials(const APfx, APassword, ACsc: TBytes): TFiscalCredentials;
    procedure Wipe(var ACredentials: TFiscalCredentials);
    function BuildRequest(const AOrder: TOrder; const ATaxes: TArray<TItemTax>; const ACnpj: string;
      const ASeries, ANumber: Integer): TNfceRequest;
    // Monta, transmite e aplica a resposta (fora da transação); grava cada passo.
    procedure Process(var ADocument: TFiscalDocument; const ARequest: TNfceRequest; const ASettings: TFiscalSettings;
      const ACredentials: TFiscalCredentials; const AUserId: string);
    procedure Transmit(var ADocument: TFiscalDocument; const ARequest: TNfceRequest; const ASettings: TFiscalSettings;
      const ACredentials: TFiscalCredentials; const AUserId: string);
    procedure GoContingency(var ADocument: TFiscalDocument; ARequest: TNfceRequest; const ASettings: TFiscalSettings;
      const ACredentials: TFiscalCredentials; const ADetail, AUserId: string);
    procedure ApplyReply(var ADocument: TFiscalDocument; const AReply: TFiscalReply; const ASettings: TFiscalSettings;
      const ACredentials: TFiscalCredentials; const AUserId: string);
    procedure Persist(const ADocument: TFiscalDocument; const AKind: string; const ACode: Integer;
      const AReason, AProtocol, AUserId: string);
    procedure EnqueueDanfe(const ADocument: TFiscalDocument; const ARequest: TNfceRequest;
      const ASettings: TFiscalSettings; const AReprint: Boolean; const AUserId: string);
    function Reload(const AEstablishmentId, AId: string): TFiscalDocument;
    function RetransmitDocument(const AContext: TAccessContext; const AId: string): TFiscalDocument;
    function StartCompany(const AToken, ACompanyId, APermission, ARequestId, AOrigin: string): TAccessContext;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IFiscalDocumentRepository;
      const ASettings: IFiscalSettingsRepository; const AOrders: IOrderRepository; const APrint: IPrintRepository;
      const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService;
      const AVault: ISecretVault; const AProvider: IFiscalProvider);
    destructor Destroy; override;
    // AAutomatic: chamada pelo pagamento que quitou o pedido (exige só payments.write; com a NFC-e
    // desligada não faz nada).
    function Emit(const AToken, AEstablishmentId, AOrderId: string; const AAutomatic: Boolean;
      const ARequestId, AOrigin: string; out AFound: Boolean): TFiscalDocument;
    function List(const AToken, AEstablishmentId, AStatus: string; const ALimit: Integer;
      const ARequestId, AOrigin: string): TArray<TFiscalDocument>;
    function Read(const AToken, AEstablishmentId, AId: string; const AWithXml: Boolean;
      const ARequestId, AOrigin: string): TFiscalDocument;
    function Retransmit(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TFiscalDocument;
    function RetransmitPending(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TRetransmitSummary;
    function Consult(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TFiscalEventResult;
    function Cancel(const AToken, AEstablishmentId, AId, AReason, ARequestId, AOrigin: string): TFiscalEventResult;
    function Invalidate(const AToken, AEstablishmentId: string; const ASeries, AFirst, ALast: Integer;
      const AReason, ARequestId, AOrigin: string): TFiscalInvalidation;
    function Invalidations(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TArray<TFiscalInvalidation>;
    function PrintDanfe(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TFiscalDocument;
    // Logotipo da empresa no DANFE: PNG, JPEG ou BMP até 512 KB (companies.write / companies.read).
    procedure SaveLogo(const AToken, ACompanyId, AMediaType: string; const AContent: TBytes;
      const ARequestId, AOrigin: string);
    procedure DeleteLogo(const AToken, ACompanyId, ARequestId, AOrigin: string);
    function CompanyLogo(const AToken, ACompanyId, ARequestId, AOrigin: string; out AMediaType: string): TBytes;
    // Para o Desktop que imprime o DANFE (print_jobs.read na filial).
    function EstablishmentLogo(const AToken, AEstablishmentId, ARequestId, AOrigin: string;
      out AMediaType: string): TBytes;
  end;

  IFiscalDocumentServiceFactory = interface
    ['{9C4B2E71-6D0A-4F38-B1E5-2A7D8F3C6E19}']
    function CreateFiscalDocumentService: TFiscalDocumentService;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Exceptions, RhemAliceFood.Domain.Rules.Resources,
  RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Fiscal, RhemAliceFood.Domain.Rules.Printing;

const
  ContingencyText = 'Falha de comunicação com a SEFAZ; NFC-e emitida em contingência offline';

function NewId: string;
begin
  Result := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
end;

function IsoToLocal(const AIso: string): string;
begin
  Result := '';
  if AIso = '' then Exit;
  try
    Result := FormatDateTime('dd/mm/yyyy hh:nn:ss', ISO8601ToDate(AIso, False));
  except
    Result := AIso;
  end;
end;

{ TFiscalDocumentService }

constructor TFiscalDocumentService.Create(const AWork: IUnitOfWork; const ARepository: IFiscalDocumentRepository;
  const ASettings: IFiscalSettingsRepository; const AOrders: IOrderRepository; const APrint: IPrintRepository;
  const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService;
  const AVault: ISecretVault; const AProvider: IFiscalProvider);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FSettings := ASettings;
  FOrders := AOrders;
  FPrint := APrint;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
  FVault := AVault;
  FProvider := AProvider;
end;

destructor TFiscalDocumentService.Destroy;
begin
  FSecurity.Free;
  inherited;
end;

procedure TFiscalDocumentService.Fail(const E: Exception);
begin
  if not FWork.IsActive then Exit;
  if (E is EAccessForbidden) or (E is ESessionDenied) then FWork.Commit else FWork.Rollback;
end;

function TFiscalDocumentService.Start(const AToken, AEstablishmentId, APermission, ARequestId,
  AOrigin: string): TAccessContext;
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

function TFiscalDocumentService.LoadDocument(const AContext: TAccessContext; const AId: string): TFiscalDocument;
begin
  if not IsCanonicalId(LowerCase(AId)) or
    not FRepository.Find(AContext.Scope.EstablishmentId, LowerCase(AId), False, Result) then
    raise ERecordNotFound.Create('not_found');
end;

function TFiscalDocumentService.Reload(const AEstablishmentId, AId: string): TFiscalDocument;
begin
  FWork.BeginTransaction;
  try
    if not FRepository.Find(AEstablishmentId, AId, False, Result) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TFiscalDocumentService.LoadEmitter(const AEstablishmentId: string; out ASettings: TFiscalSettings;
  out ACnpj: string; out APfx, APassword, ACsc: TBytes);
begin
  if not FSettings.Find(AEstablishmentId, ASettings) then
    raise EOrderConflict.Create('nfce_disabled');
  ACnpj := FSettings.EstablishmentCnpj(AEstablishmentId);
  if ACnpj = '' then
    raise EDomainValidation.Create('fiscal_required:establishment_cnpj');
  if not FSettings.ReadSecrets(AEstablishmentId, APfx, APassword, ACsc) then
    raise EDomainValidation.Create('fiscal_required:certificate');
end;

function TFiscalDocumentService.Credentials(const APfx, APassword, ACsc: TBytes): TFiscalCredentials;
begin
  Result.Pfx := FVault.Unprotect(APfx);
  Result.Password := TEncoding.UTF8.GetString(FVault.Unprotect(APassword));
  if Length(ACsc) > 0 then
    Result.CscToken := TEncoding.UTF8.GetString(FVault.Unprotect(ACsc))
  else
    Result.CscToken := '';
end;

procedure TFiscalDocumentService.Wipe(var ACredentials: TFiscalCredentials);
begin
  if Length(ACredentials.Pfx) > 0 then
    FillChar(ACredentials.Pfx[0], Length(ACredentials.Pfx), 0);
  ACredentials.Password := '';
  ACredentials.CscToken := '';
end;

function TFiscalDocumentService.BuildRequest(const AOrder: TOrder; const ATaxes: TArray<TItemTax>;
  const ACnpj: string; const ASeries, ANumber: Integer): TNfceRequest;
var
  Item: TOrderItem;
  Tax: TItemTax;
  Line: TNfceItem;
  Payment: TOrderPayment;
  Pay: TNfcePayment;
  Weights, Discounts, Others: TArray<Int64>;
  I: Integer;
  Found: Boolean;
  Parent: string;
begin
  Result := Default(TNfceRequest);
  Result.Cnpj := ACnpj;
  Result.Series := ASeries;
  Result.Number := ANumber;
  Result.IssuedAt := Now;
  Result.HomeDelivery := AOrder.Channel = 'delivery';
  Result.CustomerDocument := AOrder.CustomerDocument;
  Result.AdditionalInfo := Format('Pedido %d', [AOrder.Number]);
  for Item in AOrder.Items do
  begin
    // Itens cancelados e inclusos sem valor não entram na nota.
    if (Item.Status = isCancelled) or (Item.TotalCents <= 0) then Continue;
    Found := False;
    Tax := Default(TItemTax);
    for I := 0 to High(ATaxes) do
      if ATaxes[I].ItemId = Item.Id then
      begin
        Tax := ATaxes[I];
        Found := True;
      end;
    Parent := Item.Code;
    if Parent = '' then
      for I := 0 to High(AOrder.Items) do
        if AOrder.Items[I].Id = Item.ParentItemId then Parent := AOrder.Items[I].Code + '-A';
    if not Found or (Length(Tax.Ncm) <> 8) then
      raise EDomainValidation.Create('fiscal_required:ncm:' + Parent);
    if Length(Tax.Cfop) <> 4 then
      raise EDomainValidation.Create('fiscal_required:cfop:' + Parent);
    if Tax.IcmsCst = '' then
      raise EDomainValidation.Create('fiscal_required:icms_cst:' + Parent);
    Line := Default(TNfceItem);
    Line.Code := Copy(Parent, 1, 60);
    Line.Description := Copy(Item.Description, 1, 120);
    Line.Ncm := Tax.Ncm; Line.Cest := Tax.Cest; Line.Cfop := Tax.Cfop;
    Line.UnitCode := IfThen(Item.UnitCode = '', 'UN', Item.UnitCode);
    Line.Origin := IfThen(Tax.Origin = '', '0', Tax.Origin);
    Line.IcmsCst := Tax.IcmsCst;
    Line.PisCst := IfThen(Tax.PisCst = '', '49', Tax.PisCst);
    Line.CofinsCst := IfThen(Tax.CofinsCst = '', '49', Tax.CofinsCst);
    Line.IcmsRateBps := Tax.IcmsRateBps; Line.PisRateBps := Tax.PisRateBps; Line.CofinsRateBps := Tax.CofinsRateBps;
    Line.Quantity := Item.Quantity;
    Line.TotalCents := Item.TotalCents;
    Line.UnitPriceCents := Item.TotalCents div Item.Quantity;
    if Line.UnitPriceCents * Item.Quantity <> Item.TotalCents then
    begin
      // Subitem com preço por unidade do principal: a nota leva a quantidade 1 com o valor total.
      Line.Quantity := 1;
      Line.UnitPriceCents := Item.TotalCents;
    end;
    Result.Items := Result.Items + [Line];
    Inc(Result.ProductsCents, Line.TotalCents);
  end;
  if Length(Result.Items) = 0 then
    raise EOrderConflict.Create('nothing_to_invoice');
  // Desconto em vDesc; taxa de serviço e de entrega em vOutro, rateados pelos itens.
  SetLength(Weights, Length(Result.Items));
  for I := 0 to High(Result.Items) do Weights[I] := Result.Items[I].TotalCents;
  Result.DiscountCents := AOrder.DiscountCents;
  Result.OtherCents := AOrder.ServiceFeeCents + AOrder.DeliveryFeeCents;
  Discounts := TFiscalRules.Allocate(Result.DiscountCents, Weights);
  Others := TFiscalRules.Allocate(Result.OtherCents, Weights);
  for I := 0 to High(Result.Items) do
  begin
    Result.Items[I].DiscountCents := Discounts[I];
    Result.Items[I].OtherCents := Others[I];
  end;
  Result.TotalCents := Result.ProductsCents - Result.DiscountCents + Result.OtherCents;
  for Payment in AOrder.Payments do
  begin
    if Payment.Status <> 'confirmed' then Continue;
    Pay.FiscalCode := Payment.FiscalCode;
    Pay.Description := Payment.MethodDescription;
    Pay.AmountCents := Payment.AmountCents;
    Result.Payments := Result.Payments + [Pay];
  end;
  Result.ChangeCents := AOrder.ChangeCents;
end;

procedure TFiscalDocumentService.Persist(const ADocument: TFiscalDocument; const AKind: string; const ACode: Integer;
  const AReason, AProtocol, AUserId: string);
begin
  FWork.BeginTransaction;
  try
    FRepository.Save(ADocument);
    if AKind <> '' then
      FRepository.InsertEvent(ADocument.EstablishmentId, ADocument.Id, AKind, ACode, AReason, AProtocol, AUserId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TFiscalDocumentService.EnqueueDanfe(const ADocument: TFiscalDocument; const ARequest: TNfceRequest;
  const ASettings: TFiscalSettings; const AReprint: Boolean; const AUserId: string);
var
  Danfe: TDanfeTicket;
  Item: TNfceItem;
  Payment: TNfcePayment;
  Line: TDanfeLine;
  Pay: TTicketPayment;
  Job: TPrintJob;
begin
  Danfe := Default(TDanfeTicket);
  Danfe.Columns := 48;
  Danfe.Reprint := AReprint;
  Danfe.LegalName := ASettings.LegalName;
  Danfe.Cnpj := ARequest.Cnpj;
  Danfe.StateRegistration := ASettings.StateRegistration;
  Danfe.Address := Format('%s, %s - %s - %s/%s', [ASettings.Street, ASettings.StreetNumber, ASettings.District,
    ASettings.City, ASettings.State]);
  for Item in ARequest.Items do
  begin
    Line.Code := Item.Code;
    Line.Description := Item.Description;
    Line.Quantity := Item.Quantity;
    Line.UnitCode := Item.UnitCode;
    Line.UnitCents := Item.UnitPriceCents;
    Line.TotalCents := Item.TotalCents;
    Danfe.Lines := Danfe.Lines + [Line];
  end;
  Danfe.ProductsCents := ARequest.ProductsCents;
  Danfe.DiscountCents := ARequest.DiscountCents;
  Danfe.OtherCents := ARequest.OtherCents;
  Danfe.TotalCents := ARequest.TotalCents;
  Danfe.ChangeCents := ARequest.ChangeCents;
  for Payment in ARequest.Payments do
  begin
    Pay.Description := Payment.Description;
    Pay.AmountCents := Payment.AmountCents;
    Danfe.Payments := Danfe.Payments + [Pay];
  end;
  Danfe.CustomerDocument := ARequest.CustomerDocument;
  Danfe.Number := ADocument.Number;
  Danfe.Series := ADocument.Series;
  Danfe.IssuedAt := FormatDateTime('dd/mm/yyyy hh:nn:ss', ARequest.IssuedAt);
  Danfe.AccessKey := ADocument.AccessKey;
  Danfe.ConsultUrl := ADocument.ConsultUrl;
  Danfe.QrCode := ADocument.QrCode;
  Danfe.Protocol := ADocument.Protocol;
  Danfe.AuthorizedAt := IsoToLocal(ADocument.AuthorizedAt);
  Danfe.Contingency := ADocument.EmissionType = 9;
  Danfe.Homologation := ADocument.Environment = 2;
  Job := Default(TPrintJob);
  Job.Id := NewId;
  Job.CompanyId := ADocument.CompanyId;
  Job.EstablishmentId := ADocument.EstablishmentId;
  Job.OrderId := ADocument.OrderId;
  Job.Kind := 'fiscal';
  Job.FiscalDocumentId := ADocument.Id;
  if AReprint then Job.Origin := 'manual' else Job.Origin := 'auto';
  Job.Status := 'pending';
  Job.Reprint := AReprint;
  Job.Columns := 48;
  Job.CreatedBy := AUserId;
  Job.Content := TPrintRules.BuildDanfe(Danfe);
  FWork.BeginTransaction;
  try
    FPrint.InsertJob(Job);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TFiscalDocumentService.GoContingency(var ADocument: TFiscalDocument; ARequest: TNfceRequest;
  const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials; const ADetail, AUserId: string);
var
  Built: TNfceDocument;
begin
  ADocument.LastAttemptAt := UtcNowText;
  // Já em contingência: continua aguardando a SEFAZ (o XML offline não muda).
  if ADocument.EmissionType = 9 then
  begin
    ADocument.Status := 'contingency';
    ADocument.StatusReason := Copy('Sem comunicação na retransmissão: ' + ADetail, 1, 255);
    Persist(ADocument, 'authorization', 0, ADocument.StatusReason, '', AUserId);
    Exit;
  end;
  ARequest.Contingency := True;
  ARequest.ContingencyAt := Now;
  ARequest.ContingencyReason := ContingencyText;
  try
    Built := FProvider.BuildNfce(ASettings, ACredentials, ARequest);
  except
    on E: Exception do
    begin
      // Nem a contingência foi possível: fica pendente para retransmitir (5001 no gb_dfe).
      ADocument.Status := 'pending';
      ADocument.StatusCode := 0;
      ADocument.StatusReason := Copy('Sem comunicação e sem contingência: ' + E.Message, 1, 255);
      Persist(ADocument, 'authorization', 0, ADocument.StatusReason, '', AUserId);
      Exit;
    end;
  end;
  ADocument.Status := 'contingency';
  ADocument.EmissionType := 9;
  ADocument.AccessKey := Built.AccessKey;
  ADocument.Xml := Built.Xml;
  ADocument.QrCode := Built.QrCode;
  ADocument.ConsultUrl := Built.ConsultUrl;
  ADocument.ContingencyAt := UtcNowText;
  ADocument.ContingencyReason := ContingencyText;
  ADocument.StatusCode := 0;
  ADocument.StatusReason := Copy(ContingencyText + ': ' + ADetail, 1, 255);
  Persist(ADocument, 'contingency', 0, ADocument.StatusReason, '', AUserId);
  EnqueueDanfe(ADocument, ARequest, ASettings, False, AUserId);
end;

procedure TFiscalDocumentService.ApplyReply(var ADocument: TFiscalDocument; const AReply: TFiscalReply;
  const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials; const AUserId: string);
var
  Consult: TFiscalReply;
  Key: string;
begin
  ADocument.StatusCode := AReply.Code;
  ADocument.StatusReason := Copy(AReply.Reason, 1, 255);
  case TFiscalRules.Classify(AReply.Code) of
    foAuthorized:
      begin
        ADocument.Status := 'authorized';
        ADocument.Protocol := AReply.Protocol;
        ADocument.AuthorizedAt := AReply.ReceivedAt;
        if ADocument.AuthorizedAt = '' then ADocument.AuthorizedAt := UtcNowText;
        if AReply.Xml <> '' then ADocument.Xml := AReply.Xml;
      end;
    foDuplicate:
      begin
        // gb_dfe: a nota já chegou à SEFAZ (ou chegou com outro código numérico); consulta a chave.
        Key := TFiscalRules.KeyInMessage(AReply.Reason);
        if Key = '' then Key := ADocument.AccessKey;
        try
          Consult := FProvider.ConsultNfce(ASettings, ACredentials, Key);
        except
          on E: EFiscalProviderUnavailable do
          begin
            ADocument.Status := 'pending';
            ADocument.StatusReason := Copy(AReply.Reason + ' / consulta sem comunicação', 1, 255);
            Exit;
          end;
        end;
        if TFiscalRules.Classify(Consult.Code) = foAuthorized then
        begin
          ADocument.Status := 'authorized';
          ADocument.AccessKey := Key;
          ADocument.Protocol := Consult.Protocol;
          ADocument.StatusCode := Consult.Code;
          ADocument.StatusReason := Copy(Consult.Reason, 1, 255);
          ADocument.AuthorizedAt := Consult.ReceivedAt;
          if ADocument.AuthorizedAt = '' then ADocument.AuthorizedAt := UtcNowText;
        end
        else
          ADocument.Status := 'rejected';
      end;
    foDenied:
      ADocument.Status := 'denied';
    foCancelled:
      ADocument.Status := 'cancelled';
  else
    ADocument.Status := 'rejected';
  end;
end;

procedure TFiscalDocumentService.Transmit(var ADocument: TFiscalDocument; const ARequest: TNfceRequest;
  const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials; const AUserId: string);
var
  Reply: TFiscalReply;
  Previous: string;
begin
  Previous := ADocument.Status;
  Inc(ADocument.Attempts);
  ADocument.LastAttemptAt := UtcNowText;
  try
    Reply := FProvider.TransmitNfce(ASettings, ACredentials, ADocument.Xml);
  except
    on E: EFiscalProviderUnavailable do
    begin
      GoContingency(ADocument, ARequest, ASettings, ACredentials, E.Detail, AUserId);
      Exit;
    end;
  end;
  if TFiscalRules.Classify(Reply.Code) = foUnavailable then
  begin
    GoContingency(ADocument, ARequest, ASettings, ACredentials, Format('%d %s', [Reply.Code, Reply.Reason]), AUserId);
    Exit;
  end;
  ApplyReply(ADocument, Reply, ASettings, ACredentials, AUserId);
  Persist(ADocument, 'authorization', Reply.Code, Reply.Reason, ADocument.Protocol, AUserId);
  // DANFE: na autorização normal (a contingência já imprimiu o seu).
  if (ADocument.Status = 'authorized') and (Previous <> 'contingency') and (ADocument.EmissionType <> 9) then
    EnqueueDanfe(ADocument, ARequest, ASettings, False, AUserId);
end;

procedure TFiscalDocumentService.Process(var ADocument: TFiscalDocument; const ARequest: TNfceRequest;
  const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials; const AUserId: string);
var
  Built: TNfceDocument;
begin
  try
    Built := FProvider.BuildNfce(ASettings, ACredentials, ARequest);
  except
    on E: EFiscalProviderUnavailable do raise;
    on E: Exception do
    begin
      ADocument.Status := 'rejected';
      ADocument.StatusCode := 0;
      ADocument.StatusReason := Copy('Falha ao montar a NFC-e: ' + E.Message, 1, 255);
      ADocument.LastAttemptAt := UtcNowText;
      Persist(ADocument, 'authorization', 0, ADocument.StatusReason, '', AUserId);
      Exit;
    end;
  end;
  ADocument.EmissionType := 1;
  ADocument.AccessKey := Built.AccessKey;
  ADocument.Xml := Built.Xml;
  ADocument.QrCode := Built.QrCode;
  ADocument.ConsultUrl := Built.ConsultUrl;
  ADocument.IssuedAt := DateToISO8601(TTimeZone.Local.ToUniversalTime(ARequest.IssuedAt), True);
  // O XML assinado fica no banco antes do envio.
  Persist(ADocument, '', 0, '', '', AUserId);
  Transmit(ADocument, ARequest, ASettings, ACredentials, AUserId);
end;

function TFiscalDocumentService.Emit(const AToken, AEstablishmentId, AOrderId: string; const AAutomatic: Boolean;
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

function TFiscalDocumentService.RetransmitDocument(const AContext: TAccessContext; const AId: string): TFiscalDocument;
var
  Document: TFiscalDocument;
  Order: TOrder;
  Settings: TFiscalSettings;
  Cnpj: string;
  Pfx, Password, Csc: TBytes;
  Request: TNfceRequest;
  Creds: TFiscalCredentials;
begin
  FWork.BeginTransaction;
  try
    if not FRepository.Lock(AContext.Scope.EstablishmentId, AId) or
      not FRepository.Find(AContext.Scope.EstablishmentId, AId, True, Document) then
      raise ERecordNotFound.Create('not_found');
    if not TFiscalRules.CanRetransmit(Document.Status) then
      raise EOrderConflict.Create('document_not_retransmittable');
    if not FOrders.Find(AContext.Scope.EstablishmentId, Document.OrderId, True, Order) then
      raise ERecordNotFound.Create('not_found');
    LoadEmitter(AContext.Scope.EstablishmentId, Settings, Cnpj, Pfx, Password, Csc);
    // Rejeitada ou pendente: a nota é refeita (com o mesmo número) a partir do cadastro atual.
    Request := BuildRequest(Order, FRepository.ItemTaxes(Order.CompanyId, Order.Id), Cnpj, Document.Series,
      Document.Number);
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
    if (Document.Status = 'contingency') and (Document.Xml <> '') then
      Transmit(Document, Request, Settings, Creds, AContext.Identity.UserId)
    else
      Process(Document, Request, Settings, Creds, AContext.Identity.UserId);
  finally
    Wipe(Creds);
  end;
  Result := Reload(Document.EstablishmentId, Document.Id);
end;

function TFiscalDocumentService.Retransmit(const AToken, AEstablishmentId, AId, ARequestId,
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

function TFiscalDocumentService.RetransmitPending(const AToken, AEstablishmentId, ARequestId,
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

function TFiscalDocumentService.List(const AToken, AEstablishmentId, AStatus: string; const ALimit: Integer;
  const ARequestId, AOrigin: string): TArray<TFiscalDocument>;
var Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'fiscal.read', ARequestId, AOrigin);
  try
    if (AStatus <> '') and (IndexStr(AStatus, ['open', 'pending', 'contingency', 'authorized', 'rejected', 'denied',
      'cancelled']) < 0) then
      raise EDomainValidation.Create('invalid_field:status');
    if (ALimit < 1) or (ALimit > 200) then
      raise EDomainValidation.Create('invalid_field:limit');
    Result := FRepository.List(Context.Scope.EstablishmentId, AStatus, ALimit);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TFiscalDocumentService.Read(const AToken, AEstablishmentId, AId: string; const AWithXml: Boolean;
  const ARequestId, AOrigin: string): TFiscalDocument;
var Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'fiscal.read', ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) or
      not FRepository.Find(Context.Scope.EstablishmentId, LowerCase(AId), AWithXml, Result) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TFiscalDocumentService.Consult(const AToken, AEstablishmentId, AId, ARequestId,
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

function TFiscalDocumentService.Cancel(const AToken, AEstablishmentId, AId, AReason, ARequestId,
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

function TFiscalDocumentService.Invalidate(const AToken, AEstablishmentId: string; const ASeries, AFirst,
  ALast: Integer; const AReason, ARequestId, AOrigin: string): TFiscalInvalidation;
var
  Context: TAccessContext;
  Settings: TFiscalSettings;
  Cnpj: string;
  Pfx, Password, Csc: TBytes;
  Creds: TFiscalCredentials;
  Reply: TFiscalReply;
  Environment: Integer;
begin
  Context := Start(AToken, AEstablishmentId, 'fiscal.cancel', ARequestId, AOrigin);
  try
    try
      TFiscalRules.CheckJustification(AReason);
    except
      on E: EFiscalRule do raise EDomainValidation.Create(E.Message);
    end;
    if (ASeries < 0) or (ASeries > 999) then raise EDomainValidation.Create('invalid_field:series');
    if (AFirst < 1) or (ALast < AFirst) or (ALast > 999999999) or (ALast - AFirst > 9999) then
      raise EDomainValidation.Create('invalid_field:last_number');
    LoadEmitter(Context.Scope.EstablishmentId, Settings, Cnpj, Pfx, Password, Csc);
    if Settings.Production then Environment := 1 else Environment := 2;
    // Nota autorizada, em contingência ou pendente não se inutiliza (só números perdidos/rejeitados).
    if FRepository.NumbersInUse(Context.Scope.EstablishmentId, ASeries, AFirst, ALast, Environment) > 0 then
      raise EOrderConflict.Create('numbers_in_use');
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
    Reply := FProvider.InvalidateNfce(Settings, Creds, Cnpj, ASeries, AFirst, ALast, Trim(AReason));
  finally
    Wipe(Creds);
  end;
  Result := Default(TFiscalInvalidation);
  Result.Id := NewId;
  Result.Series := ASeries;
  Result.FirstNumber := AFirst;
  Result.LastNumber := ALast;
  Result.Environment := Environment;
  Result.Reason := Trim(AReason);
  Result.StatusCode := Reply.Code;
  Result.StatusReason := Copy(Reply.Reason, 1, 255);
  Result.Protocol := Reply.Protocol;
  if Reply.Code = 102 then Result.Status := 'authorized' else Result.Status := 'rejected';
  Result.CreatedAt := UtcNowText;
  FWork.BeginTransaction;
  try
    FRepository.InsertInvalidation(Context.Scope.CompanyId, Context.Scope.EstablishmentId, Result,
      Context.Identity.UserId);
    FRecords.Audit('fiscal.invalidate', Result.Id, Context);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TFiscalDocumentService.Invalidations(const AToken, AEstablishmentId, ARequestId,
  AOrigin: string): TArray<TFiscalInvalidation>;
var Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'fiscal.read', ARequestId, AOrigin);
  try
    Result := FRepository.Invalidations(Context.Scope.EstablishmentId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TFiscalDocumentService.StartCompany(const AToken, ACompanyId, APermission, ARequestId,
  AOrigin: string): TAccessContext;
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Scope := Default(TRecordScope);
    Scope.CompanyId := LowerCase(ACompanyId);
    if not IsCanonicalId(Scope.CompanyId) or not FRecords.CompanyExists(Scope.CompanyId) then
      raise ERecordNotFound.Create('not_found');
    Result := FAuthorizer.Demand(Identity, APermission, Scope, False, ARequestId, AOrigin);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function LogoMediaType(const AContent: TBytes): string;
begin
  Result := '';
  if (Length(AContent) > 8) and (AContent[0] = $89) and (AContent[1] = $50) and (AContent[2] = $4E) and
    (AContent[3] = $47) then
    Result := 'image/png'
  else if (Length(AContent) > 3) and (AContent[0] = $FF) and (AContent[1] = $D8) and (AContent[2] = $FF) then
    Result := 'image/jpeg'
  else if (Length(AContent) > 2) and (AContent[0] = $42) and (AContent[1] = $4D) then
    Result := 'image/bmp';
end;

procedure TFiscalDocumentService.SaveLogo(const AToken, ACompanyId, AMediaType: string; const AContent: TBytes;
  const ARequestId, AOrigin: string);
var Context: TAccessContext;
begin
  Context := StartCompany(AToken, ACompanyId, 'companies.write', ARequestId, AOrigin);
  try
    if (Length(AContent) = 0) or (Length(AContent) > 512 * 1024) then
      raise EDomainValidation.Create('invalid_field:data_base64');
    // O tipo vem do conteúdo (assinatura do arquivo), não do que o cliente declarou.
    if (LogoMediaType(AContent) = '') or (LogoMediaType(AContent) <> AMediaType) then
      raise EDomainValidation.Create('invalid_field:media_type');
    FRepository.SaveLogo(Context.Scope.CompanyId, AMediaType, AContent, Context.Identity.UserId);
    FRecords.Audit('companies.logo', Context.Scope.CompanyId, Context);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TFiscalDocumentService.DeleteLogo(const AToken, ACompanyId, ARequestId, AOrigin: string);
var Context: TAccessContext;
begin
  Context := StartCompany(AToken, ACompanyId, 'companies.write', ARequestId, AOrigin);
  try
    FRepository.DeleteLogo(Context.Scope.CompanyId);
    FRecords.Audit('companies.logo_delete', Context.Scope.CompanyId, Context);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TFiscalDocumentService.CompanyLogo(const AToken, ACompanyId, ARequestId, AOrigin: string;
  out AMediaType: string): TBytes;
var Context: TAccessContext;
begin
  Context := StartCompany(AToken, ACompanyId, 'companies.read', ARequestId, AOrigin);
  try
    if not FRepository.ReadLogo(Context.Scope.CompanyId, AMediaType, Result) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TFiscalDocumentService.EstablishmentLogo(const AToken, AEstablishmentId, ARequestId, AOrigin: string;
  out AMediaType: string): TBytes;
var Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'print_jobs.read', ARequestId, AOrigin);
  try
    if not FRepository.ReadLogo(Context.Scope.CompanyId, AMediaType, Result) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TFiscalDocumentService.PrintDanfe(const AToken, AEstablishmentId, AId, ARequestId,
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
