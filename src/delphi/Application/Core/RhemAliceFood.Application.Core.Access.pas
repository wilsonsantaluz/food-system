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

  // Sessão do usuário. A implementação é da feature de identidade.
  ISessionAuthenticator = interface
    ['{5A9D2C17-8E40-4B6F-93D2-1C7E6A0B4F85}']
    function Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
  end;

implementation

end.
