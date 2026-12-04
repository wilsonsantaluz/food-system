unit RhemAliceFood.Infrastructure.Repositories.Printing;

// Persistência da fila de impressão (Fase 6) em SQL parametrizado (Firebird). O texto do
// trabalho fica em BLOB de texto UTF-8; a impressora vem do cadastro atual do setor.

interface

uses
  System.SysUtils, FireDAC.Comp.Client, RhemAliceFood.Application.Services.Printing;

type
  TPrintRepository = class(TInterfacedObject, IPrintRepository)
  private
    FConnection: TFDConnection;
    function NewQuery(const ASql: string): TFDQuery;
    function ReadJob(const AQuery: TFDQuery): TPrintJob;
  public
    constructor Create(const AConnection: TFDConnection);
    function ActiveSectors(const AEstablishmentId: string): TArray<TProductionSector>;
    function ItemSectors(const AEstablishmentId, AOrderId: string): TArray<TItemSector>;
    function UserName(const AUserId: string): string;
    function CompanyName(const ACompanyId: string): string;
    procedure InsertJob(const AJob: TPrintJob);
    procedure PurgeTracking(const AEstablishmentId, ABefore: string);
    function FindJob(const AEstablishmentId, AId: string; out AJob: TPrintJob): Boolean;
    function LockJob(const AEstablishmentId, AId: string): Boolean;
    function ListJobs(const AEstablishmentId, AStatus, AOrderId: string; const ALimit: Integer): TArray<TPrintJob>;
    procedure SaveResult(const AId, AStatus, AError, AUserId, AAt: string);
  end;

implementation

uses
  System.Variants, System.Classes, Winapi.Windows, Data.DB, FireDAC.Stan.Param;

const
  JobColumns = 'SELECT j.id, j.company_id, j.establishment_id, j.order_id, o.order_number, j.kind, j.origin, ' +
    'j.status, j.reprint, j.reprint_of, j.production_sector_id, j.sector_name, s.printer_name, s.printer_host, ' +
    's.printer_port, j.paper_columns, j.content, j.attempts, j.last_error, j.created_by, j.created_at, ' +
    'j.printed_by, j.printed_at, j.fiscal_document_id, j.tracking_token_protected ' +
    'FROM print_jobs j JOIN orders o ON o.id = j.order_id ' +
    'LEFT JOIN production_sectors s ON s.id = j.production_sector_id ';

function Nullable(const AText: string): Variant;
begin
  if AText = '' then Result := Null else Result := AText;
end;

type
  TDataBlob = record
    cbData: DWORD;
    pbData: PByte;
  end;
  PDataBlob = ^TDataBlob;

function CryptProtectData(pDataIn: PDataBlob; szDataDescr: PWideChar; pOptionalEntropy: PDataBlob;
  pvReserved, pPromptStruct: Pointer; dwFlags: DWORD; pDataOut: PDataBlob): BOOL; stdcall;
  external 'crypt32.dll';
function CryptUnprotectData(pDataIn: PDataBlob; ppszDataDescr: PPWideChar; pOptionalEntropy: PDataBlob;
  pvReserved, pPromptStruct: Pointer; dwFlags: DWORD; pDataOut: PDataBlob): BOOL; stdcall;
  external 'crypt32.dll';

const
  CRYPTPROTECT_UI_FORBIDDEN = $1;
  CRYPTPROTECT_LOCAL_MACHINE = $4;
  TrackingEntropy: AnsiString = 'RhemAliceFood.PrintJobTracking.v1';

