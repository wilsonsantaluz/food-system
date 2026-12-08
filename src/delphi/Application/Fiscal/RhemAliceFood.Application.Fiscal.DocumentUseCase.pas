unit RhemAliceFood.Application.Fiscal.DocumentUseCase;

// Estado e passos comuns dos casos de uso (FiscalDocuments).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Domain.Entities.FiscalSettings, RhemAliceFood.Application.Fiscal.DocumentPorts;

function NewId: string;

type
  TFiscalDocumentUseCase = class
  protected
    FWork: IUnitOfWork;
    FRepository: IFiscalDocumentRepository;
    FSettings: IFiscalSettingsRepository;
    FOrders: IOrderRepository;
    FPrint: IPrintRepository;
    FRecords: IScopeDirectory;
    FAuthorizer: IAuthorizer;
    FSecurity: ISessionAuthenticator;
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
      const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
      const AVault: ISecretVault; const AProvider: IFiscalProvider); virtual;
    destructor Destroy; override;
  end;

  TFiscalDocumentUseCaseClass = class of TFiscalDocumentUseCase;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Fiscal,
  RhemAliceFood.Domain.Rules.Printing;

const
  ContingencyText = 'Falha de comunicação com a SEFAZ; NFC-e emitida em contingência offline';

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

function NewId: string;
begin
  Result := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
end;

{ TFiscalDocumentService }

constructor TFiscalDocumentUseCase.Create(const AWork: IUnitOfWork; const ARepository: IFiscalDocumentRepository;
  const ASettings: IFiscalSettingsRepository; const AOrders: IOrderRepository; const APrint: IPrintRepository;
  const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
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

destructor TFiscalDocumentUseCase.Destroy;
begin
  inherited;
end;

procedure TFiscalDocumentUseCase.Fail(const E: Exception);
begin
  if not FWork.IsActive then Exit;
  if (E is EAccessForbidden) or (E is ESessionDenied) then FWork.Commit else FWork.Rollback;
end;

function TFiscalDocumentUseCase.Start(const AToken, AEstablishmentId, APermission, ARequestId,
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

function TFiscalDocumentUseCase.LoadDocument(const AContext: TAccessContext; const AId: string): TFiscalDocument;
begin
  if not IsCanonicalId(LowerCase(AId)) or
    not FRepository.Find(AContext.Scope.EstablishmentId, LowerCase(AId), False, Result) then
    raise ERecordNotFound.Create('not_found');
end;

function TFiscalDocumentUseCase.Reload(const AEstablishmentId, AId: string): TFiscalDocument;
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

procedure TFiscalDocumentUseCase.LoadEmitter(const AEstablishmentId: string; out ASettings: TFiscalSettings;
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

function TFiscalDocumentUseCase.Credentials(const APfx, APassword, ACsc: TBytes): TFiscalCredentials;
begin
  Result.Pfx := FVault.Unprotect(APfx);
  Result.Password := TEncoding.UTF8.GetString(FVault.Unprotect(APassword));
  if Length(ACsc) > 0 then
    Result.CscToken := TEncoding.UTF8.GetString(FVault.Unprotect(ACsc))
  else
    Result.CscToken := '';
end;

procedure TFiscalDocumentUseCase.Wipe(var ACredentials: TFiscalCredentials);
begin
  if Length(ACredentials.Pfx) > 0 then
    FillChar(ACredentials.Pfx[0], Length(ACredentials.Pfx), 0);
  ACredentials.Password := '';
  ACredentials.CscToken := '';
end;

function TFiscalDocumentUseCase.BuildRequest(const AOrder: TOrder; const ATaxes: TArray<TItemTax>;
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

procedure TFiscalDocumentUseCase.Persist(const ADocument: TFiscalDocument; const AKind: string; const ACode: Integer;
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

procedure TFiscalDocumentUseCase.EnqueueDanfe(const ADocument: TFiscalDocument; const ARequest: TNfceRequest;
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

procedure TFiscalDocumentUseCase.GoContingency(var ADocument: TFiscalDocument; ARequest: TNfceRequest;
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

procedure TFiscalDocumentUseCase.ApplyReply(var ADocument: TFiscalDocument; const AReply: TFiscalReply;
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

procedure TFiscalDocumentUseCase.Transmit(var ADocument: TFiscalDocument; const ARequest: TNfceRequest;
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

procedure TFiscalDocumentUseCase.Process(var ADocument: TFiscalDocument; const ARequest: TNfceRequest;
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

function TFiscalDocumentUseCase.RetransmitDocument(const AContext: TAccessContext; const AId: string): TFiscalDocument;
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

function TFiscalDocumentUseCase.StartCompany(const AToken, ACompanyId, APermission, ARequestId,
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

end.
