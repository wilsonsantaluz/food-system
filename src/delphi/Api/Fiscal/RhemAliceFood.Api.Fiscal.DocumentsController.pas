unit RhemAliceFood.Api.Fiscal.DocumentsController;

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
  TFiscalDocumentsController = class(TApiController)
  private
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
  RhemAliceFood.Application.Fiscal.EmitFiscalDocument,
  RhemAliceFood.Application.Fiscal.ListFiscalDocuments,
  RhemAliceFood.Application.Fiscal.GetFiscalDocument,
  RhemAliceFood.Application.Fiscal.RetransmitFiscalDocument,
  RhemAliceFood.Application.Fiscal.RetransmitPendingDocuments,
  RhemAliceFood.Application.Fiscal.ConsultFiscalDocument,
  RhemAliceFood.Application.Fiscal.CancelFiscalDocument,
  RhemAliceFood.Application.Fiscal.InvalidateFiscalNumbers,
  RhemAliceFood.Application.Fiscal.ListFiscalInvalidations,
  RhemAliceFood.Application.Fiscal.PrintFiscalDanfe,
  RhemAliceFood.Application.Fiscal.SaveFiscalLogo,
  RhemAliceFood.Application.Fiscal.DeleteFiscalLogo,
  RhemAliceFood.Application.Fiscal.GetCompanyLogo,
  RhemAliceFood.Application.Fiscal.GetEstablishmentLogo,
  RhemAliceFood.Application.Core.Errors, System.SysUtils, System.JSON, System.NetEncoding,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Application.Fiscal.DocumentPorts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext;

const
  Base = '/v1/establishments/:establishment_id/fiscal';

function Nullable(const AText: string): TJSONValue;
begin
  if AText = '' then Result := TJSONNull.Create else Result := TJSONString.Create(AText);
end;

function DocumentJson(const ADocument: TFiscalDocument): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ADocument.Id);
  Result.AddPair('order_id', Nullable(ADocument.OrderId));
  Result.AddPair('order_number', TJSONNumber.Create(ADocument.OrderNumber));
  Result.AddPair('model', TJSONNumber.Create(ADocument.Model));
  Result.AddPair('series', TJSONNumber.Create(ADocument.Series));
  Result.AddPair('number', TJSONNumber.Create(ADocument.Number));
  if ADocument.Environment = 1 then Result.AddPair('environment', 'production')
  else Result.AddPair('environment', 'homologation');
  if ADocument.EmissionType = 9 then Result.AddPair('emission_type', 'offline_contingency')
  else Result.AddPair('emission_type', 'normal');
  Result.AddPair('status', ADocument.Status);
  Result.AddPair('access_key', Nullable(ADocument.AccessKey));
  Result.AddPair('issued_at', Nullable(ADocument.IssuedAt));
  Result.AddPair('authorized_at', Nullable(ADocument.AuthorizedAt));
  Result.AddPair('protocol', Nullable(ADocument.Protocol));
  if ADocument.StatusCode > 0 then Result.AddPair('status_code', TJSONNumber.Create(ADocument.StatusCode))
  else Result.AddPair('status_code', TJSONNull.Create);
  Result.AddPair('status_reason', Nullable(ADocument.StatusReason));
  Result.AddPair('total_cents', TJSONNumber.Create(ADocument.TotalCents));
  Result.AddPair('customer_document', Nullable(ADocument.CustomerDocument));
  Result.AddPair('qr_code', Nullable(ADocument.QrCode));
  Result.AddPair('consult_url', Nullable(ADocument.ConsultUrl));
  Result.AddPair('contingency_at', Nullable(ADocument.ContingencyAt));
  Result.AddPair('contingency_reason', Nullable(ADocument.ContingencyReason));
  Result.AddPair('cancel_protocol', Nullable(ADocument.CancelProtocol));
  Result.AddPair('cancel_reason', Nullable(ADocument.CancelReason));
  Result.AddPair('cancelled_at', Nullable(ADocument.CancelledAt));
  Result.AddPair('attempts', TJSONNumber.Create(ADocument.Attempts));
  Result.AddPair('last_attempt_at', Nullable(ADocument.LastAttemptAt));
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
  Event.AddPair('protocol', Nullable(AEvent.Protocol));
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
  Result.AddPair('status_reason', Nullable(AItem.StatusReason));
  Result.AddPair('protocol', Nullable(AItem.Protocol));
  Result.AddPair('created_at', AItem.CreatedAt);
