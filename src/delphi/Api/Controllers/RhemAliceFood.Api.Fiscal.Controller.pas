unit RhemAliceFood.Api.Fiscal.Controller;

// Contexto Fiscal (ADR-0028): parâmetros da filial e NFC-e sobre TFiscalSettingsService e
// TFiscalDocumentService; as exceções fiscais viram HTTP no Handle registrado abaixo.
//

// Parâmetros fiscais da filial (emitente da NFC-e):
//   GET /v1/establishments/{id}/fiscal-settings              leitura (ETag); 404 se não configurado
//   PUT /v1/establishments/{id}/fiscal-settings              cria (sem If-Match) ou altera (If-Match)
//   PUT /v1/establishments/{id}/fiscal-settings/certificate  {pfx_base64, password}: certificado A1
//   GET /v1/establishments/{id}/fiscal/status                status do serviço da SEFAZ (502 se fora)
// Segredos são só de escrita: csc_token (ausente mantém; null limpa), certificado e senha nunca voltam.
// Dados fiscais do produto: recurso product-fiscal do motor de cadastros (Controllers.Records).
//
// NFC-e (Fase 8). Rotas por filial:
//   POST /v1/establishments/{e}/orders/{id}/nfce                       emite (201; 200 se já existia)
//   GET  /v1/establishments/{e}/fiscal/documents[?status=open|pending|contingency|authorized|
//        rejected|denied|cancelled&limit=1..200]
//   GET  .../fiscal/documents/{id}                                      detalhe
//   GET  .../fiscal/documents/{id}/xml                                  XML assinado ou nfeProc
//   POST .../fiscal/documents/{id}/retransmit                           pendente, contingência, rejeitada
//   POST .../fiscal/documents/retransmit-pending                        lote (pendentes e contingências)
//   POST .../fiscal/documents/{id}/consult                              consulta a chave na SEFAZ
//   POST .../fiscal/documents/{id}/cancel          {reason}             evento 110111 (15+ caracteres)
//   POST .../fiscal/documents/{id}/print                                DANFE de novo na fila
//   GET  .../fiscal/invalidations
//   POST .../fiscal/invalidations                  {series, first_number, last_number, reason}
//   PUT/GET/DELETE /v1/companies/{c}/logo          {media_type, data_base64} logotipo do DANFE
//   GET  .../fiscal/logo                                                logotipo para o Desktop imprimir
// Permissões: fiscal.read (consultas), fiscal.emit (emitir, retransmitir, consultar na SEFAZ),
// fiscal.cancel (cancelar, inutilizar), print_jobs.write (reimprimir o DANFE).

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TFiscalController = class(TApiController)
  private
    procedure ReadSettings(Req: THorseRequest; Res: THorseResponse);
    procedure SaveSettings(Req: THorseRequest; Res: THorseResponse);
    procedure SaveCertificate(Req: THorseRequest; Res: THorseResponse);
    procedure ServiceStatus(Req: THorseRequest; Res: THorseResponse);
    procedure EmitOrder(Req: THorseRequest; Res: THorseResponse);
    procedure ListDocuments(Req: THorseRequest; Res: THorseResponse);
    procedure ReadDocument(Req: THorseRequest; Res: THorseResponse);
    procedure ReadXml(Req: THorseRequest; Res: THorseResponse);
    procedure RetransmitDocument(Req: THorseRequest; Res: THorseResponse);
    procedure RetransmitPending(Req: THorseRequest; Res: THorseResponse);
    procedure ConsultDocument(Req: THorseRequest; Res: THorseResponse);
    procedure CancelDocument(Req: THorseRequest; Res: THorseResponse);
    procedure PrintDocument(Req: THorseRequest; Res: THorseResponse);
    procedure ListInvalidations(Req: THorseRequest; Res: THorseResponse);
    procedure CreateInvalidation(Req: THorseRequest; Res: THorseResponse);
    procedure SaveLogo(Req: THorseRequest; Res: THorseResponse);
    procedure DeleteLogo(Req: THorseRequest; Res: THorseResponse);
    procedure CompanyLogo(Req: THorseRequest; Res: THorseResponse);
    procedure EstablishmentLogo(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, System.NetEncoding, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Domain.Fiscal.Settings, RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Fiscal.SettingsPorts, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Application.Fiscal.Services, RhemAliceFood.Api.Core.Errors, RhemAliceFood.Api.Core.Http,
  RhemAliceFood.Api.Core.RequestContext;

const
  Base = '/v1/establishments/:establishment_id/fiscal';

function FiscalSettings(const Req: THorseRequest): TFiscalSettingsService;
begin
  Result := TApiScope.Resolve<TFiscalSettingsService>(Req);
end;

function FiscalDocuments(const Req: THorseRequest): TFiscalDocumentService;
begin
  Result := TApiScope.Resolve<TFiscalDocumentService>(Req);
end;

function Handle(const E: Exception; const AReply: TErrorReply): Boolean;
begin
  Result := True;
  if E is EFiscalPreconditionRequired then AReply.Fail(428, E.Message)
  else if E is EFiscalEventRejected then AReply.Fail(422, E.Message)
  else if E is EFiscalBuildFailed then AReply.Fail(422, 'fiscal_build_failed')
  else if E is EFiscalProviderUnavailable then
  begin
    // Detalhe técnico (SEFAZ/TLS/tempo) só no log; nunca contém certificado, senha ou CSC.
    AReply.Log.Error(Format('%s fiscal_provider_unavailable: %s',
      [AReply.RequestId, EFiscalProviderUnavailable(E).Detail]));
    AReply.Fail(502, 'fiscal_provider_unavailable');
  end
  else
    Result := False;
end;

function Text(const AValue: string): TJSONValue;
begin
  if AValue = '' then
    Result := TJSONNull.Create
  else
    Result := TJSONString.Create(AValue);
end;

function SettingsJson(const S: TFiscalSettings): TJSONObject;
var
  Certificate: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('establishment_id', S.EstablishmentId);
  Result.AddPair('company_id', S.CompanyId);
  Result.AddPair('legal_name', Text(S.LegalName));
  Result.AddPair('trade_name', Text(S.TradeName));
  Result.AddPair('state_registration', Text(S.StateRegistration));
  Result.AddPair('municipal_registration', Text(S.MunicipalRegistration));
  if S.TaxRegime = 0 then
    Result.AddPair('tax_regime', TJSONNull.Create)
  else
    Result.AddPair('tax_regime', TJSONNumber.Create(S.TaxRegime));
  Result.AddPair('zip_code', Text(S.ZipCode));
  Result.AddPair('street', Text(S.Street));
  Result.AddPair('street_number', Text(S.StreetNumber));
  Result.AddPair('complement', Text(S.Complement));
  Result.AddPair('district', Text(S.District));
  Result.AddPair('city', Text(S.City));
  Result.AddPair('city_code', Text(S.CityCode));
  Result.AddPair('state', Text(S.State));
  Result.AddPair('phone', Text(S.Phone));
  if S.Production then
    Result.AddPair('environment', 'production')
  else
    Result.AddPair('environment', 'homologation');
  Result.AddPair('nfce_enabled', TJSONBool.Create(S.NfceEnabled));
  Result.AddPair('nfce_series', TJSONNumber.Create(S.NfceSeries));
  Result.AddPair('nfce_next_number', TJSONNumber.Create(S.NfceNextNumber));
  Result.AddPair('csc_id', Text(S.CscId));
  Result.AddPair('csc_configured', TJSONBool.Create(S.CscConfigured));
  if S.CertificateConfigured then
  begin
    Certificate := TJSONObject.Create;
    Certificate.AddPair('subject', S.CertificateSubject);
    Certificate.AddPair('document', S.CertificateDocument);
    Certificate.AddPair('expires_at', S.CertificateExpiresAt);
    Result.AddPair('certificate', Certificate);
  end
  else
    Result.AddPair('certificate', TJSONNull.Create);
  Result.AddPair('version', TJSONNumber.Create(S.Version));
  Result.AddPair('created_at', S.CreatedAt);
  Result.AddPair('updated_at', S.UpdatedAt);
end;

function Optional(const ABody: TJSONObject; const AName: string): string;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then
    Exit('');
  if not (Value is TJSONString) then
    raise EResourceValidation.Create('invalid_field:' + AName);
  Result := Trim(Value.Value);
end;

function IntegerField(const ABody: TJSONObject; const AName: string; const ADefault: Integer): Integer;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then
    Exit(ADefault);
  if not (Value is TJSONNumber) or not TryStrToInt(Value.ToString, Result) then
    raise EResourceValidation.Create('invalid_field:' + AName);
end;

procedure WriteSettings(const AResponse: THorseResponse; const ASettings: TFiscalSettings);
begin
  WriteEtag(AResponse, ASettings.Version);
  WriteJson(AResponse, 200, SettingsJson(ASettings));
end;

procedure TFiscalController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/fiscal-settings', ReadSettings);
  THorse.Put('/v1/establishments/:establishment_id/fiscal-settings', SaveSettings);
  THorse.Put('/v1/establishments/:establishment_id/fiscal-settings/certificate', SaveCertificate);
  THorse.Get('/v1/establishments/:establishment_id/fiscal/status', ServiceStatus);
  THorse.Post('/v1/establishments/:establishment_id/orders/:order_id/nfce', EmitOrder);
  THorse.Get(Base + '/documents', ListDocuments);
  THorse.Post(Base + '/documents/retransmit-pending', RetransmitPending);
  THorse.Get(Base + '/documents/:document_id', ReadDocument);
  THorse.Get(Base + '/documents/:document_id/xml', ReadXml);
  THorse.Post(Base + '/documents/:document_id/retransmit', RetransmitDocument);
  THorse.Post(Base + '/documents/:document_id/consult', ConsultDocument);
  THorse.Post(Base + '/documents/:document_id/cancel', CancelDocument);
  THorse.Post(Base + '/documents/:document_id/print', PrintDocument);
  THorse.Get(Base + '/invalidations', ListInvalidations);
  THorse.Post(Base + '/invalidations', CreateInvalidation);
  // Logotipo da empresa no DANFE.
  THorse.Put('/v1/companies/:company_id/logo', SaveLogo);
  THorse.Get('/v1/companies/:company_id/logo', CompanyLogo);
  THorse.Delete('/v1/companies/:company_id/logo', DeleteLogo);
  THorse.Get(Base + '/logo', EstablishmentLogo);
end;

procedure TFiscalController.ReadSettings(Req: THorseRequest; Res: THorseResponse);
begin
  WriteSettings(Res, FiscalSettings(Req).Settings(RequestCaller(Req), Req.Params['establishment_id']));
end;

procedure TFiscalController.SaveSettings(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Settings: TFiscalSettings;
  Expected: Integer;
  Environment, CscToken: string;
  Value: TJSONValue;
  ClearCsc: Boolean;
begin
  Expected := 0;
  if Header(Req, 'If-Match') <> '' then
    Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['legal_name', 'trade_name', 'state_registration', 'municipal_registration',
      'tax_regime', 'zip_code', 'street', 'street_number', 'complement', 'district', 'city', 'city_code',
      'state', 'phone', 'environment', 'nfce_enabled', 'nfce_series', 'nfce_next_number', 'csc_id', 'csc_token']);
    Settings := Default(TFiscalSettings);
    Settings.EstablishmentId := Req.Params['establishment_id'];
    Settings.LegalName := Optional(Body, 'legal_name');
    Settings.TradeName := Optional(Body, 'trade_name');
    Settings.StateRegistration := UpperCase(Optional(Body, 'state_registration'));
    Settings.MunicipalRegistration := Optional(Body, 'municipal_registration');
    Settings.TaxRegime := IntegerField(Body, 'tax_regime', 0);
    Settings.ZipCode := Optional(Body, 'zip_code');
    Settings.Street := Optional(Body, 'street');
    Settings.StreetNumber := Optional(Body, 'street_number');
    Settings.Complement := Optional(Body, 'complement');
    Settings.District := Optional(Body, 'district');
    Settings.City := Optional(Body, 'city');
    Settings.CityCode := Optional(Body, 'city_code');
    Settings.State := UpperCase(Optional(Body, 'state'));
    Settings.Phone := Optional(Body, 'phone');
    Environment := TextField(Body, 'environment');
    if Environment = 'production' then
      Settings.Production := True
    else if Environment <> 'homologation' then
      raise EResourceValidation.Create('invalid_field:environment');
    Settings.NfceEnabled := BoolField(Body, 'nfce_enabled');
    Settings.NfceSeries := IntegerField(Body, 'nfce_series', 1);
    Settings.NfceNextNumber := IntegerField(Body, 'nfce_next_number', 1);
    Settings.CscId := Optional(Body, 'csc_id');
    Value := Body.GetValue('csc_token');
    ClearCsc := Value is TJSONNull;
    CscToken := '';
    if (Value <> nil) and not ClearCsc then
    begin
      if not (Value is TJSONString) or (Value.Value = '') then
        raise EResourceValidation.Create('invalid_field:csc_token');
      CscToken := Value.Value;
    end;
    Settings := FiscalSettings(Req).SaveSettings(RequestCaller(Req), Settings, CscToken, ClearCsc, Expected);
  finally
    Body.Free;
  end;
  WriteSettings(Res, Settings);
end;

procedure TFiscalController.SaveCertificate(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Data, Password: string;
  Pfx: TBytes;
begin
  Body := ReadJsonObject(Req, MaxCertificateUploadBytes);
  try
    RequireOnlyFields(Body, ['pfx_base64', 'password']);
    Data := TextField(Body, 'pfx_base64');
    Password := TextField(Body, 'password');
    try
      Pfx := TNetEncoding.Base64.DecodeStringToBytes(Data);
    except
      raise EResourceValidation.Create('invalid_field:pfx_base64');
    end;
    if Length(Pfx) = 0 then
      raise EResourceValidation.Create('invalid_field:pfx_base64');
    WriteSettings(Res, FiscalSettings(Req).SaveCertificate(RequestCaller(Req), Req.Params['establishment_id'], Pfx,
      Password));
  finally
    Body.Free;
    Password := '';
  end;
end;

procedure TFiscalController.ServiceStatus(Req: THorseRequest; Res: THorseResponse);
var
  Status: TFiscalServiceStatus;
  Body: TJSONObject;
begin
  Status := FiscalSettings(Req).CheckService(RequestCaller(Req), Req.Params['establishment_id']);
  Body := TJSONObject.Create;
  Body.AddPair('code', TJSONNumber.Create(Status.Code));
  Body.AddPair('reason', Status.Reason);
  Body.AddPair('in_operation', TJSONBool.Create(Status.Code = 107));
  Body.AddPair('state', Status.State);
  if Status.Production then
    Body.AddPair('environment', 'production')
  else
    Body.AddPair('environment', 'homologation');
  Body.AddPair('received_at', Text(Status.ReceivedAt));
  Body.AddPair('average_seconds', TJSONNumber.Create(Status.AverageSeconds));
  WriteJson(Res, 200, Body);
end;

function DocumentJson(const ADocument: TFiscalDocument): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ADocument.Id);
  Result.AddPair('order_id', Text(ADocument.OrderId));
  Result.AddPair('order_number', TJSONNumber.Create(ADocument.OrderNumber));
  Result.AddPair('model', TJSONNumber.Create(ADocument.Model));
  Result.AddPair('series', TJSONNumber.Create(ADocument.Series));
  Result.AddPair('number', TJSONNumber.Create(ADocument.Number));
  if ADocument.Environment = 1 then Result.AddPair('environment', 'production')
  else Result.AddPair('environment', 'homologation');
  if ADocument.EmissionType = 9 then Result.AddPair('emission_type', 'offline_contingency')
  else Result.AddPair('emission_type', 'normal');
  Result.AddPair('status', ADocument.Status);
  Result.AddPair('access_key', Text(ADocument.AccessKey));
  Result.AddPair('issued_at', Text(ADocument.IssuedAt));
  Result.AddPair('authorized_at', Text(ADocument.AuthorizedAt));
  Result.AddPair('protocol', Text(ADocument.Protocol));
  if ADocument.StatusCode > 0 then Result.AddPair('status_code', TJSONNumber.Create(ADocument.StatusCode))
  else Result.AddPair('status_code', TJSONNull.Create);
  Result.AddPair('status_reason', Text(ADocument.StatusReason));
  Result.AddPair('total_cents', TJSONNumber.Create(ADocument.TotalCents));
  Result.AddPair('customer_document', Text(ADocument.CustomerDocument));
  Result.AddPair('qr_code', Text(ADocument.QrCode));
  Result.AddPair('consult_url', Text(ADocument.ConsultUrl));
  Result.AddPair('contingency_at', Text(ADocument.ContingencyAt));
  Result.AddPair('contingency_reason', Text(ADocument.ContingencyReason));
  Result.AddPair('cancel_protocol', Text(ADocument.CancelProtocol));
  Result.AddPair('cancel_reason', Text(ADocument.CancelReason));
  Result.AddPair('cancelled_at', Text(ADocument.CancelledAt));
  Result.AddPair('attempts', TJSONNumber.Create(ADocument.Attempts));
  Result.AddPair('last_attempt_at', Text(ADocument.LastAttemptAt));
  Result.AddPair('created_at', ADocument.CreatedAt);
  Result.AddPair('version', TJSONNumber.Create(ADocument.Version));
end;

function EventJson(const AEvent: TFiscalEventResult): TJSONObject;
var Event: TJSONObject;
begin
  Result := DocumentJson(AEvent.Document);
  Event := TJSONObject.Create;
  Event.AddPair('status_code', TJSONNumber.Create(AEvent.Code));
  Event.AddPair('status_reason', AEvent.Reason);
  Event.AddPair('protocol', Text(AEvent.Protocol));
  Result.AddPair('event', Event);
end;

function InvalidationJson(const AItem: TFiscalInvalidation): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AItem.Id);
  Result.AddPair('series', TJSONNumber.Create(AItem.Series));
  Result.AddPair('first_number', TJSONNumber.Create(AItem.FirstNumber));
  Result.AddPair('last_number', TJSONNumber.Create(AItem.LastNumber));
  Result.AddPair('reason', AItem.Reason);
  Result.AddPair('status', AItem.Status);
  if AItem.StatusCode > 0 then Result.AddPair('status_code', TJSONNumber.Create(AItem.StatusCode))
  else Result.AddPair('status_code', TJSONNull.Create);
  Result.AddPair('status_reason', Text(AItem.StatusReason));
  Result.AddPair('protocol', Text(AItem.Protocol));
  Result.AddPair('created_at', AItem.CreatedAt);
