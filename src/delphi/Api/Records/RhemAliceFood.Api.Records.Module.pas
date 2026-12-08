unit RhemAliceFood.Api.Records.Module;

// Composição do motor declarativo: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TRecordsModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Application.Services.Records, RhemAliceFood.Api.Records.Controller,
  RhemAliceFood.Infrastructure.Repositories.Records;

type
  // Cadastros declarativos (ADR-0008/0011; migram para entidades na próxima etapa).
  TRecordServiceFactory = class(TInterfacedObject, IRecordServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: IIdentityFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
      const AIdleSeconds: Integer);
    function CreateRecordService: TRecordService;
  end;

constructor TRecordServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: IIdentityFactory; const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

function TRecordServiceFactory.CreateRecordService: TRecordService;
var
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  Work := Database;
  Result := TRecordService.Create(Work, TRecordRepository.Create(Database.Connection),
    TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), FSecurity.CreateAuthenticator);
end;

class function TRecordsModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: IRecordServiceFactory;
begin
  Factory := TRecordServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TRecordService,
        function: TObject
        begin
          Result := Factory.CreateRecordService;
        end);
    end;
end;

end.
