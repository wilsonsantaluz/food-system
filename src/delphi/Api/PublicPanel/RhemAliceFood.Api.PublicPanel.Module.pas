unit RhemAliceFood.Api.PublicPanel.Module;

// Composição da feature PublicPanel: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TPublicPanelModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.PublicPanel.UseCase,
  RhemAliceFood.Application.PublicPanel.GetPanelSettings,
  RhemAliceFood.Application.PublicPanel.SavePanelSettings,
  RhemAliceFood.Application.PublicPanel.GetPublicPanel,
  RhemAliceFood.Application.PublicPanel.GetOrderTracking,
  RhemAliceFood.Application.PublicPanel.IssueOrderTracking,
  RhemAliceFood.Application.PublicPanel.RevokeOrderTracking,
  RhemAliceFood.Application.PublicPanel.GetPanelLogo,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Infrastructure.Context.Database, RhemAliceFood.Application.PublicPanel.Ports,
  RhemAliceFood.Api.PublicPanel.Controller, RhemAliceFood.Infrastructure.Repositories.PublicPanel,
  RhemAliceFood.Infrastructure.Organization.Authorizer, RhemAliceFood.Infrastructure.Organization.ScopeDirectory;

type
  IPublicPanelServiceFactory = interface
    ['{39EDC675-754F-5665-9F24-2933168B36AB}']
    function CreatePublicPanel(const AClass: TPublicPanelUseCaseClass): TPublicPanelUseCase;
  end;

  TPublicPanelServiceFactory = class(TInterfacedObject, IPublicPanelServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: IIdentityFactory;
    FIdleSeconds: Integer;
    FTokens: ITokenGenerator;
    FClock: IClock;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
      const AIdleSeconds: Integer; const ATokens: ITokenGenerator; const AClock: IClock);
    function CreatePublicPanel(const AClass: TPublicPanelUseCaseClass): TPublicPanelUseCase;
  end;

constructor TPublicPanelServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: IIdentityFactory; const AIdleSeconds: Integer; const ATokens: ITokenGenerator;
  const AClock: IClock);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
  FTokens := ATokens;
  FClock := AClock;
end;

function TPublicPanelServiceFactory.CreatePublicPanel(const AClass: TPublicPanelUseCaseClass): TPublicPanelUseCase;
var
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  Work := Database;
  Result := AClass.Create(Work, TPublicPanelRepository.Create(Database.Connection),
    TScopeDirectory.Create(Database.Connection),
    TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), FSecurity.CreateAuthenticator, FTokens, FClock);
end;

procedure AddPublicPanelCase(const ARequest: THorseRequest; const AFactory: IPublicPanelServiceFactory;
  const AClass: TPublicPanelUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    begin
      Result := AFactory.CreatePublicPanel(AClass);
    end);
end;

class function TPublicPanelModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: IPublicPanelServiceFactory;
begin
  Factory := TPublicPanelServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds,
    AContext.Tokens, AContext.Clock);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      AddPublicPanelCase(ARequest, Factory, TGetPanelSettings);
      AddPublicPanelCase(ARequest, Factory, TSavePanelSettings);
      AddPublicPanelCase(ARequest, Factory, TGetPublicPanel);
      AddPublicPanelCase(ARequest, Factory, TGetOrderTracking);
      AddPublicPanelCase(ARequest, Factory, TIssueOrderTracking);
      AddPublicPanelCase(ARequest, Factory, TRevokeOrderTracking);
      AddPublicPanelCase(ARequest, Factory, TGetPanelLogo);
    end;
end;

end.