end;

function IntOf(const ABody: TJSONObject; const AName: string; const ADefault: Int64; const ARequired: Boolean): Int64;
var Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then
  begin
    if ARequired then raise EResourceValidation.Create('required_field:' + AName);
    Exit(ADefault);
  end;
  if not (Value is TJSONNumber) or not TryStrToInt64(Value.ToString, Result) or (Result < 0) or
    (Result > 999999999) then
    raise EResourceValidation.Create('invalid_field:' + AName);
end;


procedure TFiscalController.EmitOrder(Req: THorseRequest; Res: THorseResponse);
var
  Document: TFiscalDocument;
  Found: Boolean;
begin
  Document := FiscalDocuments(Req).Emit(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id'], False, Found);
  if Found then WriteJson(Res, 200, DocumentJson(Document)) else WriteJson(Res, 201, DocumentJson(Document));
end;

procedure TFiscalController.ListDocuments(Req: THorseRequest; Res: THorseResponse);
var
  Documents: TArray<TFiscalDocument>;
  Document: TFiscalDocument;
  Data: TJSONArray;
  Limit: Integer;
begin
  if QueryValue(Req, 'limit') = '' then Limit := 50
  else if not TryStrToInt(QueryValue(Req, 'limit'), Limit) then raise EResourceValidation.Create('invalid_field:limit');
  Documents := FiscalDocuments(Req).List(RequestCaller(Req), Req.Params['establishment_id'], QueryValue(Req, 'status'), Limit);
  Data := TJSONArray.Create;
  for Document in Documents do Data.AddElement(DocumentJson(Document));
  WriteJson(Res, 200, ListEnvelope(Data, 1, Length(Documents), Length(Documents)));
end;

procedure TFiscalController.ReadDocument(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, DocumentJson(FiscalDocuments(Req).Get(RequestCaller(Req), Req.Params['establishment_id'],
    Req.Params['document_id'], False)));
end;

procedure TFiscalController.ReadXml(Req: THorseRequest; Res: THorseResponse);
var
  Document: TFiscalDocument;
begin
  Document := FiscalDocuments(Req).Get(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['document_id'], True);
  if Document.Xml = '' then raise ERecordNotFound.Create('not_found');
  Res.Send(Document.Xml).ContentType('application/xml; charset=utf-8').Status(200);
end;

procedure TFiscalController.RetransmitDocument(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, DocumentJson(FiscalDocuments(Req).Retransmit(RequestCaller(Req), Req.Params['establishment_id'],
    Req.Params['document_id'])));
end;

procedure TFiscalController.RetransmitPending(Req: THorseRequest; Res: THorseResponse);
var
  Summary: TRetransmitSummary;
  Data: TJSONObject;
begin
  Summary := FiscalDocuments(Req).RetransmitPending(RequestCaller(Req), Req.Params['establishment_id']);
  Data := TJSONObject.Create;
  Data.AddPair('processed', TJSONNumber.Create(Summary.Processed));
  Data.AddPair('authorized', TJSONNumber.Create(Summary.Authorized));
  Data.AddPair('contingency', TJSONNumber.Create(Summary.Contingency));
  Data.AddPair('pending', TJSONNumber.Create(Summary.Pending));
  Data.AddPair('rejected', TJSONNumber.Create(Summary.Rejected));
  WriteJson(Res, 200, Data);
end;

procedure TFiscalController.ConsultDocument(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, EventJson(FiscalDocuments(Req).Consult(RequestCaller(Req), Req.Params['establishment_id'],
    Req.Params['document_id'])));
end;

procedure TFiscalController.CancelDocument(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Reason: string;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['reason']);
    Reason := Optional(Body, 'reason');
  finally
    Body.Free;
  end;
  WriteJson(Res, 200, EventJson(FiscalDocuments(Req).Cancel(RequestCaller(Req), Req.Params['establishment_id'],
    Req.Params['document_id'], Reason)));
end;

procedure TFiscalController.PrintDocument(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 201, DocumentJson(FiscalDocuments(Req).PrintDanfe(RequestCaller(Req), Req.Params['establishment_id'],
    Req.Params['document_id'])));
end;

procedure TFiscalController.SaveLogo(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Data, MediaType: string;
  C: Char;
begin
  Body := ReadJsonObject(Req, 800 * 1024);
  try
    RequireOnlyFields(Body, ['media_type', 'data_base64']);
    MediaType := TextField(Body, 'media_type');
    Data := TextField(Body, 'data_base64');
  finally
    Body.Free;
  end;
  if (Data = '') or (Length(Data) mod 4 <> 0) then
    raise EResourceValidation.Create('invalid_field:data_base64');
  for C in Data do
    if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '+', '/', '=']) then
      raise EResourceValidation.Create('invalid_field:data_base64');
  FiscalDocuments(Req).SaveLogo(RequestCaller(Req), Req.Params['company_id'], MediaType,
    TNetEncoding.Base64.DecodeStringToBytes(Data));
  WriteNoContent(Res);
