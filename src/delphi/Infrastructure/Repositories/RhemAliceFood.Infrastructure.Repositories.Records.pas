unit RhemAliceFood.Infrastructure.Repositories.Records;

// Persistência FireDAC/SQLite dos cadastros descritos em RhemAliceFood.Domain.Rules.Resources.
// Nomes de tabela/coluna vêm SOMENTE das constantes do domínio; valores sempre por
// parâmetro. Toda consulta filtra por company_id (e establishment_id quando aplicável).

interface

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils, FireDAC.Comp.Client, RhemAliceFood.Domain.Rules.Resources, RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Application.Services.Records, RhemAliceFood.Infrastructure.Context.Database;

type
  TScopedAuthorizer = class(TInterfacedObject, IAuthorizer)
  private
    FConnection: TFDConnection;
    FIdle: Integer;
  public
    constructor Create(const AConnection: TFDConnection; const AIdleSeconds: Integer);
    function Demand(const AIdentity: TSessionIdentity; const APermission: string;
      const AScope: TRecordScope; const ABranchRead: Boolean;
      const ARequestId, AOrigin: string): TAccessContext;
  end;

  TRecordRepository = class(TInterfacedObject, IRecordRepository)
  private
    FConnection: TFDConnection;
    function NewQuery(const ASql: string): TFDQuery;
    function ScopeWhere(const ARule: TResourceRule; const AAlias: string = ''): string;
    procedure BindScope(const AQuery: TFDQuery; const ARule: TResourceRule; const AScope: TRecordScope);
    procedure BindValue(const AQuery: TFDQuery; const AParam: string; const AValue: TFieldValue);
    function SelectList(const ARule: TResourceRule): string;
    function ReadRow(const AQuery: TFDQuery; const ARule: TResourceRule): TRecordRow;
    procedure Execute(const AQuery: TFDQuery);
  public
    constructor Create(const AConnection: TFDConnection);
    function ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
    function CompanyExists(const ACompanyId: string): Boolean;
    function Find(const ARule: TResourceRule; const AScope: TRecordScope; const AId: string;
      out ARow: TRecordRow): Boolean;
    function List(const ARule: TResourceRule; const AScope: TRecordScope;
      const AQuery: TRecordQuery): TRecordPage;
    procedure CheckReferences(const ARule: TResourceRule; const AScope: TRecordScope;
      const AValues, APrevious: TResourceValues);
    procedure Insert(const ARule: TResourceRule; const ARow: TRecordRow);
    function Update(const ARule: TResourceRule; const ARow: TRecordRow;
      const AExpectedVersion: Integer): Boolean;
    function Delete(const ARule: TResourceRule; const AScope: TRecordScope; const AId: string): Boolean;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
    function MenuView(const AScope: TRecordScope; const AChannel, AAt: string): TArray<TMenuViewItem>;
    function CatalogSummary(const AScope: TRecordScope): TCatalogSummary;
    function ListImages(const AScope: TRecordScope; const AProductId: string): TArray<TProductImage>;
    function FindImage(const AScope: TRecordScope; const AId: string; out AImage: TProductImage): Boolean;
    procedure InsertImage(const AScope: TRecordScope; const AImage: TProductImage);
    procedure DeleteImage(const AScope: TRecordScope; const AId: string);
  end;

  // Arquivos em <diretório do banco>\images\<id>.bin. O nome vem só de IDs gerados
  // e validados no servidor (sem caminhos do cliente). Backup: copiar banco e pasta juntos.
  TFileImageStore = class(TInterfacedObject, IImageStore)
  private
    FDirectory: string;
    function PathOf(const AId: string): string;
  public
    constructor Create(const ADirectory: string);
    procedure Save(const AId: string; const ABytes: TBytes);
    function Load(const AId: string): TBytes;
    procedure Delete(const AId: string);
    class function ForDatabase(const AConfig: TDatabaseConfig): TFileImageStore; static;
  end;


