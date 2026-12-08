unit RhemAliceFood.Application.Fiscal.Services;

// Serviços fiscais da filial. TFiscalSettingsService: parâmetros NFC-e, certificado A1 e CSC
// (segredos cifrados no cofre) e consulta de status da SEFAZ (fiscal.read/fiscal.write).
// TFiscalDocumentService: emissão, consulta, cancelamento, inutilização, retransmissão e DANFE,
// além do logotipo da empresa. A SEFAZ é chamada fora da transação (ADR-0013): cada passo
// grava o estado numa transação própria (InTransaction), depois do Run autorizado.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Application.Printing.Ports,
  RhemAliceFood.Domain.Fiscal.Settings, RhemAliceFood.Application.Fiscal.SettingsPorts,
  RhemAliceFood.Application.Fiscal.DocumentPorts;

type
  TFiscalSettingsService = class(TScopedService)
  strict private
    FRepository: IFiscalSettingsRepository;
    FVault: ISecretVault;
    FInspector: ICertificateInspector;
    FProvider: IFiscalProvider;
    function Load(const AEstablishmentId: string): TFiscalSettings;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IFiscalSettingsRepository;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AVault: ISecretVault; const AInspector: ICertificateInspector; const AProvider: IFiscalProvider);
    destructor Destroy; override;
    function Settings(const ACaller: TCaller; const AEstablishmentId: string): TFiscalSettings;
    function SaveSettings(const ACaller: TCaller; const ASettings: TFiscalSettings; const ACscToken: string; const AClearCsc: Boolean; const AExpectedVersion: Integer): TFiscalSettings;
    function SaveCertificate(const ACaller: TCaller; const AEstablishmentId: string; const APfx: TBytes; const APassword: string): TFiscalSettings;
    function CheckService(const ACaller: TCaller; const AEstablishmentId: string): TFiscalServiceStatus;
  end;

  TFiscalDocumentService = class(TScopedService)
  strict private
    FRepository: IFiscalDocumentRepository;
    FSettings: IFiscalSettingsRepository;
    FOrders: IOrderRepository;
    FPrint: IPrintRepository;
    FVault: ISecretVault;
    FProvider: IFiscalProvider;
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
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IFiscalDocumentRepository;
      const ASettings: IFiscalSettingsRepository; const AOrders: IOrderRepository; const APrint: IPrintRepository;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AVault: ISecretVault; const AProvider: IFiscalProvider);
    destructor Destroy; override;
    function Cancel(const ACaller: TCaller; const AEstablishmentId, AId, AReason: string): TFiscalEventResult;
    function Consult(const ACaller: TCaller; const AEstablishmentId, AId: string): TFiscalEventResult;
    procedure DeleteLogo(const ACaller: TCaller; const ACompanyId: string);
    function Emit(const ACaller: TCaller; const AEstablishmentId, AOrderId: string; const AAutomatic: Boolean; out AFound: Boolean): TFiscalDocument;
    function CompanyLogo(const ACaller: TCaller; const ACompanyId: string; out AMediaType: string): TBytes;
    function EstablishmentLogo(const ACaller: TCaller; const AEstablishmentId: string; out AMediaType: string): TBytes;
    function Get(const ACaller: TCaller; const AEstablishmentId, AId: string; const AWithXml: Boolean): TFiscalDocument;
    function Invalidate(const ACaller: TCaller; const AEstablishmentId: string; const ASeries, AFirst, ALast: Integer; const AReason: string): TFiscalInvalidation;
    function List(const ACaller: TCaller; const AEstablishmentId, AStatus: string; const ALimit: Integer): TArray<TFiscalDocument>;
    function ListInvalidations(const ACaller: TCaller; const AEstablishmentId: string): TArray<TFiscalInvalidation>;
    function PrintDanfe(const ACaller: TCaller; const AEstablishmentId, AId: string): TFiscalDocument;
    function Retransmit(const ACaller: TCaller; const AEstablishmentId, AId: string): TFiscalDocument;
    function RetransmitPending(const ACaller: TCaller; const AEstablishmentId: string): TRetransmitSummary;
    procedure SaveLogo(const ACaller: TCaller; const ACompanyId, AMediaType: string; const AContent: TBytes);
  end;

implementation

