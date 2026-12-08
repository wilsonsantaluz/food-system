unit RhemAliceFood.Infrastructure.Organization.ScopeDirectory;

// Adaptador FireDAC do escopo e da auditoria de sucesso. Usa a transação do caso de uso.

interface

uses
  FireDAC.Comp.Client, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes;

type
  TScopeDirectory = class(TInterfacedObject, IScopeDirectory)
  private
    FConnection: TFDConnection;
  public
    constructor Create(const AConnection: TFDConnection);
    function CompanyExists(const ACompanyId: string): Boolean;
    function ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
  end;

implementation

uses
  System.Variants;

constructor TScopeDirectory.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TScopeDirectory.CompanyExists(const ACompanyId: string): Boolean;
var
  Value: Variant;
begin
  // Sem linhas o FireDAC devolve Empty, não Null.
  Value := FConnection.ExecSQLScalar('SELECT id FROM companies WHERE id=:id', [ACompanyId]);
  Result := not VarIsNull(Value) and not VarIsEmpty(Value);
end;

function TScopeDirectory.ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
var
  Value: Variant;
begin
  Value := FConnection.ExecSQLScalar('SELECT company_id FROM establishments WHERE id=:id', [AEstablishmentId]);
  Result := not VarIsNull(Value) and not VarIsEmpty(Value);
  if Result then
    ACompanyId := Value;
end;

procedure TScopeDirectory.Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
begin
  FConnection.ExecSQL('INSERT INTO audit_events(actor_id,company_id,establishment_id,action,outcome,' +
    'request_id,origin,occurred_at,resource_id) VALUES (:actor,:company,NULLIF(CAST(:establishment AS VARCHAR(36)),''''),' +
    ':action,''success'',:request,:origin,:now,:resource)',
    [AContext.Identity.UserId, AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, AAction,
     AContext.RequestId, AContext.Origin, AContext.At, AResourceId]);
end;

end.