const
  // Sessão viva verificada novamente dentro da transação da operação.
  LiveSessionSql = 'EXISTS(SELECT 1 FROM sessions s JOIN users u ON u.id=s.user_id ' +
    'WHERE u.id=:actor AND u.active=1 AND s.token_hash=:token_hash AND s.revoked_at IS NULL ' +
    'AND s.expires_at>:now AND s.last_used_at<=:now AND CAST(:now AS BIGINT)-s.last_used_at<CAST(:idle AS INTEGER))';
  // Vínculo de instalação vale para tudo; vínculo de empresa vale para a empresa e
  // suas filiais ativas; vínculo de filial vale para a filial e, se ABranchRead,
  // para leitura dos cadastros compartilhados da empresa. Perfis inativos não valem.
  GrantSql = 'EXISTS(SELECT 1 FROM role_bindings b JOIN roles r ON r.id=b.role_id AND r.active=1 ' +
    'JOIN role_permissions rp ON rp.role_id=r.id AND rp.permission_code=:permission ' +
    'WHERE b.user_id=:actor AND (b.scope_kind=''installation'' OR (' +
    'CAST(:company AS VARCHAR(36))<>'''' AND b.company_id=:company AND ' +
    'EXISTS(SELECT 1 FROM companies c WHERE c.id=:company AND c.active=1) AND ' +
    '(CAST(:establishment AS VARCHAR(36))='''' OR EXISTS(SELECT 1 FROM establishments e WHERE e.id=:establishment ' +
    'AND e.company_id=:company AND e.active=1)) AND (b.scope_kind=''company'' OR ' +
    '(b.scope_kind=''establishment'' AND EXISTS(SELECT 1 FROM establishments be WHERE ' +
    'be.id=b.establishment_id AND be.active=1) AND ((CAST(:establishment AS VARCHAR(36))<>'''' AND ' +
    'b.establishment_id=:establishment) OR (CAST(:establishment AS VARCHAR(36))='''' AND :branch_read=1)))))))';

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  System.RegularExpressions,
  System.IOUtils, Data.DB, FireDAC.Stan.Param, FireDAC.Stan.Error,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Domain.Exceptions,
  RhemAliceFood.Infrastructure.Repositories.Identity;

function NowIso: string;
begin
  Result := 'utc_now()';
end;

// "position" é palavra reservada no Firebird: colunas do motor saem entre aspas maiúsculas.
function Col(const AName: string): string;
begin
  if SameText(AName, 'position') then
    Result := '"POSITION"'
  else
    Result := AName;
end;

function QuoteReserved(const AClause: string): string;
begin
  Result := TRegEx.Replace(AClause, '\bposition\b', '"POSITION"', [roIgnoreCase]);
end;

{ TScopedAuthorizer }

constructor TScopedAuthorizer.Create(const AConnection: TFDConnection; const AIdleSeconds: Integer);
begin
  inherited Create;
  FConnection := AConnection; FIdle := AIdleSeconds;
end;

function TScopedAuthorizer.Demand(const AIdentity: TSessionIdentity; const APermission: string;
  const AScope: TRecordScope; const ABranchRead: Boolean; const ARequestId, AOrigin: string): TAccessContext;
