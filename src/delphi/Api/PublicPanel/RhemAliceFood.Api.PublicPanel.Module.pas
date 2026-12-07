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
  RhemAliceFood.Application.Interfaces.UnitOfWork, RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Application.Services.PublicPanel, RhemAliceFood.Api.PublicPanel.Controller,
  RhemAliceFood.Infrastructure.Repositories.PublicPanel, RhemAliceFood.Infrastructure.Repositories.Records;

type
  TPublicPanelServiceFactory = class(TInterfacedObject, IPublicPanelServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FIdleSeconds: Integer;
    FTokens: ITokenGenerator;
    FClock: IClock;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AIdleSeconds: Integer; const ATokens: ITokenGenerator; const AClock: IClock);
    function CreateService: TPublicPanelService;
  end;

constructor TPublicPanelServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: ISecurityServiceFactory; const AIdleSeconds: Integer; const ATokens: ITokenGenerator;
  const AClock: IClock);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
  FTokens := ATokens;
  FClock := AClock;
end;

function TPublicPanelServiceFactory.CreateService: TPublicPanelService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TPublicPanelService.Create(Work, TPublicPanelRepository.Create(Database.Connection),
      TRecordRepository.Create(Database.Connection),
      TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), Security, FTokens, FClock);
  except
    Security.Free;
    raise;
  end;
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
      ARequest.Services.AddFactory(TPublicPanelService,
        function: TObject
        begin
          Result := Factory.CreateService;
        end);
    end;
end;

end.
