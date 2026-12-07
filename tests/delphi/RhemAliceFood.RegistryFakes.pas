unit RhemAliceFood.RegistryFakes;

// Fakes comuns aos testes de casos de uso com escopo.

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork;

const
  FakeCompany = '11111111-1111-4111-8111-111111111111';
  FakeEstablishment = '22222222-2222-4222-8222-222222222222';

type
  TWorkFake = class(TInterfacedObject, IUnitOfWork)
  public
    Active: Boolean;
    Commits, Rollbacks: Integer;
    procedure BeginTransaction;
    procedure Commit;
    procedure Rollback;
    function IsActive: Boolean;
  end;

  TAccessFake = class(TInterfacedObject, IScopeDirectory, IAuthorizer, ISessionAuthenticator)
  public
    Audited, Permission: string;
    function CompanyExists(const ACompanyId: string): Boolean;
    function ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
    function Demand(const AIdentity: TSessionIdentity; const APermission: string; const AScope: TRecordScope;
      const ABranchRead: Boolean; const ARequestId, AOrigin: string): TAccessContext;
    function Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
  end;

implementation

procedure TWorkFake.BeginTransaction;
begin
  Active := True;
end;

procedure TWorkFake.Commit;
begin
  Active := False;
  Inc(Commits);
end;

procedure TWorkFake.Rollback;
begin
  Active := False;
  Inc(Rollbacks);
end;

function TWorkFake.IsActive: Boolean;
begin
  Result := Active;
end;

function TAccessFake.CompanyExists(const ACompanyId: string): Boolean;
begin
  Result := ACompanyId = FakeCompany;
end;

function TAccessFake.ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
begin
  Result := AEstablishmentId = FakeEstablishment;
  if Result then
    ACompanyId := FakeCompany;
end;

procedure TAccessFake.Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
begin
  Audited := AAction;
end;

function TAccessFake.Demand(const AIdentity: TSessionIdentity; const APermission: string;
  const AScope: TRecordScope; const ABranchRead: Boolean; const ARequestId, AOrigin: string): TAccessContext;
begin
  Permission := APermission;
  Result := Default(TAccessContext);
  Result.Scope := AScope;
end;

function TAccessFake.Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
begin
  Result := Default(TSessionIdentity);
end;

end.