var Q: TFDQuery; Alive, Allowed: Boolean; Clock: IClock;
begin
  if not FConnection.InTransaction then raise EInvalidOpException.Create('authorization_requires_transaction');
  Clock := TSystemClock.Create;
  Result.Identity := AIdentity; Result.Permission := APermission; Result.Scope := AScope;
  Result.RequestId := ARequestId; Result.Origin := AOrigin; Result.At := Clock.UnixSeconds;
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.SQL.Text := 'SELECT CASE WHEN ' + LiveSessionSql + ' THEN 1 ELSE 0 END AS alive, ' +
      'CASE WHEN ' + GrantSql + ' THEN 1 ELSE 0 END AS allowed FROM RDB$DATABASE';
    Q.ParamByName('actor').AsString := AIdentity.UserId;
    Q.ParamByName('token_hash').AsString := AIdentity.TokenHash;
    Q.ParamByName('now').AsLargeInt := Result.At;
    Q.ParamByName('idle').AsInteger := FIdle;
    Q.ParamByName('permission').AsString := APermission;
    Q.ParamByName('company').AsString := AScope.CompanyId;
    Q.ParamByName('establishment').AsString := AScope.EstablishmentId;
    Q.ParamByName('branch_read').AsInteger := Ord(ABranchRead);
    Q.Open;
    Alive := Q.FieldByName('alive').AsInteger = 1;
    Allowed := Q.FieldByName('allowed').AsInteger = 1;
  finally Q.Free; end;
  if Alive and Allowed then Exit;
  FConnection.ExecSQL('INSERT INTO audit_events(actor_id,action,outcome,request_id,origin,occurred_at,resource_id) ' +
    'VALUES (NULLIF(CAST(:actor AS VARCHAR(36)),''''),:action,''denied'',:request,:origin,:now,' +
    'NULLIF(CAST(:resource AS VARCHAR(400)),''''))',
    [AIdentity.UserId, 'authorization.' + APermission, ARequestId, AOrigin, Result.At,
     AScope.EstablishmentId + AScope.CompanyId]);
  if not Alive then raise ESessionDenied.Create('invalid_session');
  raise EAccessForbidden.Create('permission_denied');
end;

{ TRecordRepository }

constructor TRecordRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TRecordRepository.NewQuery(const ASql: string): TFDQuery;
begin
  if not FConnection.InTransaction then raise EInvalidOpException.Create('records_require_transaction');
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
end;

function TRecordRepository.ScopeWhere(const ARule: TResourceRule; const AAlias: string): string;
begin
  Result := AAlias + 'company_id=:scope_company';
  if ARule.Scope = rsEstablishment then
    Result := Result + ' AND ' + AAlias + 'establishment_id=:scope_establishment';
end;

procedure TRecordRepository.BindScope(const AQuery: TFDQuery; const ARule: TResourceRule;
  const AScope: TRecordScope);
begin
  AQuery.ParamByName('scope_company').AsString := AScope.CompanyId;
  if ARule.Scope = rsEstablishment then
    AQuery.ParamByName('scope_establishment').AsString := AScope.EstablishmentId;
end;

procedure TRecordRepository.BindValue(const AQuery: TFDQuery; const AParam: string; const AValue: TFieldValue);
var P: TFDParam;
begin
  P := AQuery.ParamByName(AParam);
  if AValue.Kind in [fkInteger, fkMoney, fkBoolean] then
  begin
    P.DataType := ftLargeint;
    if AValue.IsNull then P.Clear else P.AsLargeInt := AValue.Number;
  end
  else
  begin
    P.DataType := ftWideString;
    if AValue.IsNull then P.Clear else P.AsWideString := AValue.Text;
  end;
end;

