unit RhemAliceFood.Application.Interfaces.AuditLog;

// Trilha de auditoria (ADR-0006): gravada na mesma transação da alteração.
// Nunca contém corpo de requisição, senha, token ou hash.

interface

type
  TAuditEntry = record
    Action, ActorId, CompanyId, EstablishmentId, ResourceId: string; // '' grava NULL
    RequestId, Origin: string;
    At: Int64;
  end;

  IAuditLog = interface
    ['{2E8D4B61-9A3C-4D7F-B1E0-5C6A7F8D9E21}']
    procedure Success(const AEntry: TAuditEntry);
  end;

implementation

end.