uses
  System.DateUtils, System.StrUtils, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Fiscal.Rules,
  RhemAliceFood.Domain.Printing.Rules;

{ TFiscalSettingsService }

constructor TFiscalSettingsService.Create(const AWork: IUnitOfWork; const ARepository: IFiscalSettingsRepository;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
  const AVault: ISecretVault; const AInspector: ICertificateInspector; const AProvider: IFiscalProvider);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FRepository := ARepository;
  FVault := AVault;
  FInspector := AInspector;
  FProvider := AProvider;
end;

destructor TFiscalSettingsService.Destroy;
begin
  FRepository := nil;
  FVault := nil;
  FInspector := nil;
  FProvider := nil;
  inherited;
end;

function TFiscalSettingsService.Load(const AEstablishmentId: string): TFiscalSettings;
begin
  if not FRepository.Find(AEstablishmentId, Result) then
    raise ERecordNotFound.Create('not_found');
end;

function TFiscalSettingsService.Settings(const ACaller: TCaller; const AEstablishmentId: string): TFiscalSettings;
var
  Found: TFiscalSettings;
begin
  RunEstablishment(ACaller, LowerCase(AEstablishmentId), 'fiscal.read', False,
    procedure(Context: TAccessContext)
    begin
      Found := Load(LowerCase(AEstablishmentId));
    end);
  Result := Found;
end;

function TFiscalSettingsService.SaveSettings(const ACaller: TCaller; const ASettings: TFiscalSettings; const ACscToken: string; const AClearCsc: Boolean; const AExpectedVersion: Integer): TFiscalSettings;
var
  Found: TFiscalSettings;
begin
  RunEstablishment(ACaller, LowerCase(ASettings.EstablishmentId), 'fiscal.write', False,
    procedure(Context: TAccessContext)
    var
      Current, Target: TFiscalSettings;
      Exists: Boolean;
      C: Char;
    begin
      Target := ASettings;
      Target.EstablishmentId := Context.Scope.EstablishmentId;
      Target.CompanyId := Context.Scope.CompanyId;
      Exists := FRepository.Find(Target.EstablishmentId, Current);
      if Exists and (AExpectedVersion = 0) then
        raise EFiscalPreconditionRequired.Create('if_match_required');
      if not Exists and (AExpectedVersion <> 0) then
        raise ERecordNotFound.Create('not_found');
      if Exists and (Current.Version <> AExpectedVersion) then
        raise EVersionConflict.Create('version_conflict');
      if ACscToken <> '' then
      begin
        if (Length(ACscToken) < 16) or (Length(ACscToken) > 36) then
          raise EDomainValidation.Create('invalid_field:csc_token');
        for C in ACscToken do
          if not CharInSet(C, ['0'..'9', 'A'..'Z', 'a'..'z']) then
            raise EDomainValidation.Create('invalid_field:csc_token');
      end;
      // Indicadores de segredos vêm do estado gravado, nunca do cliente.
      Target.CscConfigured := (ACscToken <> '') or (Exists and Current.CscConfigured and not AClearCsc);
      Target.CertificateConfigured := Exists and Current.CertificateConfigured;
      if Exists then
      begin
        Target.CertificateSubject := Current.CertificateSubject;
        Target.CertificateDocument := Current.CertificateDocument;
        Target.CertificateExpiresAt := Current.CertificateExpiresAt;
      end;
      Target.Validate(FRepository.EstablishmentCnpj(Target.EstablishmentId), UtcNowIso);
      if Exists then
      begin
        if not FRepository.Update(Target, AExpectedVersion) then
          raise EVersionConflict.Create('version_conflict');
      end
      else
        FRepository.Insert(Target);
      if ACscToken <> '' then
        FRepository.SaveCscToken(Target.EstablishmentId, FVault.Protect(TEncoding.UTF8.GetBytes(ACscToken)), False)
      else if AClearCsc then
        FRepository.SaveCscToken(Target.EstablishmentId, nil, True);
      Audit('fiscal.settings.save', Target.EstablishmentId, Context);
      Found := Load(Target.EstablishmentId);
    end);
  Result := Found;
end;

