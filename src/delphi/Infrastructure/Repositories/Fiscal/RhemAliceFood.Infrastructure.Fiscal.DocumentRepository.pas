unit RhemAliceFood.Infrastructure.Fiscal.DocumentRepository;

// Persistência da NFC-e (Fase 8) em SQL parametrizado (Firebird): documentos, eventos,
// inutilizações, reserva do número e tributação resolvida dos itens.

interface

uses
  System.SysUtils, FireDAC.Comp.Client, RhemAliceFood.Application.Fiscal.DocumentPorts;

type
  TFiscalDocumentRepository = class(TInterfacedObject, IFiscalDocumentRepository)
  private
    FConnection: TFDConnection;
    function NewQuery(const ASql: string): TFDQuery;
    function ReadDocument(const AQuery: TFDQuery; const AWithXml: Boolean): TFiscalDocument;
  public
    constructor Create(const AConnection: TFDConnection);
    function FindByOrder(const AEstablishmentId, AOrderId: string; out ADocument: TFiscalDocument): Boolean;
    function Find(const AEstablishmentId, AId: string; const AWithXml: Boolean; out ADocument: TFiscalDocument): Boolean;
    function Lock(const AEstablishmentId, AId: string): Boolean;
    function List(const AEstablishmentId, AStatus: string; const ALimit: Integer): TArray<TFiscalDocument>;
    function ReserveNumber(const AEstablishmentId: string; out ASeries, ANumber: Integer): Boolean;
    function ItemTaxes(const ACompanyId, AOrderId: string): TArray<TItemTax>;
    procedure Insert(const ADocument: TFiscalDocument);
    procedure Save(const ADocument: TFiscalDocument);
    procedure InsertEvent(const AEstablishmentId, ADocumentId, AKind: string; const ACode: Integer;
      const AReason, AProtocol, AUserId: string);
    function NumbersInUse(const AEstablishmentId: string; const ASeries, AFirst, ALast, AEnvironment: Integer): Integer;
    procedure InsertInvalidation(const ACompanyId, AEstablishmentId: string; const AInvalidation: TFiscalInvalidation;
      const AUserId: string);
    function Invalidations(const AEstablishmentId: string): TArray<TFiscalInvalidation>;
    procedure SaveLogo(const ACompanyId, AMediaType: string; const AContent: TBytes; const AUserId: string);
    function ReadLogo(const ACompanyId: string; out AMediaType: string; out AContent: TBytes): Boolean;
    procedure DeleteLogo(const ACompanyId: string);
  end;

implementation

uses
  System.Variants, System.StrUtils, Data.DB, FireDAC.Stan.Param;

const
  DocumentColumns = 'SELECT d.id, d.company_id, d.establishment_id, d.order_id, o.order_number, d.model, d.series, ' +
    'd.doc_number, d.environment, d.emission_type, d.status, d.access_key, d.issued_at, d.authorized_at, d.protocol, ' +
    'd.status_code, d.status_reason, d.total_cents, d.customer_document, d.cancel_protocol, d.cancel_reason, ' +
    'd.cancelled_at, d.attempts, d.version, d.created_at, d.qr_code, d.consult_url, d.contingency_at, ' +
    'd.contingency_reason, d.last_attempt_at';
  DocumentFrom = ' FROM fiscal_documents d LEFT JOIN orders o ON o.id = d.order_id ';

function Nullable(const AText: string): Variant;
begin
  if AText = '' then Result := Null else Result := AText;
end;

