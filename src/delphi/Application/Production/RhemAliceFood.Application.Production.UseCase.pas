unit RhemAliceFood.Application.Production.UseCase;

// Estado e passos comuns dos casos de uso (Production).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Production.Rules,
  RhemAliceFood.Application.Production.Ports;

function UtcNowText: string;

type
  TProductionUseCase = class
  protected
    FWork: IUnitOfWork;
    FRepository: IProductionRepository;
    FRecords: IScopeDirectory;
    FAuthorizer: IAuthorizer;
    FSecurity: ISessionAuthenticator;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    function LoadLocked(const AContext: TAccessContext; const AId: string): TProductionItem;
    procedure CheckVersion(const AItem: TProductionItem; const AExpected: Integer);
    procedure Touch(var AItem: TProductionItem; const AExpected: Integer; const AAction, AFrom, ATo,
      AAt: string; const AContext: TAccessContext; const AQuantity: Integer;
      const AReason: string = ''; const AWaste: Integer = 0);
    function Reload(const AContext: TAccessContext; const AId: string): TProductionItem;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IProductionRepository;
      const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator); virtual;
    destructor Destroy; override;
  end;

  TProductionUseCaseClass = class of TProductionUseCase;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function UtcNowText: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Now));
end;

constructor TProductionUseCase.Create(const AWork: IUnitOfWork; const ARepository: IProductionRepository;
  const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
end;

destructor TProductionUseCase.Destroy;
begin
  inherited;
end;

procedure TProductionUseCase.Fail(const E: Exception);
begin
  if not FWork.IsActive then Exit;
  if (E is EAccessForbidden) or (E is ESessionDenied) or (E is ERecordNotFound) or
    (E is EDomainValidation) or (E is EProductionConflict) then
    FWork.Rollback
  else
    FWork.Rollback;
end;

function TProductionUseCase.Start(const AToken, AEstablishmentId, APermission, ARequestId,
  AOrigin: string): TAccessContext;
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

function TProductionUseCase.LoadLocked(const AContext: TAccessContext; const AId: string): TProductionItem;
begin
  if not IsCanonicalId(LowerCase(AId)) or not FRepository.Lock(AContext.Scope.EstablishmentId, LowerCase(AId)) or
    not FRepository.Find(AContext.Scope.EstablishmentId, LowerCase(AId), Result) then
    raise ERecordNotFound.Create('not_found');
end;

procedure TProductionUseCase.CheckVersion(const AItem: TProductionItem; const AExpected: Integer);
begin
  if AExpected <> AItem.Version then
    raise EVersionConflict.Create('version_conflict');
end;

procedure TProductionUseCase.Touch(var AItem: TProductionItem; const AExpected: Integer; const AAction, AFrom,
  ATo, AAt: string; const AContext: TAccessContext; const AQuantity: Integer; const AReason: string;
  const AWaste: Integer);
var
  Event: TProductionEvent;
begin
  AItem.UpdatedAt := AAt;
  FRepository.Save(AItem, AExpected);
  Inc(AItem.Version);
  Event := Default(TProductionEvent);
  Event.CompanyId := AItem.CompanyId;
  Event.EstablishmentId := AItem.EstablishmentId;
  Event.OrderId := AItem.OrderId;
  Event.OrderItemId := AItem.OrderItemId;
  Event.ProductionItemId := AItem.Id;
  Event.SectorId := AItem.SectorId;
  Event.EventType := AAction;
  Event.FromStatus := AFrom;
  Event.ToStatus := ATo;
  Event.Quantity := AQuantity;
  Event.WasteQuantity := AWaste;
  Event.ActorId := AContext.Identity.UserId;
  // Não há identidade de dispositivo confiável nas rotas Web: registra a sessão responsável,
  // sem usar IP nem inventar um terminal físico. O hash já é o identificador interno da sessão.
  if AContext.Identity.TokenHash <> '' then
    Event.Terminal := 'session:' + Copy(AContext.Identity.TokenHash, 1, 12)
  else
    Event.Terminal := '';
  Event.Reason := AReason;
  Event.OccurredAt := AAt;
  FRepository.AddEvent(Event);
end;

function TProductionUseCase.Reload(const AContext: TAccessContext; const AId: string): TProductionItem;
begin
  if not FRepository.Find(AContext.Scope.EstablishmentId, AId, Result) then
    raise ERecordNotFound.Create('not_found');
  FWork.Commit;
end;

end.
