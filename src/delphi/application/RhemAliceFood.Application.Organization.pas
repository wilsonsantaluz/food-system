unit RhemAliceFood.Application.Organization;

interface

uses
  System.SysUtils, RhemAliceFood.Domain.Organization,
  RhemAliceFood.Application.Persistence, RhemAliceFood.Application.Security;

type
  EOrganizationForbidden = class(Exception);
  EOrganizationNotFound = class(Exception);
  EOrganizationDuplicate = class(Exception);

  TOrganizationView = record
    Entity: TOrganizationEntity;
    CreatedAt, UpdatedAt: string;
  end;

  TOrganizationPage = record
    Items: TArray<TOrganizationView>;
    Page, PageSize: Integer;
    Total: Int64;
  end;

  TOrganizationFilter = record
    Page, PageSize, Active: Integer; // Active -1: both, 0: inactive, 1: active.
    Query, ParentId: string;
    class function Default: TOrganizationFilter; static;
  end;

  TOrganizationAccess = record
    Identity: TSessionIdentity;
    Permission, RequestId, Origin: string;
    At: Int64;
  end;

  IOrganizationRepository = interface
    ['{286E98AA-6B2E-49C9-B584-7A765168790A}']
    function Authorize(const AIdentity: TSessionIdentity; const APermission,
      ARequestId, AOrigin: string): TOrganizationAccess;
    function Find(const AKind: TOrganizationKind; const AId: string;
      const AAccess: TOrganizationAccess; out AView: TOrganizationView): Boolean;
    function List(const AKind: TOrganizationKind; const AFilter: TOrganizationFilter;
      const AAccess: TOrganizationAccess): TOrganizationPage;
    procedure Insert(const AEntity: TOrganizationEntity; const AAccess: TOrganizationAccess);
    procedure Update(const AEntity: TOrganizationEntity; const AExpectedVersion: Integer;
      const AAccess: TOrganizationAccess);
    procedure AuditChange(const AEntity: TOrganizationEntity; const AAction: string;
      const AAccess: TOrganizationAccess);
  end;

  TOrganizationService = class
  private
    FWork: IUnitOfWork;
    FRepository: IOrganizationRepository;
    FSecurity: TSecurityService;
    function BeginCall(const AToken: string; const AKind: TOrganizationKind;
      const AWrite: Boolean; const ARequestId, AOrigin: string): TOrganizationAccess;
    procedure Fail(const E: Exception);
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IOrganizationRepository;
      ASecurity: TSecurityService);
    destructor Destroy; override;
    function Read(const AToken: string; const AKind: TOrganizationKind; const AId,
      ARequestId, AOrigin: string): TOrganizationView;
    function List(const AToken: string; const AKind: TOrganizationKind;
      const AFilter: TOrganizationFilter; const ARequestId, AOrigin: string): TOrganizationPage;
    function CreateRow(const AToken: string; const AKind: TOrganizationKind;
      const AName, AParentId, ACnpj, ARequestId, AOrigin: string): TOrganizationView;
    function UpdateRow(const AToken: string; const AKind: TOrganizationKind;
      const AId, AName, ACnpj: string; const AActive: Boolean; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TOrganizationView;
  end;

  IOrganizationServiceFactory = interface
    ['{8278D936-1B3F-4C76-8E2D-A93EFD4AF93A}']
    function CreateOrganizationService: TOrganizationService;
  end;

function OrganizationPermission(const AKind: TOrganizationKind; const AWrite: Boolean): string;

implementation

function OrganizationPermission(const AKind: TOrganizationKind; const AWrite: Boolean): string;
begin
  case AKind of
    okEconomicGroup: Result := 'groups';
    okCompany: Result := 'companies';
    okEstablishment: Result := 'establishments';
  else raise EArgumentOutOfRangeException.Create('invalid_organization_kind'); end;
  if AWrite then Result := Result + '.write' else Result := Result + '.read';
end;

class function TOrganizationFilter.Default: TOrganizationFilter;
begin
  Result.Page := 1; Result.PageSize := 25; Result.Active := -1;
  Result.Query := ''; Result.ParentId := '';
end;

constructor TOrganizationService.Create(const AWork: IUnitOfWork;
  const ARepository: IOrganizationRepository; ASecurity: TSecurityService);
begin inherited Create; FWork := AWork; FRepository := ARepository; FSecurity := ASecurity; end;

destructor TOrganizationService.Destroy;
begin FSecurity.Free; inherited; end;

procedure TOrganizationService.Fail(const E: Exception);
begin
  if not FWork.IsActive then Exit;
  if (E is EOrganizationForbidden) or (E is ESessionDenied) then FWork.Commit
  else FWork.Rollback;
end;

function TOrganizationService.BeginCall(const AToken: string; const AKind: TOrganizationKind;
  const AWrite: Boolean; const ARequestId, AOrigin: string): TOrganizationAccess;
var Identity: TSessionIdentity;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try Result := FRepository.Authorize(Identity, OrganizationPermission(AKind, AWrite), ARequestId, AOrigin);
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TOrganizationService.Read(const AToken: string; const AKind: TOrganizationKind;
  const AId, ARequestId, AOrigin: string): TOrganizationView;
var Access: TOrganizationAccess;
begin
  Access := BeginCall(AToken, AKind, False, ARequestId, AOrigin);
  try
    if not FRepository.Find(AKind, TOrganizationEntity.NormalizeId(AId), Access, Result) then
      raise EOrganizationNotFound.Create('not_found');
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TOrganizationService.List(const AToken: string; const AKind: TOrganizationKind;
  const AFilter: TOrganizationFilter; const ARequestId, AOrigin: string): TOrganizationPage;
var Access: TOrganizationAccess; Filter: TOrganizationFilter;
begin
  Access := BeginCall(AToken, AKind, False, ARequestId, AOrigin);
  try
    Filter := AFilter;
    if (Filter.Page < 1) or (Filter.PageSize < 1) or (Filter.PageSize > 100) or
      (Filter.Active < -1) or (Filter.Active > 1) or (Length(Filter.Query) > 120) then
      raise EOrganizationValidation.Create('invalid_filter');
    if Filter.ParentId <> '' then Filter.ParentId := TOrganizationEntity.NormalizeId(Filter.ParentId);
    if (AKind = okEconomicGroup) and (Filter.ParentId <> '') then
      raise EOrganizationValidation.Create('group_has_no_parent');
    Result := FRepository.List(AKind, Filter, Access);
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TOrganizationService.CreateRow(const AToken: string; const AKind: TOrganizationKind;
  const AName, AParentId, ACnpj, ARequestId, AOrigin: string): TOrganizationView;
var Access: TOrganizationAccess; Entity: TOrganizationEntity;
begin
  Access := BeginCall(AToken, AKind, True, ARequestId, AOrigin);
  try
    Entity := TOrganizationEntity.New(AKind, AParentId, AName, ACnpj);
    FRepository.Insert(Entity, Access);
    FRepository.AuditChange(Entity, 'create', Access);
    if not FRepository.Find(AKind, Entity.Id, Access, Result) then
      raise EOrganizationNotFound.Create('created_row_not_readable');
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TOrganizationService.UpdateRow(const AToken: string; const AKind: TOrganizationKind;
  const AId, AName, ACnpj: string; const AActive: Boolean; const AExpectedVersion: Integer;
  const ARequestId, AOrigin: string): TOrganizationView;
var Access: TOrganizationAccess; Previous: TOrganizationView; Entity: TOrganizationEntity;
begin
  Access := BeginCall(AToken, AKind, True, ARequestId, AOrigin);
  try
    if not FRepository.Find(AKind, TOrganizationEntity.NormalizeId(AId), Access, Previous) then
      raise EOrganizationNotFound.Create('not_found');
    Entity := Previous.Entity.Change(AName, ACnpj, AActive, AExpectedVersion);
    FRepository.Update(Entity, AExpectedVersion, Access);
    FRepository.AuditChange(Entity, 'update', Access);
    if not FRepository.Find(AKind, Entity.Id, Access, Result) then
      raise EOrganizationNotFound.Create('updated_row_not_readable');
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

end.