// DPAPI da máquina, sem chave fixa no código. O banco restaurado em outra máquina perde a
// capacidade de reimprimir comprovantes antigos; novos comprovantes voltam a funcionar.
function ProtectTrackingToken(const AText: string): TBytes;
var Input, Output, Extra: TDataBlob; Data: TBytes; Ok: BOOL;
begin
  Result := nil;
  if AText = '' then Exit;
  Data := TEncoding.UTF8.GetBytes(AText);
  Input.cbData := Length(Data); Input.pbData := @Data[0];
  Extra.cbData := Length(TrackingEntropy); Extra.pbData := PByte(PAnsiChar(TrackingEntropy));
  Output := Default(TDataBlob);
  Ok := CryptProtectData(@Input, nil, @Extra, nil, nil,
    CRYPTPROTECT_UI_FORBIDDEN or CRYPTPROTECT_LOCAL_MACHINE, @Output);
  if not Ok then Exit;
  try
    SetLength(Result, Output.cbData);
    if Output.cbData > 0 then Move(Output.pbData^, Result[0], Output.cbData);
  finally LocalFree(HLOCAL(Output.pbData)); end;
end;

function UnprotectTrackingToken(const AData: TBytes): string;
var Input, Output, Extra: TDataBlob; Data: TBytes; Ok: BOOL;
begin
  Result := '';
  if Length(AData) = 0 then Exit;
  Input.cbData := Length(AData); Input.pbData := @AData[0];
  Extra.cbData := Length(TrackingEntropy); Extra.pbData := PByte(PAnsiChar(TrackingEntropy));
  Output := Default(TDataBlob);
  Ok := CryptUnprotectData(@Input, nil, @Extra, nil, nil, CRYPTPROTECT_UI_FORBIDDEN, @Output);
  if not Ok then Exit;
  try
    SetLength(Data, Output.cbData);
    if Output.cbData > 0 then Move(Output.pbData^, Data[0], Output.cbData);
    Result := TEncoding.UTF8.GetString(Data);
  finally LocalFree(HLOCAL(Output.pbData)); end;
end;