function TRecordRepository.SelectList(const ARule: TResourceRule): string;
var Field: TFieldRule;
begin
  Result := 'id,company_id,';
  if ARule.Scope = rsEstablishment then Result := Result + 'establishment_id,'
  else Result := Result + ''''' AS establishment_id,';
  for Field in ARule.Fields do Result := Result + Col(Field.Name) + ',';
  Result := Result + 'active,version,created_at,updated_at';
end;

function TRecordRepository.ReadRow(const AQuery: TFDQuery; const ARule: TResourceRule): TRecordRow;
var I: Integer; Field: TField;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.Scope.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.Scope.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  SetLength(Result.Values, Length(ARule.Fields));
  for I := 0 to High(ARule.Fields) do
  begin
    Field := AQuery.FieldByName(ARule.Fields[I].Name);
    Result.Values[I].Name := ARule.Fields[I].Name;
    Result.Values[I].Kind := ARule.Fields[I].Kind;
    Result.Values[I].IsNull := Field.IsNull;
    if not Field.IsNull then
      if ARule.Fields[I].Kind in [fkInteger, fkMoney, fkBoolean] then Result.Values[I].Number := Field.AsLargeInt
      else Result.Values[I].Text := Field.AsString;
  end;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure TRecordRepository.Execute(const AQuery: TFDQuery);
begin
  try
    AQuery.ExecSQL;
  except
    on E: EFDDBEngineException do
    begin
      if Pos('price_overlap', E.Message) > 0 then raise ERecordDuplicate.Create('price_overlap');
      if IsDuplicateKey(E) then raise ERecordDuplicate.Create('duplicate_record');
      case E.Kind of
        ekFKViolated: raise EResourceValidation.Create('invalid_reference');
      end;
      raise;
    end;
  end;
end;

function TRecordRepository.ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
var Q: TFDQuery;
begin
  Q := NewQuery('SELECT company_id FROM establishments WHERE id=:id');
  try
    Q.ParamByName('id').AsString := AEstablishmentId; Q.Open;
    Result := not Q.Eof;
    if Result then ACompanyId := Q.FieldByName('company_id').AsString;
  finally Q.Free; end;
end;

function TRecordRepository.CompanyExists(const ACompanyId: string): Boolean;
var Q: TFDQuery;
begin
  Q := NewQuery('SELECT 1 FROM companies WHERE id=:id');
  try Q.ParamByName('id').AsString := ACompanyId; Q.Open; Result := not Q.Eof;
  finally Q.Free; end;
end;

function TRecordRepository.Find(const ARule: TResourceRule; const AScope: TRecordScope;
  const AId: string; out ARow: TRecordRow): Boolean;
var Q: TFDQuery;
begin
  Q := NewQuery('SELECT ' + SelectList(ARule) + ' FROM ' + ARule.Table +
    ' WHERE id=:id AND ' + ScopeWhere(ARule));
  try
    Q.ParamByName('id').AsString := AId; BindScope(Q, ARule, AScope); Q.Open;
    Result := not Q.Eof;
    if Result then ARow := ReadRow(Q, ARule);
  finally Q.Free; end;
end;

function TRecordRepository.List(const ARule: TResourceRule; const AScope: TRecordScope;
  const AQuery: TRecordQuery): TRecordPage;
var Q: TFDQuery; Where, Order, Search, Name: string; I, Count: Integer;
  procedure BindAll;
  var J: Integer;
  begin
    BindScope(Q, ARule, AScope);
    Q.ParamByName('active').AsInteger := AQuery.Active;
    if ARule.SearchField <> '' then Q.ParamByName('q').AsWideString := AQuery.Search;
    for J := 0 to High(AQuery.Filters) do BindValue(Q, 'f' + IntToStr(J), AQuery.Filters[J]);
  end;
begin
  Where := ' FROM ' + ARule.Table + ' WHERE ' + ScopeWhere(ARule) +
    ' AND (CAST(:active AS INTEGER)=-1 OR active=:active)';
  // Busca literal (POSITION), sem curingas nem SQL do cliente. Vários campos: basta um conter.
  if ARule.SearchField <> '' then
  begin
    Search := '';
    for Name in ARule.SearchField.Split([',']) do
    begin
      if Search <> '' then Search := Search + ' OR ';
      Search := Search + 'POSITION(LOWER(CAST(:q AS VARCHAR(200))) IN LOWER(COALESCE(' + Col(Name) + ','''')))>0';
    end;
    Where := Where + ' AND (CAST(:q AS VARCHAR(200))='''' OR ' + Search + ')';
  end;
  for I := 0 to High(AQuery.Filters) do
  begin
    if (ARule.FieldIndex(AQuery.Filters[I].Name) < 0) or
      not ARule.Fields[ARule.FieldIndex(AQuery.Filters[I].Name)].Filter then
      raise EResourceValidation.Create('invalid_filter');
    Where := Where + ' AND ' + Col(AQuery.Filters[I].Name) + '=:f' + IntToStr(I);
  end;
  Q := NewQuery('SELECT count(*) AS total' + Where);
  try BindAll; Q.Open; Result.Total := Q.FieldByName('total').AsLargeInt;
  finally Q.Free; end;
  Result.Page := AQuery.Page; Result.PageSize := AQuery.PageSize;
  // Ordenação pedida pelo cliente: somente nomes de campo da regra (nunca texto livre do cliente).
  Order := QuoteReserved(ARule.OrderBy);
  if AQuery.SortField <> '' then
  begin
    if (AQuery.SortField <> 'active') and (ARule.FieldIndex(AQuery.SortField) < 0) then
      raise EResourceValidation.Create('invalid_sort');
    // Sem distinção de maiúsculas em texto (como o COLLATE NOCASE anterior).
    Order := Col(AQuery.SortField);
    if (AQuery.SortField <> 'active') and
      not (ARule.Fields[ARule.FieldIndex(AQuery.SortField)].Kind in [fkInteger, fkMoney, fkBoolean]) then
      Order := 'LOWER(' + Order + ')';
    if AQuery.SortDescending then Order := Order + ' DESC';
    Order := Order + ', ' + QuoteReserved(ARule.OrderBy);
  end;
  Q := NewQuery('SELECT ' + SelectList(ARule) + Where + ' ORDER BY ' + Order +
    ', id OFFSET :offset ROWS FETCH NEXT :size ROWS ONLY');
  try
    BindAll;
    Q.ParamByName('size').AsInteger := AQuery.PageSize;
    Q.ParamByName('offset').AsLargeInt := Int64(AQuery.Page - 1) * AQuery.PageSize;
    Q.Open;
    SetLength(Result.Items, AQuery.PageSize); Count := 0;
    while not Q.Eof do
    begin
      Result.Items[Count] := ReadRow(Q, ARule); Inc(Count); Q.Next;
    end;
    SetLength(Result.Items, Count);
  finally Q.Free; end;
end;

procedure TRecordRepository.CheckReferences(const ARule: TResourceRule; const AScope: TRecordScope;
  const AValues, APrevious: TResourceValues);
var
  I: Integer; Target: TResourceRule; Q: TFDQuery; Changed: Boolean;
begin
  for I := 0 to High(ARule.Fields) do
  begin
    if (ARule.Fields[I].Kind <> fkReference) or AValues[I].IsNull then Continue;
    // Referência mantida em uma alteração não precisa estar ativa (permite inativar o pai).
    Changed := (Length(APrevious) = 0) or (APrevious[I].Text <> AValues[I].Text);
    Target := TResourceCatalog.ByRoute(ARule.Fields[I].Reference);
    Q := NewQuery('SELECT active FROM ' + Target.Table + ' WHERE id=:id AND ' + ScopeWhere(Target));
    try
      Q.ParamByName('id').AsString := AValues[I].Text;
      BindScope(Q, Target, AScope);
      Q.Open;
      if Q.Eof then raise EResourceValidation.Create('invalid_reference:' + ARule.Fields[I].Name);
      if Changed and (Q.FieldByName('active').AsInteger <> 1) then
        raise EResourceValidation.Create('inactive_reference:' + ARule.Fields[I].Name);
    finally Q.Free; end;
  end;
end;

procedure TRecordRepository.Insert(const ARule: TResourceRule; const ARow: TRecordRow);
var Q: TFDQuery; Names, Values: string; I: Integer;
begin
  Names := 'id,company_id'; Values := ':id,:scope_company';
  if ARule.Scope = rsEstablishment then
  begin
    Names := Names + ',establishment_id'; Values := Values + ',:scope_establishment';
  end;
  for I := 0 to High(ARule.Fields) do
  begin
    Names := Names + ',' + Col(ARule.Fields[I].Name); Values := Values + ',:v' + IntToStr(I);
  end;
  Q := NewQuery('INSERT INTO ' + ARule.Table + '(' + Names + ',active,version) VALUES (' +
    Values + ',:active,1)');
  try
    Q.ParamByName('id').AsString := ARow.Id;
    BindScope(Q, ARule, ARow.Scope);
    for I := 0 to High(ARule.Fields) do BindValue(Q, 'v' + IntToStr(I), ARow.Values[I]);
    Q.ParamByName('active').AsInteger := Ord(ARow.Active);
    Execute(Q);
  finally Q.Free; end;
end;

function TRecordRepository.Update(const ARule: TResourceRule; const ARow: TRecordRow;
  const AExpectedVersion: Integer): Boolean;
var Q: TFDQuery; SetClause: string; I: Integer;
begin
  SetClause := '';
  for I := 0 to High(ARule.Fields) do
    SetClause := SetClause + Col(ARule.Fields[I].Name) + '=:v' + IntToStr(I) + ',';
  Q := NewQuery('UPDATE ' + ARule.Table + ' SET ' + SetClause +
    'active=:active,version=version+1,updated_at=' + NowIso +
    ' WHERE id=:id AND version=:expected AND ' + ScopeWhere(ARule));
  try
    for I := 0 to High(ARule.Fields) do BindValue(Q, 'v' + IntToStr(I), ARow.Values[I]);
    Q.ParamByName('active').AsInteger := Ord(ARow.Active);
    Q.ParamByName('id').AsString := ARow.Id;
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    BindScope(Q, ARule, ARow.Scope);
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally Q.Free; end;
end;

function TRecordRepository.Delete(const ARule: TResourceRule; const AScope: TRecordScope;
  const AId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('DELETE FROM ' + ARule.Table + ' WHERE id=:id AND ' + ScopeWhere(ARule));
  try
    Q.ParamByName('id').AsString := AId;
    BindScope(Q, ARule, AScope);
    try
      Q.ExecSQL;
    except
      on E: EFDDBEngineException do
      begin
        // Dependência de negócio/histórico: 409, nunca cascata nem remoção de vínculos.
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

procedure TRecordRepository.Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
begin
  FConnection.ExecSQL('INSERT INTO audit_events(actor_id,company_id,establishment_id,action,outcome,' +
    'request_id,origin,occurred_at,resource_id) VALUES (:actor,:company,NULLIF(CAST(:establishment AS VARCHAR(36)),''''),' +
    ':action,''success'',:request,:origin,:now,:resource)',
    [AContext.Identity.UserId, AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, AAction,
     AContext.RequestId, AContext.Origin, AContext.At, AResourceId]);