function TFiscalSettingsService.SaveCertificate(const ACaller: TCaller; const AEstablishmentId: string; const APfx: TBytes; const APassword: string): TFiscalSettings;
var
  Info: TCertificateInfo;
  Found: TFiscalSettings;
begin
  // O PFX é aberto antes da transação (operação local, sem bloquear o banco).
  try
    Info := FInspector.Inspect(APfx, APassword);
  except
    on E: ECertificateInvalid do
      raise EDomainValidation.Create(E.Message);
  end;
  RunEstablishment(ACaller, LowerCase(AEstablishmentId), 'fiscal.write', False,
    procedure(Context: TAccessContext)
    var
      Cnpj: string;
    begin
      Load(Context.Scope.EstablishmentId);
      Cnpj := FRepository.EstablishmentCnpj(Context.Scope.EstablishmentId);
      if (Cnpj <> '') and (Info.Document <> Cnpj) then
        raise EDomainValidation.Create('certificate_document_mismatch');
      if Info.ExpiresAt <= UtcNowIso then
        raise EDomainValidation.Create('certificate_expired');
      FRepository.SaveCertificate(Context.Scope.EstablishmentId, FVault.Protect(APfx),
        FVault.Protect(TEncoding.UTF8.GetBytes(APassword)), Info);
      Audit('fiscal.certificate.save', Context.Scope.EstablishmentId, Context);
      Found := Load(Context.Scope.EstablishmentId);
    end);
  Result := Found;
end;

function TFiscalSettingsService.CheckService(const ACaller: TCaller; const AEstablishmentId: string): TFiscalServiceStatus;
var
  Settings: TFiscalSettings;
  Pfx, Password, Csc: TBytes;
  Credentials: TFiscalCredentials;
begin
  RunEstablishment(ACaller, LowerCase(AEstablishmentId), 'fiscal.read', False,
    procedure(Context: TAccessContext)
    begin
      Settings := Load(LowerCase(AEstablishmentId));
      if Settings.State = '' then
        raise EDomainValidation.Create('fiscal_required:state');
      if not FRepository.ReadSecrets(Settings.EstablishmentId, Pfx, Password, Csc) then
        raise EDomainValidation.Create('fiscal_required:certificate');
      // A SEFAZ é chamada fora da transação (ADR-0013): o banco não fica preso à rede.
    end);
  Credentials.Pfx := FVault.Unprotect(Pfx);
  try
    Credentials.Password := TEncoding.UTF8.GetString(FVault.Unprotect(Password));
    if Length(Csc) > 0 then
      Credentials.CscToken := TEncoding.UTF8.GetString(FVault.Unprotect(Csc));
    Result := FProvider.ServiceStatus(Settings, Credentials);
  finally
    if Length(Credentials.Pfx) > 0 then
      FillChar(Credentials.Pfx[0], Length(Credentials.Pfx), 0);
    Credentials.Password := '';
    Credentials.CscToken := '';
  end;
end;

{ TFiscalDocumentService }

// Tipo do logotipo pela assinatura do arquivo (PNG, JPEG ou BMP); vazio se desconhecido.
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


constructor TFiscalDocumentService.Create(const AWork: IUnitOfWork; const ARepository: IFiscalDocumentRepository;
  const ASettings: IFiscalSettingsRepository; const AOrders: IOrderRepository; const APrint: IPrintRepository;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
  const AVault: ISecretVault; const AProvider: IFiscalProvider);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FRepository := ARepository;
  FSettings := ASettings;
  FOrders := AOrders;
  FPrint := APrint;
  FVault := AVault;
  FProvider := AProvider;
end;

destructor TFiscalDocumentService.Destroy;
begin
  FRepository := nil;
  FSettings := nil;
  FOrders := nil;
  FPrint := nil;
  FVault := nil;
  FProvider := nil;
  inherited;
end;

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


{ TFiscalDocumentService }





function TFiscalDocumentService.LoadDocument(const AContext: TAccessContext; const AId: string): TFiscalDocument;
begin
  if not IsCanonicalId(LowerCase(AId)) or
    not FRepository.Find(AContext.Scope.EstablishmentId, LowerCase(AId), False, Result) then
    raise ERecordNotFound.Create('not_found');
end;

function TFiscalDocumentService.Reload(const AEstablishmentId, AId: string): TFiscalDocument;
var
  Found: TFiscalDocument;