end;

function OptionalText(const ABody: TJSONObject; const AName: string): string;
var Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then Exit('');
  if not (Value is TJSONString) then raise EResourceValidation.Create('invalid_field:' + AName);
  Result := Trim(Value.Value);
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

procedure TFiscalDocumentsController.RegisterRoutes;
begin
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

procedure TFiscalDocumentsController.EmitOrder(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Document: TFiscalDocument;
  Found: Boolean;
begin
  Context := TApiRequestContext.Current(Req);
  Document := TApiScope.Resolve<TEmitFiscalDocument>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Req.Params['order_id'], False,
    Context.RequestId, Context.RemoteIp, Found);
  if Found then WriteJson(Res, 200, DocumentJson(Document)) else WriteJson(Res, 201, DocumentJson(Document));
end;

procedure TFiscalDocumentsController.ListDocuments(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Documents: TArray<TFiscalDocument>;
  Document: TFiscalDocument;
  Data: TJSONArray;
  Limit: Integer;
begin
  Context := TApiRequestContext.Current(Req);
  if QueryValue(Req, 'limit') = '' then Limit := 50
  else if not TryStrToInt(QueryValue(Req, 'limit'), Limit) then raise EResourceValidation.Create('invalid_field:limit');
  Documents := TApiScope.Resolve<TListFiscalDocuments>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], QueryValue(Req, 'status'), Limit,
    Context.RequestId, Context.RemoteIp);
  Data := TJSONArray.Create;
  for Document in Documents do Data.AddElement(DocumentJson(Document));
  WriteJson(Res, 200, ListEnvelope(Data, 1, Length(Documents), Length(Documents)));
end;

procedure TFiscalDocumentsController.ReadDocument(Req: THorseRequest; Res: THorseResponse);
var Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteJson(Res, 200, DocumentJson(TApiScope.Resolve<TGetFiscalDocument>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['document_id'], False, Context.RequestId, Context.RemoteIp)));
end;

procedure TFiscalDocumentsController.ReadXml(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Document: TFiscalDocument;
begin
  Context := TApiRequestContext.Current(Req);
  Document := TApiScope.Resolve<TGetFiscalDocument>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Req.Params['document_id'], True,
    Context.RequestId, Context.RemoteIp);
  if Document.Xml = '' then raise ERecordNotFound.Create('not_found');
  Res.Send(Document.Xml).ContentType('application/xml; charset=utf-8').Status(200);
end;

procedure TFiscalDocumentsController.RetransmitDocument(Req: THorseRequest; Res: THorseResponse);
var Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteJson(Res, 200, DocumentJson(TApiScope.Resolve<TRetransmitFiscalDocument>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['document_id'], Context.RequestId, Context.RemoteIp)));
end;

procedure TFiscalDocumentsController.RetransmitPending(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Summary: TRetransmitSummary;
  Data: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Summary := TApiScope.Resolve<TRetransmitPendingDocuments>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Context.RequestId,
    Context.RemoteIp);
  Data := TJSONObject.Create;
  Data.AddPair('processed', TJSONNumber.Create(Summary.Processed));
  Data.AddPair('authorized', TJSONNumber.Create(Summary.Authorized));
  Data.AddPair('contingency', TJSONNumber.Create(Summary.Contingency));
  Data.AddPair('pending', TJSONNumber.Create(Summary.Pending));
  Data.AddPair('rejected', TJSONNumber.Create(Summary.Rejected));
  WriteJson(Res, 200, Data);