end;

function TRecordRepository.MenuView(const AScope: TRecordScope; const AChannel, AAt: string): TArray<TMenuViewItem>;
var Q: TFDQuery; Count: Integer; Item: TMenuViewItem;
begin
  // Regra 3.3: um único preço ativo vigente por produto/filial/canal (garantido por
  // gatilho). Sem preço vigente o item aparece sem valor: não há preço padrão.
  // Disponibilidade: produto só some se houver registro ativo marcando indisponível.
  Q := NewQuery('SELECT m.id AS menu_id, m.name AS menu_name, p.id AS product_id, p.code, ' +
    'p.description, c.name AS category_name, u.code AS unit_code, mi."POSITION", ' +
    'pr.amount_cents, (SELECT i.id FROM product_images i WHERE i.product_id=p.id AND ' +
    'i.company_id=p.company_id ORDER BY i."POSITION", i.created_at, i.id FETCH FIRST 1 ROW ONLY) AS image_id ' +
    'FROM menus m JOIN menu_items mi ON mi.menu_id=m.id AND mi.establishment_id=m.establishment_id ' +
    'JOIN products p ON p.id=mi.product_id AND p.company_id=m.company_id ' +
    'JOIN categories c ON c.id=p.category_id AND c.company_id=p.company_id ' +
    'JOIN units u ON u.id=p.unit_id AND u.company_id=p.company_id ' +
    'LEFT JOIN prices pr ON pr.establishment_id=m.establishment_id AND pr.product_id=p.id ' +
    'AND pr.channel=m.channel AND pr.active=1 AND pr.valid_from<=:at AND ' +
    '(pr.valid_until IS NULL OR :at<pr.valid_until) ' +
    'WHERE m.establishment_id=:establishment AND m.company_id=:company AND m.channel=:channel ' +
    'AND m.active=1 AND mi.active=1 AND mi.available=1 AND p.active=1 AND c.active=1 ' +
    'AND NOT EXISTS(SELECT 1 FROM product_availability a WHERE a.establishment_id=m.establishment_id ' +
    'AND a.product_id=p.id AND a.active=1 AND a.available=0) ' +
    'ORDER BY m.name, m.id, mi."POSITION", p.description');
  try
    Q.ParamByName('at').AsString := AAt;
    Q.ParamByName('establishment').AsString := AScope.EstablishmentId;
    Q.ParamByName('company').AsString := AScope.CompanyId;
    Q.ParamByName('channel').AsString := AChannel;
    Q.Open; Count := 0; Result := nil;
    while not Q.Eof do
    begin
      Item.MenuId := Q.FieldByName('menu_id').AsString;
      Item.MenuName := Q.FieldByName('menu_name').AsString;
      Item.ProductId := Q.FieldByName('product_id').AsString;
      Item.Code := Q.FieldByName('code').AsString;
      Item.Description := Q.FieldByName('description').AsString;
      Item.CategoryName := Q.FieldByName('category_name').AsString;
      Item.UnitCode := Q.FieldByName('unit_code').AsString;
      Item.Position := Q.FieldByName('position').AsInteger;
      Item.HasPrice := not Q.FieldByName('amount_cents').IsNull;
      Item.AmountCents := Q.FieldByName('amount_cents').AsLargeInt;
      Item.ImageId := Q.FieldByName('image_id').AsString;
      SetLength(Result, Count + 1); Result[Count] := Item; Inc(Count);
      Q.Next;
    end;
  finally Q.Free; end;
