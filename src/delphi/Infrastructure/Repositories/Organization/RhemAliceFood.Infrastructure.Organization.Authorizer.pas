unit RhemAliceFood.Infrastructure.Organization.Authorizer;

// Autorização por permissão no escopo resolvido, dentro da transação da operação.

interface

uses
  FireDAC.Comp.Client, RhemAliceFood.Application.Core.Access;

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
  System.SysUtils, FireDAC.Stan.Param, RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Identity.Ports, RhemAliceFood.Infrastructure.Identity.Repository;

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

end.