end;

procedure TFiscalController.DeleteLogo(Req: THorseRequest; Res: THorseResponse);
begin
  FiscalDocuments(Req).DeleteLogo(RequestCaller(Req), Req.Params['company_id']);
  WriteNoContent(Res);
end;

procedure WriteImage(const ARes: THorseResponse; const AMediaType: string; const AContent: TBytes);
begin
  ARes.AddHeader('X-Content-Type-Options', 'nosniff');
  ARes.ContentType(AMediaType);
  ARes.Status(200).Send(AContent);
end;

procedure TFiscalController.CompanyLogo(Req: THorseRequest; Res: THorseResponse);
var
  MediaType: string;
  Content: TBytes;
begin
  Content := FiscalDocuments(Req).CompanyLogo(RequestCaller(Req), Req.Params['company_id'], MediaType);
  WriteImage(Res, MediaType, Content);
end;

procedure TFiscalController.EstablishmentLogo(Req: THorseRequest; Res: THorseResponse);
var
  MediaType: string;
  Content: TBytes;
begin
  Content := FiscalDocuments(Req).EstablishmentLogo(RequestCaller(Req), Req.Params['establishment_id'], MediaType);
  WriteImage(Res, MediaType, Content);
end;

procedure TFiscalController.ListInvalidations(Req: THorseRequest; Res: THorseResponse);
var
  Items: TArray<TFiscalInvalidation>;
  Item: TFiscalInvalidation;
  Data: TJSONArray;
begin
  Items := FiscalDocuments(Req).ListInvalidations(RequestCaller(Req), Req.Params['establishment_id']);
  Data := TJSONArray.Create;
  for Item in Items do Data.AddElement(InvalidationJson(Item));
  WriteJson(Res, 200, ListEnvelope(Data, 1, Length(Items), Length(Items)));
end;

procedure TFiscalController.CreateInvalidation(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Series, First, Last: Int64;
  Reason: string;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['series', 'first_number', 'last_number', 'reason']);
    Series := IntOf(Body, 'series', 1, False);
    First := IntOf(Body, 'first_number', 0, True);
    Last := IntOf(Body, 'last_number', First, False);
    Reason := Optional(Body, 'reason');
  finally
    Body.Free;
  end;
  WriteJson(Res, 201, InvalidationJson(FiscalDocuments(Req).Invalidate(RequestCaller(Req), Req.Params['establishment_id'],
    Integer(Series), Integer(First), Integer(Last), Reason)));
end;

initialization
  RegisterErrorHandler(Handle);

end.
