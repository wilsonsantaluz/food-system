unit RhemAliceFood.Infrastructure.Organization;

interface

uses
  FireDAC.Comp.Client, RhemAliceFood.Domain.Organization,
  RhemAliceFood.Application.Organization, RhemAliceFood.Application.Security,
  RhemAliceFood.Infrastructure.Database;

type
  TOrganizationRepository = class(TInterfacedObject, IOrganizationRepository)
  private
    FConnection: TFDConnection;
    FIdle: Integer;
    function Query(const ASql: string; const AAccess: TOrganizationAccess): TFDQuery;
    function View(const AQuery: TFDQuery; const AKind: TOrganizationKind): TOrganizationView;
    procedure BindEntity(const AQuery: TFDQuery; const AEntity: TOrganizationEntity);
    procedure Execute(const AQuery: TFDQuery);
  public
    constructor Create(const AConnection: TFDConnection; const AIdleSeconds: Integer);
    function Authorize(const AIdentity: TSessionIdentity; const APermission,
      ARequestId, AOrigin: string): TOrganizationAccess;
    function Find(const AKind: TOrganizationKind; const AId: string;
      const AAccess: TOrganizationAccess; out AView: TOrganizationView): Boolean;
    function List(const AKind: TOrganizationKind; const AFilter: TOrganizationFilter;
      const AAccess: TOrganizationAccess): TOrganizationPage;
    procedure Insert(const AEntity: TOrganizationEntity; const AAccess: TOrganizationAccess);
    procedure Update(const AEntity: TOrganizationEntity; const AExpectedVersion: Integer;
      const AAccess: TOrganizationAccess);
    procedure AuditChange(const AEntity: TOrganizationEntity; const AAction: string;
      const AAccess: TOrganizationAccess);
  end;

  TOrganizationServiceFactory = class(TInterfacedObject, IOrganizationServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory);
    function CreateOrganizationService: TOrganizationService;
  end;

implementation

uses
  System.SysUtils, FireDAC.Stan.Param, FireDAC.Stan.Error,
  RhemAliceFood.Application.Persistence, RhemAliceFood.Infrastructure.Identity;

const
  LiveSession = 'EXISTS(SELECT 1 FROM sessions s JOIN users u ON u.id=s.user_id ' +
    'WHERE u.id=:actor AND u.active=1 AND s.token_hash=:token_hash AND s.revoked_at IS NULL ' +
    'AND s.expires_at>:now AND s.last_used_at<=:now AND :now-s.last_used_at<:idle)';
  Grant = 'EXISTS(SELECT 1 FROM role_bindings b JOIN roles r ON r.id=b.role_id ' +
    'JOIN role_permissions rp ON rp.role_id=r.id JOIN permissions p ON p.code=rp.permission_code ' +
    'WHERE b.user_id=:actor AND b.scope_kind=''installation'' AND r.scope_kind=''installation'' ' +
    'AND r.active=1 AND p.scope_kind=''installation'' AND p.code=:permission)';

function TableName(const AKind: TOrganizationKind): string;
begin
  case AKind of
    okEconomicGroup: Result := 'economic_groups';
    okCompany: Result := 'companies';
    okEstablishment: Result := 'establishments';
  else raise EArgumentOutOfRangeException.Create('invalid_kind'); end;
end;

function ParentColumn(const AKind: TOrganizationKind): string;
begin
  case AKind of
    okEconomicGroup: Result := '';
    okCompany: Result := 'economic_group_id';
    okEstablishment: Result := 'company_id';
  else raise EArgumentOutOfRangeException.Create('invalid_kind'); end;
end;

function Columns(const AKind: TOrganizationKind): string;
begin
  Result := 'e.id,e.name,e.active,e.version,e.created_at,e.updated_at,';
  if AKind = okEconomicGroup then Result := Result + ''''' AS parent_id,'
  else Result := Result + 'e.' + ParentColumn(AKind) + ' AS parent_id,';
  if AKind = okEstablishment then Result := Result + 'e.cnpj' else Result := Result + ''''' AS cnpj';
end;

constructor TOrganizationRepository.Create(const AConnection: TFDConnection; const AIdleSeconds: Integer);
begin inherited Create; FConnection := AConnection; FIdle := AIdleSeconds; end;

function TOrganizationRepository.Query(const ASql: string; const AAccess: TOrganizationAccess): TFDQuery;
begin
  if not FConnection.InTransaction then raise EInvalidOpException.Create('organization_requires_transaction');
  Result := TFDQuery.Create(nil);
  try
    Result.Connection := FConnection; Result.SQL.Text := ASql;
    if Result.Params.FindParam('actor') <> nil then Result.ParamByName('actor').AsString := AAccess.Identity.UserId;
    if Result.Params.FindParam('token_hash') <> nil then Result.ParamByName('token_hash').AsString := AAccess.Identity.TokenHash;
    if Result.Params.FindParam('now') <> nil then Result.ParamByName('now').AsLargeInt := AAccess.At;
    if Result.Params.FindParam('idle') <> nil then Result.ParamByName('idle').AsInteger := FIdle;
    if Result.Params.FindParam('permission') <> nil then Result.ParamByName('permission').AsString := AAccess.Permission;
  except Result.Free; raise; end;
