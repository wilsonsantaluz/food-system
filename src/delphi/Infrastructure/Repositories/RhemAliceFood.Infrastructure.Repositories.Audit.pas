unit RhemAliceFood.Infrastructure.Repositories.Audit;

// Grava eventos de auditoria de sucesso na transação corrente (ADR-0006).
// audit_events não tem coluna de versão (é só inserção), por isso usa um INSERT
// parametrizado em vez do mapeamento do Trysil, que exige versão para gravar.

interface

uses
  RhemAliceFood.Application.Interfaces.AuditLog,
  RhemAliceFood.Infrastructure.Context.AppDbContext;

type
  TAuditRepository = class(TInterfacedObject, IAuditLog)
  private
    FDb: TAppDbContext;
    FDbRef: IInterface;
  public
    constructor Create(const ADb: TAppDbContext);
    procedure Success(const AEntry: TAuditEntry);
  end;

implementation

uses
  System.SysUtils;

constructor TAuditRepository.Create(const ADb: TAppDbContext);
begin
  inherited Create;
  FDb := ADb;
  FDbRef := ADb;
end;

procedure TAuditRepository.Success(const AEntry: TAuditEntry);
begin
  if not FDb.IsActive then
    raise EInvalidOpException.Create('audit_requires_transaction');
  FDb.Connection.ExecSQL('INSERT INTO audit_events(actor_id,company_id,establishment_id,action,' +
    'outcome,request_id,origin,occurred_at,resource_id) VALUES (NULLIF(CAST(:actor AS VARCHAR(400)),''''),' +
    'NULLIF(CAST(:company AS VARCHAR(400)),''''),NULLIF(CAST(:establishment AS VARCHAR(400)),''''),:action,''success'',:request,:origin,:now,' +
    'NULLIF(CAST(:resource AS VARCHAR(400)),''''))',
    [AEntry.ActorId, AEntry.CompanyId, AEntry.EstablishmentId, AEntry.Action,
     AEntry.RequestId, AEntry.Origin, AEntry.At, AEntry.ResourceId]);
end;

end.