begin
  InTransaction(
    procedure
    begin
      if not FRepository.Find(AEstablishmentId, AId, False, Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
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
    // Dados do simulador nunca vão para o documento.
    Pay.Integrated := Payment.CardIntegrated and not Payment.CardSimulated;
    Pay.AcquirerDocument := Payment.CardAcquirerDocument;
    Pay.Brand := Payment.CardBrand;
    Pay.Authorization := Payment.CardAuthorization;
    Pay.Description := Payment.MethodDescription;
    Pay.AmountCents := Payment.AmountCents;
    Result.Payments := Result.Payments + [Pay];
  end;
  Result.ChangeCents := AOrder.ChangeCents;
end;

procedure TFiscalDocumentService.Persist(const ADocument: TFiscalDocument; const AKind: string; const ACode: Integer;
  const AReason, AProtocol, AUserId: string);
begin
  InTransaction(
    procedure
    begin
      FRepository.Save(ADocument);
      if AKind <> '' then
        FRepository.InsertEvent(ADocument.EstablishmentId, ADocument.Id, AKind, ACode, AReason, AProtocol, AUserId);
    end);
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
  InTransaction(
    procedure
    begin
      FPrint.InsertJob(Job);
    end);
end;

procedure TFiscalDocumentService.GoContingency(var ADocument: TFiscalDocument; ARequest: TNfceRequest;
  const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials; const ADetail, AUserId: string);
var
  Built: TNfceDocument;
begin
  ADocument.LastAttemptAt := UtcNow;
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
  ADocument.ContingencyAt := UtcNow;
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
        if ADocument.AuthorizedAt = '' then ADocument.AuthorizedAt := UtcNow;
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
          if ADocument.AuthorizedAt = '' then ADocument.AuthorizedAt := UtcNow;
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
  ADocument.LastAttemptAt := UtcNow;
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
      ADocument.LastAttemptAt := UtcNow;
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
  InTransaction(
    procedure
    begin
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
    end);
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

function TFiscalDocumentService.Cancel(const ACaller: TCaller; const AEstablishmentId, AId, AReason: string): TFiscalEventResult;
var
  Context: TAccessContext;
  Document: TFiscalDocument;
  Settings: TFiscalSettings;
  Pfx, Password, Csc: TBytes;
  Creds: TFiscalCredentials;
  Reply: TFiscalReply;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'fiscal.cancel', False,
    procedure(AContext: TAccessContext)
    var
      Cnpj: string;
    begin
      Context := AContext;
      try
        TFiscalRules.CheckJustification(AReason);
      except
        on E: EFiscalRule do raise EDomainValidation.Create(E.Message);
      end;
      Document := LoadDocument(Context, AId);
      if Document.Status <> 'authorized' then
        raise EOrderConflict.Create('document_not_authorized');
      LoadEmitter(Context.Scope.EstablishmentId, Settings, Cnpj, Pfx, Password, Csc);
      Audit('fiscal.cancel', Document.Id, Context);
    end);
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
    if Document.CancelledAt = '' then Document.CancelledAt := UtcNow;
  end;
  Persist(Document, 'cancel', Reply.Code, Reply.Reason, Reply.Protocol, Context.Identity.UserId);
  if Document.Status <> 'cancelled' then
    raise EFiscalEventRejected.Create(Format('fiscal_rejected:%d:%s', [Reply.Code, Reply.Reason]));
  Result.Document := Reload(Document.EstablishmentId, Document.Id);
  Result.Code := Reply.Code;
  Result.Reason := Reply.Reason;
  Result.Protocol := Reply.Protocol;
end;

function TFiscalDocumentService.Consult(const ACaller: TCaller; const AEstablishmentId, AId: string): TFiscalEventResult;
var
  Context: TAccessContext;
  Document: TFiscalDocument;
  Settings: TFiscalSettings;
  Pfx, Password, Csc: TBytes;
  Creds: TFiscalCredentials;
  Reply: TFiscalReply;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'fiscal.emit', False,
    procedure(AContext: TAccessContext)
    var
      Cnpj: string;
    begin
      Context := AContext;
      Document := LoadDocument(Context, AId);
      if Document.AccessKey = '' then
        raise EOrderConflict.Create('document_without_key');
      LoadEmitter(Context.Scope.EstablishmentId, Settings, Cnpj, Pfx, Password, Csc);
    end);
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
        if Document.AuthorizedAt = '' then Document.AuthorizedAt := UtcNow;
      end;
    foCancelled:
      if Document.Status <> 'cancelled' then
      begin
        Document.Status := 'cancelled';
        Document.CancelProtocol := Reply.Protocol;
        if Document.CancelledAt = '' then Document.CancelledAt := UtcNow;
      end;
  end;
  Persist(Document, 'consult', Reply.Code, Reply.Reason, Reply.Protocol, Context.Identity.UserId);
  Result.Document := Reload(Document.EstablishmentId, Document.Id);
  Result.Code := Reply.Code;
  Result.Reason := Reply.Reason;
  Result.Protocol := Reply.Protocol;