end;

function TRecordRepository.CatalogSummary(const AScope: TRecordScope): TCatalogSummary;
var Q: TFDQuery; Count: Integer;
begin
  Q := NewQuery('SELECT (SELECT count(*) FROM categories WHERE company_id=:c) AS categories, ' +
    '(SELECT count(*) FROM units WHERE company_id=:c) AS units, ' +
    '(SELECT count(*) FROM products WHERE company_id=:c) AS products, ' +
    '(SELECT count(*) FROM products WHERE company_id=:c AND active=1) AS active_products FROM RDB$DATABASE');
  try
    Q.ParamByName('c').AsString := AScope.CompanyId; Q.Open;
    Result.Categories := Q.FieldByName('categories').AsInteger;
    Result.Units := Q.FieldByName('units').AsInteger;
    Result.Products := Q.FieldByName('products').AsInteger;
    Result.ActiveProducts := Q.FieldByName('active_products').AsInteger;
  finally Q.Free; end;
  Q := NewQuery('SELECT c.name, count(p.id) AS total FROM categories c LEFT JOIN products p ' +
    'ON p.category_id=c.id AND p.company_id=c.company_id AND p.active=1 ' +
    'WHERE c.company_id=:c AND c.active=1 GROUP BY c.id, c.name, c."POSITION" ORDER BY c."POSITION", c.name');
  try
    Q.ParamByName('c').AsString := AScope.CompanyId; Q.Open; Count := 0;
    Result.ProductsByCategory := nil;
    while not Q.Eof do
    begin
      SetLength(Result.ProductsByCategory, Count + 1);
      Result.ProductsByCategory[Count].CategoryName := Q.FieldByName('name').AsString;
      Result.ProductsByCategory[Count].Count := Q.FieldByName('total').AsInteger;
      Inc(Count); Q.Next;
    end;
  finally Q.Free; end;