end;

procedure TFiscalDocumentsController.ConsultDocument(Req: THorseRequest; Res: THorseResponse);
var Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteJson(Res, 200, EventJson(TApiScope.Resolve<TConsultFiscalDocument>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['document_id'], Context.RequestId, Context.RemoteIp)));
end;

procedure TFiscalDocumentsController.CancelDocument(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Reason: string;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['reason']);
    Reason := OptionalText(Body, 'reason');
  finally
    Body.Free;
  end;
  WriteJson(Res, 200, EventJson(TApiScope.Resolve<TCancelFiscalDocument>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['document_id'], Reason, Context.RequestId, Context.RemoteIp)));
end;

procedure TFiscalDocumentsController.PrintDocument(Req: THorseRequest; Res: THorseResponse);
var Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteJson(Res, 201, DocumentJson(TApiScope.Resolve<TPrintFiscalDanfe>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['document_id'], Context.RequestId, Context.RemoteIp)));
end;

procedure TFiscalDocumentsController.SaveLogo(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Data, MediaType: string;
  C: Char;
begin
  Context := TApiRequestContext.Current(Req);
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
  TApiScope.Resolve<TSaveFiscalLogo>(Req).Execute(BearerToken(Req), Req.Params['company_id'], MediaType,
    TNetEncoding.Base64.DecodeStringToBytes(Data), Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

procedure TFiscalDocumentsController.DeleteLogo(Req: THorseRequest; Res: THorseResponse);
var Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  TApiScope.Resolve<TDeleteFiscalLogo>(Req).Execute(BearerToken(Req), Req.Params['company_id'], Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

procedure WriteImage(const ARes: THorseResponse; const AMediaType: string; const AContent: TBytes);
begin
  ARes.AddHeader('X-Content-Type-Options', 'nosniff');
  ARes.ContentType(AMediaType);
  ARes.Status(200).Send(AContent);
end;

procedure TFiscalDocumentsController.CompanyLogo(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  MediaType: string;
  Content: TBytes;
begin
  Context := TApiRequestContext.Current(Req);
  Content := TApiScope.Resolve<TGetCompanyLogo>(Req).Execute(BearerToken(Req), Req.Params['company_id'], Context.RequestId,
    Context.RemoteIp, MediaType);
  WriteImage(Res, MediaType, Content);
end;

procedure TFiscalDocumentsController.EstablishmentLogo(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  MediaType: string;
  Content: TBytes;
begin
  Context := TApiRequestContext.Current(Req);
  Content := TApiScope.Resolve<TGetEstablishmentLogo>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Context.RequestId,
    Context.RemoteIp, MediaType);
  WriteImage(Res, MediaType, Content);
end;

procedure TFiscalDocumentsController.ListInvalidations(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Items: TArray<TFiscalInvalidation>;
  Item: TFiscalInvalidation;
  Data: TJSONArray;
begin
  Context := TApiRequestContext.Current(Req);
  Items := TApiScope.Resolve<TListFiscalInvalidations>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Context.RequestId,
    Context.RemoteIp);
  Data := TJSONArray.Create;
  for Item in Items do Data.AddElement(InvalidationJson(Item));
  WriteJson(Res, 200, ListEnvelope(Data, 1, Length(Items), Length(Items)));
end;

procedure TFiscalDocumentsController.CreateInvalidation(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Series, First, Last: Int64;
  Reason: string;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['series', 'first_number', 'last_number', 'reason']);
    Series := IntOf(Body, 'series', 1, False);
    First := IntOf(Body, 'first_number', 0, True);
    Last := IntOf(Body, 'last_number', First, False);
    Reason := OptionalText(Body, 'reason');
  finally
    Body.Free;
  end;
  WriteJson(Res, 201, InvalidationJson(TApiScope.Resolve<TInvalidateFiscalNumbers>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Integer(Series), Integer(First), Integer(Last), Reason, Context.RequestId, Context.RemoteIp)));
end;

end.
