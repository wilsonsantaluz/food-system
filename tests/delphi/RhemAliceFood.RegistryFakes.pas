unit RhemAliceFood.RegistryFakes;

// Fakes comuns aos testes de casos de uso com escopo.

interface

uses
  System.Generics.Collections, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Core.Entity;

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

  // Repositório genérico em memória, dono das entidades (como o contexto de persistência).
  // Toda referência declarada em ReferenceFields responde ReferenceStateValue.
  TMemoryRepository<T: TScopedEntity, constructor> = class(TInterfacedObject, IScopedRepository<T>)
  public
    Items: TObjectList<T>;
    Added, Updated, Removed: Integer;
    ReferenceFields: TArray<string>;
    ReferenceStateValue: TReferenceState;
    constructor Create;
    destructor Destroy; override;
    function New: T;
    function Find(const AScopeId, AId: string): T;
    function Page(const AScopeId: string; const AQuery: TListQuery): TListResult<T>;
    procedure Add(const AEntity: T);
    procedure Update(const AEntity: T);
    procedure Remove(const AEntity: T);
    function References: TArray<string>;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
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

constructor TMemoryRepository<T>.Create;
begin
  inherited Create;
  Items := TObjectList<T>.Create(True);
  ReferenceStateValue := rfActive;
end;

destructor TMemoryRepository<T>.Destroy;
begin
  Items.Free;
  inherited;
end;

function TMemoryRepository<T>.New: T;
begin
  Result := T.Create;
  Items.Add(Result);
end;

function TMemoryRepository<T>.Find(const AScopeId, AId: string): T;
var
  Item: T;
begin
  for Item in Items do
    if (Item.Id = AId) and ((Item.CompanyId = AScopeId) or (Item.EstablishmentId = AScopeId)) then
      Exit(Item);
  Result := nil;
end;

function TMemoryRepository<T>.Page(const AScopeId: string; const AQuery: TListQuery): TListResult<T>;
begin
  Result := Default(TListResult<T>);
end;

procedure TMemoryRepository<T>.Add(const AEntity: T);
begin
  AEntity.Stamp('2026-01-01T00:00:00.000Z', '2026-01-01T00:00:00.000Z');
  Inc(Added);
end;

procedure TMemoryRepository<T>.Update(const AEntity: T);
begin
  Inc(Updated);
end;

procedure TMemoryRepository<T>.Remove(const AEntity: T);
begin
  Inc(Removed);
end;

function TMemoryRepository<T>.References: TArray<string>;
begin
  Result := ReferenceFields;
end;

function TMemoryRepository<T>.ReferenceState(const AField, ACompanyId, AEstablishmentId,
  AId: string): TReferenceState;
begin
  Result := ReferenceStateValue;
end;

end.