end;

function ReadImage(const AQuery: TFDQuery): TProductImage;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.ProductId := AQuery.FieldByName('product_id').AsString;
  Result.MediaType := AQuery.FieldByName('media_type').AsString;
  Result.Sha256 := AQuery.FieldByName('sha256').AsString;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.ByteSize := AQuery.FieldByName('byte_size').AsInteger;
  Result.Width := AQuery.FieldByName('width').AsInteger;
  Result.Height := AQuery.FieldByName('height').AsInteger;
  Result.Position := AQuery.FieldByName('position').AsInteger;
end;

const ImageColumns = 'id,product_id,media_type,sha256,created_at,byte_size,width,height,"POSITION"';

function TRecordRepository.ListImages(const AScope: TRecordScope; const AProductId: string): TArray<TProductImage>;
var Q: TFDQuery; Count: Integer;
begin
  Q := NewQuery('SELECT ' + ImageColumns + ' FROM product_images WHERE company_id=:c AND product_id=:p ' +
    'ORDER BY "POSITION", created_at, id');
  try
    Q.ParamByName('c').AsString := AScope.CompanyId; Q.ParamByName('p').AsString := AProductId;
    Q.Open; Count := 0; Result := nil;
    while not Q.Eof do
    begin
      SetLength(Result, Count + 1); Result[Count] := ReadImage(Q); Inc(Count); Q.Next;
    end;
  finally Q.Free; end;
