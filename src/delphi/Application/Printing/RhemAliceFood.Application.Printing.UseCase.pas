unit RhemAliceFood.Application.Printing.UseCase;

// Estado e passos comuns dos casos de uso (Printing).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Domain.Rules.Printing, RhemAliceFood.Application.Printing.Ports;

type
  TPrintUseCase = class
  protected
    FWork: IUnitOfWork;
    FRepository: IPrintRepository;
    FOrders: IOrderRepository;
    FRecords: IScopeDirectory;
    FAuthorizer: IAuthorizer;
    FSecurity: ISessionAuthenticator;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    function LoadJob(const AContext: TAccessContext; const AId: string): TPrintJob;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IPrintRepository;
      const AOrders: IOrderRepository; const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer;
      const ASecurity: ISessionAuthenticator); virtual;
    destructor Destroy; override;
  end;

  TPrintUseCaseClass = class of TPrintUseCase;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Generics.Collections,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Core.Formats;

{ TPrintService }

constructor TPrintUseCase.Create(const AWork: IUnitOfWork; const ARepository: IPrintRepository;
  const AOrders: IOrderRepository; const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer;
  const ASecurity: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FOrders := AOrders;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
end;

destructor TPrintUseCase.Destroy;
begin
  inherited;
end;

procedure TPrintUseCase.Fail(const E: Exception);
begin
  if not FWork.IsActive then Exit;
  if (E is EAccessForbidden) or (E is ESessionDenied) then FWork.Commit else FWork.Rollback;
end;

function TPrintUseCase.Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
  CompanyId, Establishment: string;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Establishment := LowerCase(AEstablishmentId);
    if not IsCanonicalId(Establishment) or not FRecords.ResolveEstablishment(Establishment, CompanyId) then
      raise ERecordNotFound.Create('not_found');
    Scope.EstablishmentId := Establishment;
    Scope.CompanyId := CompanyId;
    Result := FAuthorizer.Demand(Identity, APermission, Scope, False, ARequestId, AOrigin);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TPrintUseCase.LoadJob(const AContext: TAccessContext; const AId: string): TPrintJob;
begin
  if not IsCanonicalId(LowerCase(AId)) or
    not FRepository.FindJob(AContext.Scope.EstablishmentId, LowerCase(AId), Result) then
    raise ERecordNotFound.Create('not_found');
end;

end.
