unit RhemAliceFood.Application.Fiscal.SettingsUseCase;

// Estado e passos comuns dos casos de uso (FiscalSettings).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Entities.FiscalSettings,
  RhemAliceFood.Application.Fiscal.SettingsPorts;

type
  TFiscalSettingsUseCase = class
  protected
    FWork: IUnitOfWork;
    FRepository: IFiscalSettingsRepository;
    FRecords: IScopeDirectory;
    FAuthorizer: IAuthorizer;
    FSecurity: ISessionAuthenticator;
    FVault: ISecretVault;
    FInspector: ICertificateInspector;
    FProvider: IFiscalProvider;
    function Start(const AToken, AEstablishmentId: string; const AWrite: Boolean;
      const ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    function Load(const AEstablishmentId: string): TFiscalSettings;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IFiscalSettingsRepository;
      const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
      const AVault: ISecretVault; const AInspector: ICertificateInspector; const AProvider: IFiscalProvider); virtual;
    destructor Destroy; override;
  end;

  TFiscalSettingsUseCaseClass = class of TFiscalSettingsUseCase;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

constructor TFiscalSettingsUseCase.Create(const AWork: IUnitOfWork; const ARepository: IFiscalSettingsRepository;
  const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
  const AVault: ISecretVault; const AInspector: ICertificateInspector; const AProvider: IFiscalProvider);
begin
  inherited Create;
  FProvider := AProvider;
  FWork := AWork;
  FRepository := ARepository;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
  FVault := AVault;
  FInspector := AInspector;
end;

destructor TFiscalSettingsUseCase.Destroy;
begin
  inherited;
end;

procedure TFiscalSettingsUseCase.Fail(const E: Exception);
begin
  if not FWork.IsActive then
    Exit;
  // Negações são auditadas e a auditoria precisa ser gravada.
  if (E is EAccessForbidden) or (E is ESessionDenied) then
    FWork.Commit
  else
    FWork.Rollback;
end;

function TFiscalSettingsUseCase.Start(const AToken, AEstablishmentId: string; const AWrite: Boolean;
  const ARequestId, AOrigin: string): TAccessContext;
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
  CompanyId, Permission: string;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    if not IsCanonicalId(AEstablishmentId) or not FRecords.ResolveEstablishment(AEstablishmentId, CompanyId) then
      raise ERecordNotFound.Create('not_found');
    Scope.EstablishmentId := AEstablishmentId;
    Scope.CompanyId := CompanyId;
    if AWrite then
      Permission := 'fiscal.write'
    else
      Permission := 'fiscal.read';
    Result := FAuthorizer.Demand(Identity, Permission, Scope, False, ARequestId, AOrigin);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TFiscalSettingsUseCase.Load(const AEstablishmentId: string): TFiscalSettings;
begin
  if not FRepository.Find(AEstablishmentId, Result) then
    raise ERecordNotFound.Create('not_found');
end;

end.
