unit RhemAliceFood.Application.Core.Access;

// Identidade, escopo e autorização usados pelos casos de uso.

interface

type
  TSessionIdentity = record
    UserId, Login, DisplayName, TokenHash: string;
  end;

  TRecordScope = record
    CompanyId, EstablishmentId: string;
  end;

  TAccessContext = record
    Identity: TSessionIdentity;
    Permission, RequestId, Origin: string;
    Scope: TRecordScope;
    At: Int64;
  end;

  // Autorização: permissão atômica no escopo resolvido. Negações são auditadas.
  IAuthorizer = interface
    ['{4E1B76C9-4D6C-4C9B-9E5E-8A9D0A7E3C11}']
    function Demand(const AIdentity: TSessionIdentity; const APermission: string;
      const AScope: TRecordScope; const ABranchRead: Boolean;
      const ARequestId, AOrigin: string): TAccessContext;
  end;

implementation

end.