constructor TPrintRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TPrintRepository.NewQuery(const ASql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
end;

function TPrintRepository.ReadJob(const AQuery: TFDQuery): TPrintJob;
begin
  Result := Default(TPrintJob);
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.OrderId := AQuery.FieldByName('order_id').AsString;
  Result.OrderNumber := AQuery.FieldByName('order_number').AsInteger;
  Result.Kind := AQuery.FieldByName('kind').AsString;
  Result.Origin := AQuery.FieldByName('origin').AsString;
  Result.Status := AQuery.FieldByName('status').AsString;
  Result.Reprint := AQuery.FieldByName('reprint').AsInteger = 1;
  Result.ReprintOf := AQuery.FieldByName('reprint_of').AsString;
  Result.SectorId := AQuery.FieldByName('production_sector_id').AsString;
  Result.SectorName := AQuery.FieldByName('sector_name').AsString;
  Result.PrinterName := AQuery.FieldByName('printer_name').AsString;
  Result.PrinterHost := AQuery.FieldByName('printer_host').AsString;
  Result.PrinterPort := AQuery.FieldByName('printer_port').AsInteger;
  Result.Columns := AQuery.FieldByName('paper_columns').AsInteger;
  Result.Content := AQuery.FieldByName('content').AsWideString;
  Result.Attempts := AQuery.FieldByName('attempts').AsInteger;
  Result.LastError := AQuery.FieldByName('last_error').AsString;
  Result.CreatedBy := AQuery.FieldByName('created_by').AsString;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.PrintedBy := AQuery.FieldByName('printed_by').AsString;
  Result.PrintedAt := AQuery.FieldByName('printed_at').AsString;
  Result.FiscalDocumentId := AQuery.FieldByName('fiscal_document_id').AsString;
  if not AQuery.FieldByName('tracking_token_protected').IsNull then
  try
    Result.TrackingToken := UnprotectTrackingToken(AQuery.FieldByName('tracking_token_protected').AsBytes);
    if Result.TrackingToken <> '' then
      Result.Content := Result.Content.Replace('{{TRACKING_TOKEN}}', Result.TrackingToken);
  except
    // Conteúdo restaurado de outra máquina: mantém o marcador e falha apenas na reimpressão.
    Result.TrackingToken := '';
  end;
end;

function TPrintRepository.ActiveSectors(const AEstablishmentId: string): TArray<TProductionSector>;
var
  Q: TFDQuery;
  Sector: TProductionSector;
begin
  Result := nil;
  Q := NewQuery('SELECT id, name, paper_columns FROM production_sectors WHERE establishment_id = :e ' +
    'AND active = 1 ORDER BY name');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    while not Q.Eof do
    begin
      Sector.Id := Q.FieldByName('id').AsString;
      Sector.Name := Q.FieldByName('name').AsString;
      Sector.Columns := Q.FieldByName('paper_columns').AsInteger;
      Result := Result + [Sector];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TPrintRepository.ItemSectors(const AEstablishmentId, AOrderId: string): TArray<TItemSector>;
var
  Q: TFDQuery;
  Entry: TItemSector;
begin
  Result := nil;
  Q := NewQuery('SELECT i.id, sc.production_sector_id FROM order_items i ' +
    'JOIN products p ON p.id = i.product_id ' +
    'JOIN sector_categories sc ON sc.category_id = p.category_id AND sc.establishment_id = :e AND sc.active = 1 ' +
    'JOIN production_sectors s ON s.id = sc.production_sector_id AND s.active = 1 ' +
    'WHERE i.order_id = :o AND i.kind = ''product''');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('o').AsString := AOrderId;
    Q.Open;
    while not Q.Eof do
    begin
      Entry.ItemId := Q.FieldByName('id').AsString;
      Entry.SectorId := Q.FieldByName('production_sector_id').AsString;
      Result := Result + [Entry];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TPrintRepository.UserName(const AUserId: string): string;
var Value: Variant;
begin
  Value := FConnection.ExecSQLScalar('SELECT display_name FROM users WHERE id = :id', [AUserId]);
  if VarIsNull(Value) or VarIsEmpty(Value) then Result := '' else Result := Value;
end;

function TPrintRepository.CompanyName(const ACompanyId: string): string;
var Value: Variant;
begin
  Value := FConnection.ExecSQLScalar('SELECT name FROM companies WHERE id = :id', [ACompanyId]);
  if VarIsNull(Value) or VarIsEmpty(Value) then Result := '' else Result := Value;
end;

procedure TPrintRepository.InsertJob(const AJob: TPrintJob);
var Q: TFDQuery; Protected: TBytes;
begin
  Q := NewQuery('INSERT INTO print_jobs (id, company_id, establishment_id, order_id, kind, origin, status, ' +
    'reprint, reprint_of, production_sector_id, sector_name, paper_columns, content, created_by, fiscal_document_id, ' +
    'terminal_id, tracking_token_protected) ' +
    'VALUES ' +
    '(:id, :company_id, :establishment_id, :order_id, :kind, :origin, ''pending'', :reprint, :reprint_of, ' +
    ':sector_id, :sector_name, :columns, :content, :created_by, :fiscal_document_id, :terminal_id, ' +
    ':tracking_protected)');
  try
    Q.ParamByName('content').DataType := ftWideMemo;
    Q.Prepare;
    Q.ParamByName('id').AsString := AJob.Id;
    Q.ParamByName('company_id').AsString := AJob.CompanyId;
    Q.ParamByName('establishment_id').AsString := AJob.EstablishmentId;
    Q.ParamByName('order_id').AsString := AJob.OrderId;
    Q.ParamByName('kind').AsString := AJob.Kind;
    Q.ParamByName('origin').AsString := AJob.Origin;
    Q.ParamByName('reprint').Value := Ord(AJob.Reprint);
    Q.ParamByName('reprint_of').Value := Nullable(AJob.ReprintOf);
    Q.ParamByName('sector_id').Value := Nullable(AJob.SectorId);
    Q.ParamByName('sector_name').Value := Nullable(AJob.SectorName);
    Q.ParamByName('columns').Value := AJob.Columns;
    Q.ParamByName('content').AsWideMemo := AJob.Content;
    Q.ParamByName('created_by').Value := Nullable(AJob.CreatedBy);
    Q.ParamByName('fiscal_document_id').Value := Nullable(AJob.FiscalDocumentId);
    Q.ParamByName('terminal_id').Value := Nullable(AJob.TerminalId);
    Q.ParamByName('tracking_protected').DataType := ftBlob;
    Protected := ProtectTrackingToken(AJob.TrackingToken);
    if Length(Protected) = 0 then Q.ParamByName('tracking_protected').Clear
    else Q.ParamByName('tracking_protected').SetBlobRawData(Length(Protected), PByte(Protected));
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TPrintRepository.PurgeTracking(const AEstablishmentId, ABefore: string);
begin
  // Retenção: comprovantes já impressos/falhos saem após 30 dias, salvo se forem origem de reimpressão.
  FConnection.ExecSQL('DELETE FROM print_jobs j WHERE j.establishment_id = :e AND j.kind = ''tracking'' ' +
    'AND j.status IN (''printed'',''failed'') AND j.created_at < :before ' +
    'AND NOT EXISTS (SELECT 1 FROM print_jobs r WHERE r.reprint_of = j.id)',
    [AEstablishmentId, ABefore]);
end;

function TPrintRepository.FindJob(const AEstablishmentId, AId: string; out AJob: TPrintJob): Boolean;
var Q: TFDQuery;
begin
  Q := NewQuery(JobColumns + 'WHERE j.id = :id AND j.establishment_id = :e');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
    if Result then AJob := ReadJob(Q) else AJob := Default(TPrintJob);
  finally
    Q.Free;
  end;
end;

function TPrintRepository.LockJob(const AEstablishmentId, AId: string): Boolean;
var Q: TFDQuery;
begin
  Q := NewQuery('SELECT id FROM print_jobs WHERE id = :id AND establishment_id = :e WITH LOCK');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

function TPrintRepository.ListJobs(const AEstablishmentId, AStatus, AOrderId: string;
  const ALimit: Integer): TArray<TPrintJob>;
var
  Q: TFDQuery;
  Sql: string;
begin
  Result := nil;
  Sql := JobColumns + 'WHERE j.establishment_id = :e';
  if AStatus = 'open' then Sql := Sql + ' AND j.status IN (''pending'',''failed'')'
  else if AStatus <> '' then Sql := Sql + ' AND j.status = :status';
  if AOrderId <> '' then Sql := Sql + ' AND j.order_id = :order_id';
  // Pendentes: os mais antigos primeiro (ordem de impressão). Demais: os mais novos primeiro.
  if (AStatus = 'pending') or (AStatus = 'open') then Sql := Sql + ' ORDER BY j.rowid' else Sql := Sql + ' ORDER BY j.rowid DESC';
  Q := NewQuery(Sql + ' FETCH FIRST ' + IntToStr(ALimit) + ' ROWS ONLY');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    if (AStatus <> '') and (AStatus <> 'open') then Q.ParamByName('status').AsString := AStatus;
    if AOrderId <> '' then Q.ParamByName('order_id').AsString := AOrderId;
    Q.Open;
    while not Q.Eof do
    begin
      Result := Result + [ReadJob(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TPrintRepository.SaveResult(const AId, AStatus, AError, AUserId, AAt: string);
var Q: TFDQuery;
begin
  if AStatus = 'printed' then
    Q := NewQuery('UPDATE print_jobs SET status = ''printed'', attempts = attempts + 1, last_error = NULL, ' +
      'printed_by = :user_id, printed_at = :at WHERE id = :id')
  else
    Q := NewQuery('UPDATE print_jobs SET status = ''failed'', attempts = attempts + 1, last_error = :error ' +
      'WHERE id = :id');
  try
    Q.ParamByName('id').AsString := AId;
    if AStatus = 'printed' then
    begin
      Q.ParamByName('user_id').AsString := AUserId;
      Q.ParamByName('at').AsString := AAt;
    end
    else
      Q.ParamByName('error').Value := Nullable(AError);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

end.
