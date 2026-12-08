unit RhemAliceFood.Infrastructure.Core.ScopedTable;

// SQL comum dos cadastros com escopo. Tabela e colunas vêm só de constantes dos repositórios;
// valores sempre por parâmetro; toda consulta filtra company_id (e establishment_id). Sem commit.

interface

uses
  FireDAC.Comp.Client, RhemAliceFood.Domain.Core.Listing;

type
  TScopedTable = record
    Name, Columns, SearchColumns, DefaultOrder, NumericColumns: string;
    ByEstablishment: Boolean;
  end;

  TScopedRepository = class(TInterfacedObject)
  private
    FConnection: TFDConnection;
    function Where(const ATable: TScopedTable; const AQuery: TListQuery): string;
    procedure BindList(const ATarget: TFDQuery; const ATable: TScopedTable; const ACompanyId,
      AEstablishmentId: string; const AQuery: TListQuery);
  protected
    function NewQuery(const ASql: string): TFDQuery;
    procedure BindScope(const ATarget: TFDQuery; const ATable: TScopedTable; const ACompanyId,
      AEstablishmentId: string);
    // Consultas abertas; o chamador libera.
    function OpenRow(const ATable: TScopedTable; const ACompanyId, AEstablishmentId, AId: string): TFDQuery;
    function OpenPage(const ATable: TScopedTable; const ACompanyId, AEstablishmentId: string;
      const AQuery: TListQuery; out ATotal: Int64): TFDQuery;
    function NewInsert(const ATable: TScopedTable; const AFields: string): TFDQuery;
    function NewUpdate(const ATable: TScopedTable; const AFields: string): TFDQuery;
    // Traduz unicidade e chave estrangeira.
    procedure Execute(const AQuery: TFDQuery);
    function DeleteRow(const ATable: TScopedTable; const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function StateOf(const ATable: string; const AByEstablishment: Boolean; const ACompanyId,
      AEstablishmentId, AId: string): TReferenceState;
  public
    constructor Create(const AConnection: TFDConnection);
  end;

// Texto vazio é gravado como NULL.
procedure BindText(const AQuery: TFDQuery; const AName, AValue: string);
procedure BindNumber(const AQuery: TFDQuery; const AName: string; const AValue: Int64);
// Número opcional: zero é gravado como NULL.
procedure BindOptionalNumber(const AQuery: TFDQuery; const AName: string; const AValue: Int64);
// "position" é palavra reservada no Firebird.
function Column(const AName: string): string;

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Data.DB, FireDAC.Stan.Param,
  FireDAC.Stan.Error, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Infrastructure.Core.Database;

function Column(const AName: string): string;
begin
  if SameText(AName, 'position') then
    Result := '"POSITION"'
  else
    Result := AName;
end;

function Quoted(const AClause: string): string;
begin
  Result := TRegEx.Replace(AClause, '\bposition\b', '"POSITION"', [roIgnoreCase]);
end;

procedure BindText(const AQuery: TFDQuery; const AName, AValue: string);
var
  Param: TFDParam;
begin
  Param := AQuery.ParamByName(AName);
  Param.DataType := ftWideString;
  if AValue = '' then
    Param.Clear
  else
    Param.AsWideString := AValue;
end;

procedure BindNumber(const AQuery: TFDQuery; const AName: string; const AValue: Int64);
var
  Param: TFDParam;
begin
  Param := AQuery.ParamByName(AName);
  Param.DataType := ftLargeint;
  Param.AsLargeInt := AValue;
end;

procedure BindOptionalNumber(const AQuery: TFDQuery; const AName: string; const AValue: Int64);
var
  Param: TFDParam;
begin
  Param := AQuery.ParamByName(AName);
  Param.DataType := ftLargeint;
  if AValue = 0 then
    Param.Clear
  else
    Param.AsLargeInt := AValue;
end;

function ScopeWhere(const AByEstablishment: Boolean): string;
begin
  Result := 'company_id=:scope_company';
  if AByEstablishment then
    Result := Result + ' AND establishment_id=:scope_establishment';
end;

constructor TScopedRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TScopedRepository.NewQuery(const ASql: string): TFDQuery;
begin
  if not FConnection.InTransaction then
    raise EInvalidOpException.Create('records_require_transaction');
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
end;

procedure TScopedRepository.BindScope(const ATarget: TFDQuery; const ATable: TScopedTable; const ACompanyId,
  AEstablishmentId: string);
begin
  ATarget.ParamByName('scope_company').AsString := ACompanyId;
  if ATable.ByEstablishment then
    ATarget.ParamByName('scope_establishment').AsString := AEstablishmentId;
end;

function Selection(const ATable: TScopedTable): string;
begin
  Result := 'id,company_id,';
  if ATable.ByEstablishment then
    Result := Result + 'establishment_id,';
  Result := Result + Quoted(ATable.Columns) + ',active,version,created_at,updated_at';
end;

function TScopedRepository.OpenRow(const ATable: TScopedTable; const ACompanyId, AEstablishmentId,
  AId: string): TFDQuery;
begin
  Result := NewQuery('SELECT ' + Selection(ATable) + ' FROM ' + ATable.Name + ' WHERE id=:id AND ' +
    ScopeWhere(ATable.ByEstablishment));
  try
    Result.ParamByName('id').AsString := AId;
    BindScope(Result, ATable, ACompanyId, AEstablishmentId);
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

// Busca literal (POSITION), sem curingas nem SQL do cliente. Vários campos: basta um conter.
function TScopedRepository.Where(const ATable: TScopedTable; const AQuery: TListQuery): string;
var
  Name, Search: string;
  I: Integer;
begin
  Result := ' FROM ' + ATable.Name + ' WHERE ' + ScopeWhere(ATable.ByEstablishment) +
    ' AND (CAST(:active AS INTEGER)=-1 OR active=:active)';
  if ATable.SearchColumns <> '' then
  begin
    Search := '';
    for Name in ATable.SearchColumns.Split([',']) do
    begin
      if Search <> '' then
        Search := Search + ' OR ';
      Search := Search + 'POSITION(LOWER(CAST(:q AS VARCHAR(200))) IN LOWER(COALESCE(' + Column(Name) +
        ','''')))>0';
    end;
    Result := Result + ' AND (CAST(:q AS VARCHAR(200))='''' OR ' + Search + ')';
  end;
  // Os nomes dos filtros são conferidos pela API contra a lista do recurso.
  for I := 0 to High(AQuery.Filters) do
  begin
    if not MatchStr(AQuery.Filters[I].Name, ATable.Columns.Split([','])) then
      raise EDomainValidation.Create('invalid_filter');
    Result := Result + ' AND ' + Column(AQuery.Filters[I].Name) + '=:f' + IntToStr(I);
  end;
end;

procedure TScopedRepository.BindList(const ATarget: TFDQuery; const ATable: TScopedTable; const ACompanyId,
  AEstablishmentId: string; const AQuery: TListQuery);
var
  I: Integer;
begin
  BindScope(ATarget, ATable, ACompanyId, AEstablishmentId);
  ATarget.ParamByName('active').AsInteger := AQuery.Active;
  if ATable.SearchColumns <> '' then
    ATarget.ParamByName('q').AsWideString := AQuery.Search;
  for I := 0 to High(AQuery.Filters) do
    BindText(ATarget, 'f' + IntToStr(I), AQuery.Filters[I].Value);
end;

function TScopedRepository.OpenPage(const ATable: TScopedTable; const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery; out ATotal: Int64): TFDQuery;
var
  Filter, Order: string;
  Count: TFDQuery;
begin
  Filter := Where(ATable, AQuery);
  Count := NewQuery('SELECT count(*) AS total' + Filter);
  try
    BindList(Count, ATable, ACompanyId, AEstablishmentId, AQuery);
    Count.Open;
    ATotal := Count.FieldByName('total').AsLargeInt;
  finally
    Count.Free;
  end;
  Order := Quoted(ATable.DefaultOrder);
  if AQuery.SortField <> '' then
  begin
    if (AQuery.SortField <> 'active') and not MatchStr(AQuery.SortField, ATable.Columns.Split([','])) then
      raise EDomainValidation.Create('invalid_sort');
    Order := Column(AQuery.SortField);
    // Texto sem distinção de maiúsculas.
    if (AQuery.SortField <> 'active') and
      not MatchStr(AQuery.SortField, ATable.NumericColumns.Split([','])) then
      Order := 'LOWER(' + Order + ')';
    if AQuery.SortDescending then
      Order := Order + ' DESC';
    Order := Order + ', ' + Quoted(ATable.DefaultOrder);
  end;
  Result := NewQuery('SELECT ' + Selection(ATable) + Filter + ' ORDER BY ' + Order +
    ', id OFFSET :offset ROWS FETCH NEXT :size ROWS ONLY');
  try
    BindList(Result, ATable, ACompanyId, AEstablishmentId, AQuery);
    Result.ParamByName('size').AsInteger := AQuery.PageSize;
    Result.ParamByName('offset').AsLargeInt := Int64(AQuery.Page - 1) * AQuery.PageSize;
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

// Parâmetros com o mesmo nome das colunas.
function TScopedRepository.NewInsert(const ATable: TScopedTable; const AFields: string): TFDQuery;
var
  Names, Values, Name: string;
begin
  Names := 'id,company_id';
  Values := ':id,:scope_company';
  if ATable.ByEstablishment then
  begin
    Names := Names + ',establishment_id';
    Values := Values + ',:scope_establishment';
  end;
  for Name in AFields.Split([',']) do
  begin
    Names := Names + ',' + Column(Name);
    Values := Values + ',:' + Name;
  end;
  Result := NewQuery('INSERT INTO ' + ATable.Name + '(' + Names + ',active,version) VALUES (' + Values +
    ',:active,1)');
end;

function TScopedRepository.NewUpdate(const ATable: TScopedTable; const AFields: string): TFDQuery;
var
  Assignments, Name: string;
begin
  Assignments := '';
  for Name in AFields.Split([',']) do
    Assignments := Assignments + Column(Name) + '=:' + Name + ',';
  Result := NewQuery('UPDATE ' + ATable.Name + ' SET ' + Assignments +
    'active=:active,version=version+1,updated_at=utc_now() WHERE id=:id AND version=:expected AND ' +
    ScopeWhere(ATable.ByEstablishment));
end;

procedure TScopedRepository.Execute(const AQuery: TFDQuery);
begin
  try
    AQuery.ExecSQL;
  except
    on E: EFDDBEngineException do
    begin
      if Pos('price_overlap', E.Message) > 0 then
        raise ERecordDuplicate.Create('price_overlap');
      if IsDuplicateKey(E) then
        raise ERecordDuplicate.Create('duplicate_record');
      if E.Kind = ekFKViolated then
        raise EDomainValidation.Create('invalid_reference');
      raise;
    end;
  end;
end;

function TScopedRepository.DeleteRow(const ATable: TScopedTable; const ACompanyId, AEstablishmentId,
  AId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('DELETE FROM ' + ATable.Name + ' WHERE id=:id AND ' + ScopeWhere(ATable.ByEstablishment));
  try
    Q.ParamByName('id').AsString := AId;
    BindScope(Q, ATable, ACompanyId, AEstablishmentId);
    try
      Q.ExecSQL;
    except
      on E: EFDDBEngineException do
      begin
        // Dependência de negócio ou histórico: nunca cascata.
        if E.Kind = ekFKViolated then
          raise ERecordInUse.Create('record_in_use');
        raise;
      end;
    end;
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TScopedRepository.StateOf(const ATable: string; const AByEstablishment: Boolean; const ACompanyId,
  AEstablishmentId, AId: string): TReferenceState;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT active FROM ' + ATable + ' WHERE id=:id AND ' + ScopeWhere(AByEstablishment));
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('scope_company').AsString := ACompanyId;
    if AByEstablishment then
      Q.ParamByName('scope_establishment').AsString := AEstablishmentId;
    Q.Open;
    if Q.Eof then
      Result := rfMissing
    else if Q.FieldByName('active').AsInteger = 1 then
      Result := rfActive
    else
      Result := rfInactive;
  finally
    Q.Free;
  end;
end;

end.
