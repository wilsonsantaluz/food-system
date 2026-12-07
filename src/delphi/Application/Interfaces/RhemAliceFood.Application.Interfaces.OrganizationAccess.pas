unit RhemAliceFood.Application.Interfaces.OrganizationAccess;

// Autorização das rotas de organização (recurso da instalação, ADR-0004).

interface

uses
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Services.Security;

type
  TOrganizationAccess = record
    Identity: TSessionIdentity;
    Permission, RequestId, Origin: string;
    At: Int64;
  end;

  IOrganizationAccess = interface
    ['{7C1E2A94-6B0D-4F3A-8E55-2D9B1C0A4F11}']
    // Confere sessão viva e permissão de instalação na transação corrente.
    // Negação é auditada e levanta ESessionDenied ou EOrganizationForbidden.
    function Authorize(const AIdentity: TSessionIdentity; const APermission,
      ARequestId, AOrigin: string): TOrganizationAccess;
  end;

implementation

end.