end;

function TOrganizationRepository.Authorize(const AIdentity: TSessionIdentity;
  const APermission, ARequestId, AOrigin: string): TOrganizationAccess;
var Q: TFDQuery; Clock: IClock; IdentityRepository: IIdentityRepository; Alive, Allowed: Boolean;
begin
  Result.Identity := AIdentity; Result.Permission := APermission;
  Result.RequestId := ARequestId; Result.Origin := AOrigin;
  Clock := TSystemClock.Create; Result.At := Clock.UnixSeconds;
  Q := Query('SELECT CASE WHEN ' + LiveSession + ' THEN 1 ELSE 0 END AS alive, ' +
    'CASE WHEN ' + Grant + ' THEN 1 ELSE 0 END AS allowed', Result);
  try Q.Open; Alive := Q.FieldByName('alive').AsInteger = 1; Allowed := Q.FieldByName('allowed').AsInteger = 1;
  finally Q.Free; end;
  if not Alive or not Allowed then
  begin
    IdentityRepository := TIdentityRepository.Create(FConnection);
    if Alive then IdentityRepository.Audit('organization.access', 'denied', AIdentity.UserId, ARequestId, AOrigin, Result.At)
    else IdentityRepository.Audit('organization.access', 'denied', '', ARequestId, AOrigin, Result.At);
    if not Alive then raise ESessionDenied.Create('invalid_session');
    raise EOrganizationForbidden.Create('permission_denied');
  end;
end;

function TOrganizationRepository.View(const AQuery: TFDQuery; const AKind: TOrganizationKind): TOrganizationView;
begin
  Result.Entity := TOrganizationEntity.Restore(AKind, AQuery.FieldByName('id').AsString,
    AQuery.FieldByName('parent_id').AsString, AQuery.FieldByName('name').AsString,
    AQuery.FieldByName('cnpj').AsString, AQuery.FieldByName('active').AsInteger = 1,
    AQuery.FieldByName('version').AsInteger);
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

function TOrganizationRepository.Find(const AKind: TOrganizationKind; const AId: string;
  const AAccess: TOrganizationAccess; out AView: TOrganizationView): Boolean;
var Q: TFDQuery;
begin
  Q := Query('SELECT ' + Columns(AKind) + ' FROM ' + TableName(AKind) +
    ' e WHERE ' + LiveSession + ' AND ' + Grant + ' AND e.id=:id', AAccess);
  try
    Q.ParamByName('id').AsString := AId; Q.Open; Result := not Q.Eof;
    if Result then AView := View(Q, AKind);
  finally Q.Free; end;
end;

function TOrganizationRepository.List(const AKind: TOrganizationKind; const AFilter: TOrganizationFilter;
  const AAccess: TOrganizationAccess): TOrganizationPage;
var Q: TFDQuery; Where: string; Count: Integer;
  procedure BindFilter;
  begin
    Q.ParamByName('active').AsInteger := AFilter.Active;
    Q.ParamByName('q').AsString := AFilter.Query;
    if AKind <> okEconomicGroup then Q.ParamByName('parent').AsString := AFilter.ParentId;
  end;
begin
  Where := ' FROM ' + TableName(AKind) + ' e WHERE ' + LiveSession + ' AND ' + Grant +
    ' AND (:active=-1 OR e.active=:active) AND (:q='''' OR instr(e.name,:q)>0)';
  if AKind <> okEconomicGroup then Where := Where + ' AND (:parent='''' OR e.' + ParentColumn(AKind) + '=:parent)';
  Q := Query('SELECT count(*) AS total' + Where, AAccess);
  try BindFilter; Q.Open; Result.Total := Q.FieldByName('total').AsLargeInt; finally Q.Free; end;
  Result.Page := AFilter.Page; Result.PageSize := AFilter.PageSize;
  Q := Query('SELECT ' + Columns(AKind) + Where + ' ORDER BY e.id LIMIT :size OFFSET :offset', AAccess);
  try
    BindFilter; Q.ParamByName('size').AsInteger := AFilter.PageSize;
    Q.ParamByName('offset').AsLargeInt := Int64(AFilter.Page - 1) * AFilter.PageSize;
    Q.Open; Count := 0; SetLength(Result.Items, AFilter.PageSize);
    while not Q.Eof do begin Result.Items[Count] := View(Q, AKind); Inc(Count); Q.Next; end;
    SetLength(Result.Items, Count);
  finally Q.Free; end;
end;

