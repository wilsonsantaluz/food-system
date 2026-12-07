unit RhemAliceFood.Application.Core.Scopes;

// Porta do escopo (empresa/estabelecimento) e da auditoria usada pelos casos de uso.

interface

uses
  RhemAliceFood.Application.Core.Access;

type
  IScopeDirectory = interface
    ['{3F6A9D41-2C87-4B1E-A5F0-7D94C2E8B613}']
    function CompanyExists(const ACompanyId: string): Boolean;
    function ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
  end;

implementation

end.