end;

procedure TFiscalDocumentService.DeleteLogo(const ACaller: TCaller; const ACompanyId: string);
begin
  RunCompany(ACaller, ACompanyId, 'companies.write', False,
    procedure(Context: TAccessContext)
    begin
      FRepository.DeleteLogo(Context.Scope.CompanyId);
      Audit('companies.logo_delete', Context.Scope.CompanyId, Context);
    end);
end;

function TFiscalDocumentService.Emit(const ACaller: TCaller; const AEstablishmentId, AOrderId: string; const AAutomatic: Boolean; out AFound: Boolean): TFiscalDocument;
var
  Context: TAccessContext;
  Settings: TFiscalSettings;
  Pfx, Password, Csc: TBytes;
  Request: TNfceRequest;
  Creds: TFiscalCredentials;
  Permission: string;
  Found: TFiscalDocument;
  Existing: Boolean;
begin
  AFound := False;
  Existing := False;
  if AAutomatic then Permission := 'payments.write' else Permission := 'fiscal.emit';
  RunEstablishment(ACaller, AEstablishmentId, Permission, False,
    procedure(AContext: TAccessContext)
    var
      Order: TOrder;
      Cnpj: string;
      Series, Number: Integer;
    begin
      Context := AContext;
      if not IsCanonicalId(LowerCase(AOrderId)) or
        not FOrders.Find(Context.Scope.EstablishmentId, LowerCase(AOrderId), True, Order) then
        raise ERecordNotFound.Create('not_found');
      // gb_dfe: nota já emitida (com ou sem protocolo) não é emitida de novo; retransmite-se.
      if FRepository.FindByOrder(Context.Scope.EstablishmentId, Order.Id, Found) then
      begin
        Existing := True;
        Exit;
      end;
      if Order.Status <> osPaid then
        raise EOrderConflict.Create('order_not_paid');
      if not FSettings.Find(Context.Scope.EstablishmentId, Settings) or not Settings.NfceEnabled then
      begin
        if AAutomatic then
        begin
          Found := Default(TFiscalDocument);
          Exit;
        end;
        raise EOrderConflict.Create('nfce_disabled');
      end;
      if Settings.Production then
        for var Paid in Order.Payments do
          if Paid.CardSimulated then
            raise EOrderConflict.Create('simulated_payment_in_production');
      LoadEmitter(Context.Scope.EstablishmentId, Settings, Cnpj, Pfx, Password, Csc);
      if not FRepository.ReserveNumber(Context.Scope.EstablishmentId, Series, Number) then
        raise EOrderConflict.Create('nfce_disabled');
      Request := BuildRequest(Order, FRepository.ItemTaxes(Order.CompanyId, Order.Id), Cnpj, Series, Number);
      Found := Default(TFiscalDocument);
      Found.Id := NewId;
      Found.CompanyId := Order.CompanyId;
      Found.EstablishmentId := Order.EstablishmentId;
      Found.OrderId := Order.Id;
      Found.OrderNumber := Order.Number;
      Found.Model := 65;
      Found.Series := Series;
      Found.Number := Number;
      if Settings.Production then Found.Environment := 1 else Found.Environment := 2;
      Found.EmissionType := 1;
      Found.Status := 'pending';
      Found.IssuedAt := UtcNow;
      Found.TotalCents := Request.TotalCents;
      Found.CustomerDocument := Order.CustomerDocument;
      Found.Version := 1;
      FRepository.Insert(Found);
      Audit('fiscal.emit', Found.Id, Context);
    end);
  AFound := Existing;
  Result := Found;
  // Já emitida ou emissão automática desligada: nada a transmitir.
  if Existing or (Found.Id = '') then
    Exit;
  Creds := Credentials(Pfx, Password, Csc);
  try
    Process(Result, Request, Settings, Creds, Context.Identity.UserId);
  finally
    Wipe(Creds);
  end;
  Result := Reload(Result.EstablishmentId, Result.Id);