constructor TFiscalDocumentRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TFiscalDocumentRepository.NewQuery(const ASql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
end;

function TFiscalDocumentRepository.ReadDocument(const AQuery: TFDQuery; const AWithXml: Boolean): TFiscalDocument;
begin
  Result := Default(TFiscalDocument);
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.OrderId := AQuery.FieldByName('order_id').AsString;
  Result.OrderNumber := AQuery.FieldByName('order_number').AsInteger;
  Result.Model := AQuery.FieldByName('model').AsInteger;
  Result.Series := AQuery.FieldByName('series').AsInteger;
  Result.Number := AQuery.FieldByName('doc_number').AsInteger;
  Result.Environment := AQuery.FieldByName('environment').AsInteger;
  Result.EmissionType := AQuery.FieldByName('emission_type').AsInteger;
  Result.Status := AQuery.FieldByName('status').AsString;
  Result.AccessKey := AQuery.FieldByName('access_key').AsString;
  Result.IssuedAt := AQuery.FieldByName('issued_at').AsString;
  Result.AuthorizedAt := AQuery.FieldByName('authorized_at').AsString;
  Result.Protocol := AQuery.FieldByName('protocol').AsString;
  Result.StatusCode := AQuery.FieldByName('status_code').AsInteger;
  Result.StatusReason := AQuery.FieldByName('status_reason').AsString;
  Result.TotalCents := AQuery.FieldByName('total_cents').AsLargeInt;
  Result.CustomerDocument := AQuery.FieldByName('customer_document').AsString;
  Result.CancelProtocol := AQuery.FieldByName('cancel_protocol').AsString;
  Result.CancelReason := AQuery.FieldByName('cancel_reason').AsString;
  Result.CancelledAt := AQuery.FieldByName('cancelled_at').AsString;
  Result.Attempts := AQuery.FieldByName('attempts').AsInteger;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.QrCode := AQuery.FieldByName('qr_code').AsString;
  Result.ConsultUrl := AQuery.FieldByName('consult_url').AsString;
  Result.ContingencyAt := AQuery.FieldByName('contingency_at').AsString;
  Result.ContingencyReason := AQuery.FieldByName('contingency_reason').AsString;
  Result.LastAttemptAt := AQuery.FieldByName('last_attempt_at').AsString;
  if AWithXml then
    Result.Xml := AQuery.FieldByName('xml').AsWideString;
end;

function TFiscalDocumentRepository.FindByOrder(const AEstablishmentId, AOrderId: string;
  out ADocument: TFiscalDocument): Boolean;
var Q: TFDQuery;
begin
  // Denegada ou cancelada: o número já foi consumido, mas o pedido pode ganhar outra nota.
  Q := NewQuery(DocumentColumns + DocumentFrom + 'WHERE d.establishment_id = :e AND d.order_id = :o ' +
    'AND d.status NOT IN (''denied'', ''cancelled'') ORDER BY d.created_at DESC, d.id');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('o').AsString := AOrderId;
    Q.Open;
    Result := not Q.Eof;
    if Result then ADocument := ReadDocument(Q, False) else ADocument := Default(TFiscalDocument);
  finally
    Q.Free;
  end;
end;

function TFiscalDocumentRepository.Find(const AEstablishmentId, AId: string; const AWithXml: Boolean;
  out ADocument: TFiscalDocument): Boolean;
var Q: TFDQuery; Sql: string;
begin
  Sql := DocumentColumns;
  if AWithXml then Sql := Sql + ', d.xml';
  Q := NewQuery(Sql + DocumentFrom + 'WHERE d.id = :id AND d.establishment_id = :e');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
    if Result then ADocument := ReadDocument(Q, AWithXml) else ADocument := Default(TFiscalDocument);
  finally
    Q.Free;
  end;
end;

function TFiscalDocumentRepository.Lock(const AEstablishmentId, AId: string): Boolean;
var Q: TFDQuery;
begin
  Q := NewQuery('SELECT id FROM fiscal_documents WHERE id = :id AND establishment_id = :e WITH LOCK');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

function TFiscalDocumentRepository.List(const AEstablishmentId, AStatus: string;
  const ALimit: Integer): TArray<TFiscalDocument>;
var Q: TFDQuery; Sql: string;
begin
  Result := nil;
  Sql := DocumentColumns + DocumentFrom + 'WHERE d.establishment_id = :e';
  if AStatus = 'open' then
    Sql := Sql + ' AND d.status IN (''pending'',''contingency'') ORDER BY d.created_at, d.id'
  else
  begin
    if AStatus <> '' then Sql := Sql + ' AND d.status = :status';
    Sql := Sql + ' ORDER BY d.created_at DESC, d.id';
  end;
  Q := NewQuery(Sql + ' FETCH FIRST ' + IntToStr(ALimit) + ' ROWS ONLY');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    if (AStatus <> '') and (AStatus <> 'open') then Q.ParamByName('status').AsString := AStatus;
    Q.Open;
    while not Q.Eof do
    begin
      Result := Result + [ReadDocument(Q, False)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TFiscalDocumentRepository.ReserveNumber(const AEstablishmentId: string; out ASeries,
  ANumber: Integer): Boolean;
var Q: TFDQuery;
begin
  // UPDATE trava a linha da filial: duas emissões simultâneas nunca pegam o mesmo número.
  Q := NewQuery('UPDATE establishment_fiscal SET nfce_next_number = nfce_next_number + 1, ' +
    'version = version + 1, updated_at = utc_now() WHERE establishment_id = :e ' +
    'RETURNING nfce_series, nfce_next_number');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      ASeries := Q.FieldByName('nfce_series').AsInteger;
      ANumber := Q.FieldByName('nfce_next_number').AsInteger - 1;
    end;
  finally
    Q.Free;
  end;
end;

function TFiscalDocumentRepository.ItemTaxes(const ACompanyId, AOrderId: string): TArray<TItemTax>;
var
  Q: TFDQuery;
  Tax: TItemTax;
begin
  Result := nil;
  // Precedência: dado do produto (product_fiscal) → perfil do produto → perfil padrão da empresa.
  // Subitem sem produto próprio usa o produto do item principal.
  Q := NewQuery('SELECT i.id, ' +
    'COALESCE(pf.ncm, tp.ncm, dp.ncm) AS ncm, COALESCE(pf.cest, tp.cest, dp.cest) AS cest, ' +
    'COALESCE(pf.cfop, tp.cfop, dp.cfop) AS cfop, COALESCE(pf.origin, tp.origin, dp.origin) AS origin, ' +
    'COALESCE(pf.icms_cst, tp.icms_cst, dp.icms_cst) AS icms_cst, ' +
    'COALESCE(tp.icms_rate_bps, dp.icms_rate_bps, 0) AS icms_rate_bps, ' +
    'COALESCE(pf.pis_cst, tp.pis_cst, dp.pis_cst) AS pis_cst, COALESCE(tp.pis_rate_bps, dp.pis_rate_bps, 0) AS pis_rate_bps, ' +
    'COALESCE(pf.cofins_cst, tp.cofins_cst, dp.cofins_cst) AS cofins_cst, ' +
    'COALESCE(tp.cofins_rate_bps, dp.cofins_rate_bps, 0) AS cofins_rate_bps ' +
    'FROM order_items i LEFT JOIN order_items parent ON parent.id = i.parent_item_id ' +
    'LEFT JOIN product_fiscal pf ON pf.company_id = :c AND pf.active = 1 ' +
    'AND pf.product_id = COALESCE(i.product_id, parent.product_id) ' +
    'LEFT JOIN tax_profiles tp ON tp.id = pf.tax_profile_id AND tp.active = 1 ' +
    'LEFT JOIN tax_profiles dp ON dp.company_id = :c AND dp.is_default = 1 AND dp.active = 1 ' +
    'WHERE i.order_id = :o ORDER BY i.line_number');
  try
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('o').AsString := AOrderId;
    Q.Open;
    while not Q.Eof do
    begin
      Tax.ItemId := Q.FieldByName('id').AsString;
      Tax.Ncm := Trim(Q.FieldByName('ncm').AsString);
      Tax.Cest := Trim(Q.FieldByName('cest').AsString);
      Tax.Cfop := Trim(Q.FieldByName('cfop').AsString);
      Tax.Origin := Trim(Q.FieldByName('origin').AsString);
      Tax.IcmsCst := Trim(Q.FieldByName('icms_cst').AsString);
      Tax.IcmsRateBps := Q.FieldByName('icms_rate_bps').AsInteger;
      Tax.PisCst := Trim(Q.FieldByName('pis_cst').AsString);
      Tax.PisRateBps := Q.FieldByName('pis_rate_bps').AsInteger;
      Tax.CofinsCst := Trim(Q.FieldByName('cofins_cst').AsString);
      Tax.CofinsRateBps := Q.FieldByName('cofins_rate_bps').AsInteger;
      Result := Result + [Tax];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TFiscalDocumentRepository.Insert(const ADocument: TFiscalDocument);
var Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO fiscal_documents (id, company_id, establishment_id, order_id, model, series, ' +
    'doc_number, environment, emission_type, status, issued_at, total_cents, customer_document, attempts, version) ' +
    'VALUES (:id, :company, :establishment, :order_id, :model, :series, :doc_number, :environment, :emission_type, ' +
    ':status, :issued_at, :total, :customer_document, 0, 1)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := ADocument.Id;
    Q.ParamByName('company').AsString := ADocument.CompanyId;
    Q.ParamByName('establishment').AsString := ADocument.EstablishmentId;
    Q.ParamByName('order_id').AsString := ADocument.OrderId;
    Q.ParamByName('model').Value := ADocument.Model;
    Q.ParamByName('series').Value := ADocument.Series;
    Q.ParamByName('doc_number').Value := ADocument.Number;
    Q.ParamByName('environment').Value := ADocument.Environment;
    Q.ParamByName('emission_type').Value := ADocument.EmissionType;
    Q.ParamByName('status').AsString := ADocument.Status;
    Q.ParamByName('issued_at').AsString := ADocument.IssuedAt;
    Q.ParamByName('total').AsLargeInt := ADocument.TotalCents;
    Q.ParamByName('customer_document').Value := Nullable(ADocument.CustomerDocument);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TFiscalDocumentRepository.Save(const ADocument: TFiscalDocument);
var Q: TFDQuery;
begin
  Q := NewQuery('UPDATE fiscal_documents SET emission_type = :emission_type, status = :status, ' +
    'access_key = :access_key, issued_at = :issued_at, authorized_at = :authorized_at, protocol = :protocol, ' +
    'status_code = :status_code, status_reason = :status_reason, cancel_protocol = :cancel_protocol, ' +
    'cancel_reason = :cancel_reason, cancelled_at = :cancelled_at, attempts = :attempts, ' +
    'qr_code = :qr_code, consult_url = :consult_url, contingency_at = :contingency_at, ' +
    'contingency_reason = :contingency_reason, last_attempt_at = :last_attempt_at, ' +
    IfThen(ADocument.Xml <> '', 'xml = :xml, ', '') + 'version = version + 1, updated_at = utc_now() WHERE id = :id');
  try
    if ADocument.Xml <> '' then Q.ParamByName('xml').DataType := ftWideMemo;
    Q.Prepare;
    Q.ParamByName('id').AsString := ADocument.Id;
    Q.ParamByName('emission_type').Value := ADocument.EmissionType;
    Q.ParamByName('status').AsString := ADocument.Status;
    Q.ParamByName('access_key').Value := Nullable(ADocument.AccessKey);
    Q.ParamByName('issued_at').AsString := ADocument.IssuedAt;
    Q.ParamByName('authorized_at').Value := Nullable(ADocument.AuthorizedAt);
    Q.ParamByName('protocol').Value := Nullable(ADocument.Protocol);
    if ADocument.StatusCode > 0 then Q.ParamByName('status_code').Value := ADocument.StatusCode
    else Q.ParamByName('status_code').Value := Null;
    Q.ParamByName('status_reason').Value := Nullable(ADocument.StatusReason);
    Q.ParamByName('cancel_protocol').Value := Nullable(ADocument.CancelProtocol);
    Q.ParamByName('cancel_reason').Value := Nullable(ADocument.CancelReason);
    Q.ParamByName('cancelled_at').Value := Nullable(ADocument.CancelledAt);
    Q.ParamByName('attempts').Value := ADocument.Attempts;
    Q.ParamByName('qr_code').Value := Nullable(Copy(ADocument.QrCode, 1, 1000));
    Q.ParamByName('consult_url').Value := Nullable(Copy(ADocument.ConsultUrl, 1, 255));
    Q.ParamByName('contingency_at').Value := Nullable(ADocument.ContingencyAt);
    Q.ParamByName('contingency_reason').Value := Nullable(ADocument.ContingencyReason);
    Q.ParamByName('last_attempt_at').Value := Nullable(ADocument.LastAttemptAt);
    // XML vazio no registro = não mexe (a listagem não carrega o XML).
    if ADocument.Xml <> '' then
      Q.ParamByName('xml').AsWideMemo := ADocument.Xml;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TFiscalDocumentRepository.InsertEvent(const AEstablishmentId, ADocumentId, AKind: string;
  const ACode: Integer; const AReason, AProtocol, AUserId: string);
var Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO fiscal_events (id, establishment_id, document_id, kind, status_code, status_reason, ' +
    'protocol, created_by) VALUES (:id, :e, :d, :kind, :code, :reason, :protocol, :user_id)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('d').AsString := ADocumentId;
    Q.ParamByName('kind').AsString := Copy(AKind, 1, 20);
    if ACode > 0 then Q.ParamByName('code').Value := ACode else Q.ParamByName('code').Value := Null;
    Q.ParamByName('reason').Value := Nullable(Copy(AReason, 1, 255));
    Q.ParamByName('protocol').Value := Nullable(Copy(AProtocol, 1, 20));
    Q.ParamByName('user_id').Value := Nullable(AUserId);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TFiscalDocumentRepository.NumbersInUse(const AEstablishmentId: string; const ASeries, AFirst, ALast,
  AEnvironment: Integer): Integer;
begin
  Result := FConnection.ExecSQLScalar('SELECT COUNT(*) FROM fiscal_documents WHERE establishment_id = :e ' +
    'AND series = :s AND environment = :env AND doc_number BETWEEN :a AND :b AND status <> ''rejected''',
    [AEstablishmentId, ASeries, AEnvironment, AFirst, ALast]);
end;

procedure TFiscalDocumentRepository.InsertInvalidation(const ACompanyId, AEstablishmentId: string;
  const AInvalidation: TFiscalInvalidation; const AUserId: string);
var Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO fiscal_invalidations (id, company_id, establishment_id, model, series, first_number, ' +
    'last_number, environment, reason, status, status_code, status_reason, protocol, created_by) VALUES ' +
    '(:id, :c, :e, 65, :series, :first, :last, :environment, :reason, :status, :code, :status_reason, :protocol, ' +
    ':user_id)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := AInvalidation.Id;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('series').Value := AInvalidation.Series;
    Q.ParamByName('first').Value := AInvalidation.FirstNumber;
    Q.ParamByName('last').Value := AInvalidation.LastNumber;
    Q.ParamByName('environment').Value := AInvalidation.Environment;
    Q.ParamByName('reason').AsString := AInvalidation.Reason;
    Q.ParamByName('status').AsString := AInvalidation.Status;
    if AInvalidation.StatusCode > 0 then Q.ParamByName('code').Value := AInvalidation.StatusCode
    else Q.ParamByName('code').Value := Null;
    Q.ParamByName('status_reason').Value := Nullable(AInvalidation.StatusReason);
    Q.ParamByName('protocol').Value := Nullable(Copy(AInvalidation.Protocol, 1, 20));
    Q.ParamByName('user_id').AsString := AUserId;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TFiscalDocumentRepository.SaveLogo(const ACompanyId, AMediaType: string; const AContent: TBytes;
  const AUserId: string);
var Q: TFDQuery;
begin
  Q := NewQuery('UPDATE OR INSERT INTO company_logos (company_id, media_type, content, updated_by, updated_at) ' +
    'VALUES (:c, :media_type, :content, :user_id, utc_now()) MATCHING (company_id)');
  try
    Q.ParamByName('content').DataType := ftBlob;
    Q.Prepare;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('media_type').AsString := AMediaType;
    Q.ParamByName('content').SetBlobRawData(Length(AContent), PByte(AContent));
    Q.ParamByName('user_id').AsString := AUserId;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TFiscalDocumentRepository.ReadLogo(const ACompanyId: string; out AMediaType: string;
  out AContent: TBytes): Boolean;
var Q: TFDQuery;
begin
  AContent := nil;
  AMediaType := '';
  Q := NewQuery('SELECT media_type, content FROM company_logos WHERE company_id = :c');
  try
    Q.ParamByName('c').AsString := ACompanyId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      AMediaType := Q.FieldByName('media_type').AsString;
      AContent := Q.FieldByName('content').AsBytes;
    end;
  finally
    Q.Free;
  end;
end;

procedure TFiscalDocumentRepository.DeleteLogo(const ACompanyId: string);
begin
  FConnection.ExecSQL('DELETE FROM company_logos WHERE company_id = :c', [ACompanyId]);
end;

function TFiscalDocumentRepository.Invalidations(const AEstablishmentId: string): TArray<TFiscalInvalidation>;
var Q: TFDQuery; Item: TFiscalInvalidation;
begin
  Result := nil;
  Q := NewQuery('SELECT id, series, first_number, last_number, environment, reason, status, status_code, ' +
    'status_reason, protocol, created_at FROM fiscal_invalidations WHERE establishment_id = :e ' +
    'ORDER BY created_at DESC, id FETCH FIRST 200 ROWS ONLY');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    while not Q.Eof do
    begin
      Item.Id := Q.FieldByName('id').AsString;
      Item.Series := Q.FieldByName('series').AsInteger;
      Item.FirstNumber := Q.FieldByName('first_number').AsInteger;
      Item.LastNumber := Q.FieldByName('last_number').AsInteger;
      Item.Environment := Q.FieldByName('environment').AsInteger;
      Item.Reason := Q.FieldByName('reason').AsString;
      Item.Status := Q.FieldByName('status').AsString;
      Item.StatusCode := Q.FieldByName('status_code').AsInteger;
      Item.StatusReason := Q.FieldByName('status_reason').AsString;
      Item.Protocol := Q.FieldByName('protocol').AsString;
      Item.CreatedAt := Q.FieldByName('created_at').AsString;
      Result := Result + [Item];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

end.