end;

function TRecordRepository.FindImage(const AScope: TRecordScope; const AId: string; out AImage: TProductImage): Boolean;
var Q: TFDQuery;
begin
  Q := NewQuery('SELECT ' + ImageColumns + ' FROM product_images WHERE company_id=:c AND id=:id');
  try
    Q.ParamByName('c').AsString := AScope.CompanyId; Q.ParamByName('id').AsString := AId; Q.Open;
    Result := not Q.Eof;
    if Result then AImage := ReadImage(Q);
  finally Q.Free; end;
end;

procedure TRecordRepository.InsertImage(const AScope: TRecordScope; const AImage: TProductImage);
var Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO product_images(id,company_id,product_id,media_type,byte_size,width,height,sha256,"POSITION") ' +
    'VALUES (:id,:c,:p,:media,:size,:w,:h,:sha,:pos)');
  try
    Q.ParamByName('id').AsString := AImage.Id; Q.ParamByName('c').AsString := AScope.CompanyId;
    Q.ParamByName('p').AsString := AImage.ProductId; Q.ParamByName('media').AsString := AImage.MediaType;
    Q.ParamByName('size').AsInteger := AImage.ByteSize; Q.ParamByName('w').AsInteger := AImage.Width;
    Q.ParamByName('h').AsInteger := AImage.Height; Q.ParamByName('sha').AsString := AImage.Sha256;
    Q.ParamByName('pos').AsInteger := AImage.Position;
    Execute(Q);
  finally Q.Free; end;
end;

procedure TRecordRepository.DeleteImage(const AScope: TRecordScope; const AId: string);
var Q: TFDQuery;
begin
  Q := NewQuery('DELETE FROM product_images WHERE company_id=:c AND id=:id');
  try
    Q.ParamByName('c').AsString := AScope.CompanyId; Q.ParamByName('id').AsString := AId;
    Execute(Q);
    if Q.RowsAffected <> 1 then raise ERecordNotFound.Create('not_found');
  finally Q.Free; end;
end;

{ TFileImageStore }

constructor TFileImageStore.Create(const ADirectory: string);
begin
  inherited Create;
  FDirectory := ADirectory;
end;

class function TFileImageStore.ForDatabase(const AConfig: TDatabaseConfig): TFileImageStore;
begin
  Result := TFileImageStore.Create(TPath.Combine(ExtractFileDir(AConfig.DatabasePath), 'images'));
end;

function TFileImageStore.PathOf(const AId: string): string;
begin
  if not IsCanonicalId(AId) then raise EArgumentException.Create('invalid_image_id');
  Result := TPath.Combine(FDirectory, AId + '.bin');
end;

procedure TFileImageStore.Save(const AId: string; const ABytes: TBytes);
var Target, Temporary: string;
begin
  Target := PathOf(AId);
  TDirectory.CreateDirectory(FDirectory);
  if TFile.Exists(Target) then raise EInvalidOpException.Create('image_already_exists');
  // Grava em arquivo temporário e renomeia: não fica imagem parcial com o nome final.
  Temporary := Target + '.tmp';
  TFile.WriteAllBytes(Temporary, ABytes);
  TFile.Move(Temporary, Target);
end;

function TFileImageStore.Load(const AId: string): TBytes;
begin
  Result := TFile.ReadAllBytes(PathOf(AId));
end;

procedure TFileImageStore.Delete(const AId: string);
begin
  try
    if TFile.Exists(PathOf(AId)) then TFile.Delete(PathOf(AId));
  except
    on E: Exception do
      // Arquivo órfão sem metadado: registrado no log do servidor para limpeza manual.
      WriteLn(ErrOutput, 'image_delete_failed ' + AId + ' ' + E.ClassName);
  end;
end;

end.