end;

function TFiscalDocumentService.CompanyLogo(const ACaller: TCaller; const ACompanyId: string; out AMediaType: string): TBytes;
var
  Found: TBytes;
  MediaType: string;
begin
  RunCompany(ACaller, ACompanyId, 'companies.read', False,
    procedure(Context: TAccessContext)
    begin
      if not FRepository.ReadLogo(Context.Scope.CompanyId, MediaType, Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  AMediaType := MediaType;
  Result := Found;
end;

function TFiscalDocumentService.EstablishmentLogo(const ACaller: TCaller; const AEstablishmentId: string; out AMediaType: string): TBytes;
var
  Found: TBytes;
  MediaType: string;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'print_jobs.read', False,
    procedure(Context: TAccessContext)
    begin
      if not FRepository.ReadLogo(Context.Scope.CompanyId, MediaType, Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  AMediaType := MediaType;
  Result := Found;
end;

function TFiscalDocumentService.Get(const ACaller: TCaller; const AEstablishmentId, AId: string; const AWithXml: Boolean): TFiscalDocument;
var
  Found: TFiscalDocument;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'fiscal.read', False,
    procedure(Context: TAccessContext)
    begin
      if not IsCanonicalId(LowerCase(AId)) or
        not FRepository.Find(Context.Scope.EstablishmentId, LowerCase(AId), AWithXml, Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

function TFiscalDocumentService.Invalidate(const ACaller: TCaller; const AEstablishmentId: string; const ASeries, AFirst, ALast: Integer; const AReason: string): TFiscalInvalidation;
var
  Context: TAccessContext;
  Settings: TFiscalSettings;
  Cnpj: string;
  Pfx, Password, Csc: TBytes;
  Creds: TFiscalCredentials;
  Reply: TFiscalReply;
  Environment: Integer;
  Invalidation: TFiscalInvalidation;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'fiscal.cancel', False,
    procedure(AContext: TAccessContext)
    begin
      Context := AContext;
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
    end);
  Creds := Credentials(Pfx, Password, Csc);
  try
    Reply := FProvider.InvalidateNfce(Settings, Creds, Cnpj, ASeries, AFirst, ALast, Trim(AReason));
  finally
    Wipe(Creds);
  end;
  Invalidation := Default(TFiscalInvalidation);
  Invalidation.Id := NewId;
  Invalidation.Series := ASeries;
  Invalidation.FirstNumber := AFirst;
  Invalidation.LastNumber := ALast;
  Invalidation.Environment := Environment;
  Invalidation.Reason := Trim(AReason);
  Invalidation.StatusCode := Reply.Code;
  Invalidation.StatusReason := Copy(Reply.Reason, 1, 255);
  Invalidation.Protocol := Reply.Protocol;
  if Reply.Code = 102 then Invalidation.Status := 'authorized' else Invalidation.Status := 'rejected';
  Invalidation.CreatedAt := UtcNow;
  InTransaction(
    procedure
    begin
      FRepository.InsertInvalidation(Context.Scope.CompanyId, Context.Scope.EstablishmentId, Invalidation,
        Context.Identity.UserId);
      Audit('fiscal.invalidate', Invalidation.Id, Context);
    end);
  Result := Invalidation;
end;

function TFiscalDocumentService.List(const ACaller: TCaller; const AEstablishmentId, AStatus: string; const ALimit: Integer): TArray<TFiscalDocument>;
var
  Found: TArray<TFiscalDocument>;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'fiscal.read', False,
    procedure(Context: TAccessContext)
    begin
      if (AStatus <> '') and (IndexStr(AStatus, ['open', 'pending', 'contingency', 'authorized', 'rejected', 'denied',
        'cancelled']) < 0) then
        raise EDomainValidation.Create('invalid_field:status');
      if (ALimit < 1) or (ALimit > 200) then
        raise EDomainValidation.Create('invalid_field:limit');
      Found := FRepository.List(Context.Scope.EstablishmentId, AStatus, ALimit);
    end);
  Result := Found;
end;

function TFiscalDocumentService.ListInvalidations(const ACaller: TCaller; const AEstablishmentId: string): TArray<TFiscalInvalidation>;
var
  Found: TArray<TFiscalInvalidation>;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'fiscal.read', False,
    procedure(Context: TAccessContext)
    begin
      Found := FRepository.Invalidations(Context.Scope.EstablishmentId);
    end);
  Result := Found;
end;

function TFiscalDocumentService.PrintDanfe(const ACaller: TCaller; const AEstablishmentId, AId: string): TFiscalDocument;
var
  Context: TAccessContext;
  Settings: TFiscalSettings;
  Request: TNfceRequest;
  Found: TFiscalDocument;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'print_jobs.write', False,
    procedure(AContext: TAccessContext)
    var
      Order: TOrder;
      Cnpj: string;
      Pfx, Password, Csc: TBytes;
    begin
      Context := AContext;
      Found := LoadDocument(Context, AId);
      if (Found.Status <> 'authorized') and (Found.Status <> 'contingency') then
        raise EOrderConflict.Create('document_not_authorized');
      if not FOrders.Find(Context.Scope.EstablishmentId, Found.OrderId, True, Order) then
        raise ERecordNotFound.Create('not_found');
      LoadEmitter(Context.Scope.EstablishmentId, Settings, Cnpj, Pfx, Password, Csc);
      Request := BuildRequest(Order, FRepository.ItemTaxes(Order.CompanyId, Order.Id), Cnpj, Found.Series,
        Found.Number);
      try
        Request.IssuedAt := ISO8601ToDate(Found.IssuedAt, False);
      except
        on EConvertError do ;
      end;
    end);
  Result := Found;
  EnqueueDanfe(Result, Request, Settings, True, Context.Identity.UserId);
