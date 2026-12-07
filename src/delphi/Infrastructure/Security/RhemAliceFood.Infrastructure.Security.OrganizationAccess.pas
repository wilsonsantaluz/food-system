unit RhemAliceFood.Infrastructure.Security.OrganizationAccess;

// Autorização das rotas de organização: sessão viva + permissão concedida por vínculo
// de instalação com perfil ativo de instalação (ADR-0004/0008). A regra de concessão é
// uma consulta com vários EXISTS (equivalente a uma raw query no EF), parametrizada
// e idêntica à anterior. Negações são auditadas na mesma transação.

interface

uses
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Application.Interfaces.OrganizationAccess,
  RhemAliceFood.Infrastructure.Context.AppDbContext;

type
  TOrganizationAccessService = class(TInterfacedObject, IOrganizationAccess)
  private
    FDb: TAppDbContext;
    FDbRef: IInterface;
    FClock: IClock;
    FIdleSeconds: Integer;
  public
    constructor Create(const ADb: TAppDbContext; const AClock: IClock; const AIdleSeconds: Integer);
    function Authorize(const AIdentity: TSessionIdentity; const APermission,
      ARequestId, AOrigin: string): TOrganizationAccess;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param,
  RhemAliceFood.Application.Services.Organization,
  RhemAliceFood.Infrastructure.Repositories.Identity;

const
  LiveSession = 'EXISTS(SELECT 1 FROM sessions s JOIN users u ON u.id=s.user_id ' +
    'WHERE u.id=:actor AND u.active=1 AND s.token_hash=:token_hash AND s.revoked_at IS NULL ' +
    'AND s.expires_at>:now AND s.last_used_at<=:now AND CAST(:now AS BIGINT)-s.last_used_at<CAST(:idle AS INTEGER))';
  Grant = 'EXISTS(SELECT 1 FROM role_bindings b JOIN roles r ON r.id=b.role_id ' +
    'JOIN role_permissions rp ON rp.role_id=r.id JOIN permissions p ON p.code=rp.permission_code ' +
    'WHERE b.user_id=:actor AND b.scope_kind=''installation'' AND r.scope_kind=''installation'' ' +
    'AND r.active=1 AND p.scope_kind=''installation'' AND p.code=:permission)';

constructor TOrganizationAccessService.Create(const ADb: TAppDbContext; const AClock: IClock;
  const AIdleSeconds: Integer);
begin
  inherited Create;
  FDb := ADb;
  FDbRef := ADb;
  FClock := AClock;
  FIdleSeconds := AIdleSeconds;
end;

function TOrganizationAccessService.Authorize(const AIdentity: TSessionIdentity;
  const APermission, ARequestId, AOrigin: string): TOrganizationAccess;
var
  Query: TFDQuery;
  Alive, Allowed: Boolean;
  Audit: IIdentityRepository;
begin
  if not FDb.IsActive then
    raise EInvalidOpException.Create('organization_requires_transaction');
  Result.Identity := AIdentity;
  Result.Permission := APermission;
  Result.RequestId := ARequestId;
  Result.Origin := AOrigin;
  Result.At := FClock.UnixSeconds;

  Query := TFDQuery.Create(nil);
  try
    Query.Connection := FDb.Connection;
    Query.SQL.Text := 'SELECT CASE WHEN ' + LiveSession + ' THEN 1 ELSE 0 END AS alive, ' +
      'CASE WHEN ' + Grant + ' THEN 1 ELSE 0 END AS allowed FROM RDB$DATABASE';
    Query.ParamByName('actor').AsString := AIdentity.UserId;
    Query.ParamByName('token_hash').AsString := AIdentity.TokenHash;
    Query.ParamByName('now').AsLargeInt := Result.At;
    Query.ParamByName('idle').AsInteger := FIdleSeconds;
    Query.ParamByName('permission').AsString := APermission;
    Query.Open;
    Alive := Query.FieldByName('alive').AsInteger = 1;
    Allowed := Query.FieldByName('allowed').AsInteger = 1;
  finally
    Query.Free;
  end;

  if Alive and Allowed then
    Exit;
  Audit := TIdentityRepository.Create(FDb.Connection);
  if Alive then
    Audit.Audit('organization.access', 'denied', AIdentity.UserId, ARequestId, AOrigin, Result.At)
  else
    Audit.Audit('organization.access', 'denied', '', ARequestId, AOrigin, Result.At);
  if not Alive then
    raise ESessionDenied.Create('invalid_session');
  raise EOrganizationForbidden.Create('permission_denied');
end;

end.
