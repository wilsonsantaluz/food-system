unit RhemAliceFood.Api.Reports.Module;

// Composição da feature Reports: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TReportsModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Application.Services.Reports, RhemAliceFood.Api.Reports.Controller,
  RhemAliceFood.Infrastructure.Repositories.Reports, RhemAliceFood.Infrastructure.Repositories.Records;

type
  // Relatório de vendas: somente leitura, mesma unidade de trabalho curta dos demais serviços.
  TReportsServiceFactory = class(TInterfacedObject, IReportsServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: IIdentityFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
      const AIdleSeconds: Integer);
    function CreateReportsService: TReportsService;
  end;

constructor TReportsServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: IIdentityFactory; const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

function TReportsServiceFactory.CreateReportsService: TReportsService;
var
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  Work := Database;
  Result := TReportsService.Create(Work, TSalesReportRepository.Create(Database.Connection),
    TRecordRepository.Create(Database.Connection),
    TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), FSecurity.CreateAuthenticator);
end;

class function TReportsModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: IReportsServiceFactory;
begin
  Factory := TReportsServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TReportsService,
        function: TObject
        begin
          Result := Factory.CreateReportsService;
        end);
    end;
end;

end.