end;

function TFiscalDocumentService.Retransmit(const ACaller: TCaller; const AEstablishmentId, AId: string): TFiscalDocument;
var
  Context: TAccessContext;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'fiscal.emit', False,
    procedure(AContext: TAccessContext)
    begin
      Context := AContext;
      if not IsCanonicalId(LowerCase(AId)) then raise ERecordNotFound.Create('not_found');
      Audit('fiscal.retransmit', LowerCase(AId), Context);
    end);
  Result := RetransmitDocument(Context, LowerCase(AId));
end;

function TFiscalDocumentService.RetransmitPending(const ACaller: TCaller; const AEstablishmentId: string): TRetransmitSummary;
var
  Context: TAccessContext;
  Documents: TArray<TFiscalDocument>;
  Document: TFiscalDocument;
begin
  Result := Default(TRetransmitSummary);
  RunEstablishment(ACaller, AEstablishmentId, 'fiscal.emit', False,
    procedure(AContext: TAccessContext)
    begin
      Context := AContext;
      // Pendentes e contingências, mais antigos primeiro (rejeitadas pedem correção antes).
      Documents := FRepository.List(Context.Scope.EstablishmentId, 'open', 50);
    end);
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

procedure TFiscalDocumentService.SaveLogo(const ACaller: TCaller; const ACompanyId, AMediaType: string; const AContent: TBytes);
begin
  RunCompany(ACaller, ACompanyId, 'companies.write', False,
    procedure(Context: TAccessContext)
    begin
      if (Length(AContent) = 0) or (Length(AContent) > 512 * 1024) then
        raise EDomainValidation.Create('invalid_field:data_base64');
      // O tipo vem do conteúdo (assinatura do arquivo), não do que o cliente declarou.
      if (LogoMediaType(AContent) = '') or (LogoMediaType(AContent) <> AMediaType) then
        raise EDomainValidation.Create('invalid_field:media_type');
      FRepository.SaveLogo(Context.Scope.CompanyId, AMediaType, AContent, Context.Identity.UserId);
      Audit('companies.logo', Context.Scope.CompanyId, Context);
    end);
end;
end.