procedure TOrganizationRepository.BindEntity(const AQuery: TFDQuery; const AEntity: TOrganizationEntity);
begin
  AQuery.ParamByName('id').AsString := AEntity.Id;
  AQuery.ParamByName('name').AsString := AEntity.Name;
  AQuery.ParamByName('active').AsInteger := Ord(AEntity.Active);
  AQuery.ParamByName('version').AsInteger := AEntity.Version;
  if AQuery.Params.FindParam('parent') <> nil then AQuery.ParamByName('parent').AsString := AEntity.ParentId;
  if AQuery.Params.FindParam('cnpj') <> nil then AQuery.ParamByName('cnpj').AsString := AEntity.Cnpj.Value;
end;

procedure TOrganizationRepository.Execute(const AQuery: TFDQuery);
begin
  try AQuery.ExecSQL;
  except
    on E: EFDDBEngineException do
    begin
      case E.Kind of
        ekUKViolated: raise EOrganizationDuplicate.Create('duplicate_record');
        ekFKViolated: raise EOrganizationValidation.Create('invalid_parent');
      end;
      raise;
    end;
  end;
end;

procedure TOrganizationRepository.Insert(const AEntity: TOrganizationEntity; const AAccess: TOrganizationAccess);
var Q: TFDQuery; Names, Values: string;
begin
  Names := 'id,name,active,version'; Values := ':id,:name,:active,:version';
  if AEntity.Kind <> okEconomicGroup then begin Names := Names + ',' + ParentColumn(AEntity.Kind); Values := Values + ',:parent'; end;
  if AEntity.Kind = okEstablishment then begin Names := Names + ',cnpj'; Values := Values + ',NULLIF(:cnpj,'''')'; end;
  Q := Query('INSERT INTO ' + TableName(AEntity.Kind) + '(' + Names + ') SELECT ' + Values +
    ' WHERE ' + LiveSession + ' AND ' + Grant, AAccess);
  try
    BindEntity(Q, AEntity); Execute(Q);
    if Q.RowsAffected <> 1 then raise EOrganizationForbidden.Create('permission_denied');
  finally Q.Free; end;
end;

procedure TOrganizationRepository.Update(const AEntity: TOrganizationEntity;
  const AExpectedVersion: Integer; const AAccess: TOrganizationAccess);
var Q: TFDQuery; SetClause: string;
begin
  SetClause := 'name=:name,active=:active,version=:version,updated_at=strftime(''%Y-%m-%dT%H:%M:%fZ'',''now'')';
  if AEntity.Kind = okEstablishment then SetClause := SetClause + ',cnpj=NULLIF(:cnpj,'''')';
  Q := Query('UPDATE ' + TableName(AEntity.Kind) + ' SET ' + SetClause +
    ' WHERE id=:id AND version=:expected AND ' + LiveSession + ' AND ' + Grant, AAccess);
  try
    BindEntity(Q, AEntity); Q.ParamByName('expected').AsInteger := AExpectedVersion; Execute(Q);
    if Q.RowsAffected <> 1 then raise EOrganizationConflict.Create('version_conflict');
  finally Q.Free; end;
end;

procedure TOrganizationRepository.AuditChange(const AEntity: TOrganizationEntity;
  const AAction: string; const AAccess: TOrganizationAccess);
var CompanyId, EstablishmentId: string;
begin
  CompanyId := ''; EstablishmentId := '';
  if AEntity.Kind = okCompany then CompanyId := AEntity.Id;
  if AEntity.Kind = okEstablishment then begin CompanyId := AEntity.ParentId; EstablishmentId := AEntity.Id; end;
  FConnection.ExecSQL('INSERT INTO audit_events(actor_id,company_id,establishment_id,action,outcome,request_id,origin,occurred_at,resource_id) ' +
    'VALUES (:actor,NULLIF(:company,''''),NULLIF(:establishment,''''),:action,''success'',:request,:origin,:now,:resource)',
    [AAccess.Identity.UserId, CompanyId, EstablishmentId, OrganizationPermission(AEntity.Kind, True) + '.' + AAction,
      AAccess.RequestId, AAccess.Origin, AAccess.At, AEntity.Id]);
end;

constructor TOrganizationServiceFactory.Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory);
begin inherited Create; FConfig := AConfig; FSecurity := ASecurity; end;

function TOrganizationServiceFactory.CreateOrganizationService: TOrganizationService;
var Security: TSecurityService; Database: TSqliteUnitOfWork; Work: IUnitOfWork; Policy: TSessionPolicy;
begin
  Security := FSecurity.CreateService;
  try
    Database := TSqliteUnitOfWork.Create(FConfig); Work := Database;
    Policy := TSessionPolicy.FromEnvironment;
    Result := TOrganizationService.Create(Work, TOrganizationRepository.Create(Database.Connection, Policy.IdleSeconds), Security);
  except Security.Free; raise; end;
end;

end.
