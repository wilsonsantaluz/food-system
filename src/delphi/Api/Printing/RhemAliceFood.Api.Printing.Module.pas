unit RhemAliceFood.Api.Printing.Module;

// Composição da feature Printing: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TPrintingModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Printing.UseCase,
  RhemAliceFood.Application.Printing.ListPrintJobs,
  RhemAliceFood.Application.Printing.GetPrintJob,
  RhemAliceFood.Application.Printing.ReportPrintJob,
  RhemAliceFood.Application.Printing.ReprintJob,
  RhemAliceFood.Application.Printing.PrintOrderTicket,
  RhemAliceFood.Application.Printing.PrintTrackingReceipt,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Infrastructure.Context.Database, RhemAliceFood.Application.Printing.Ports,
  RhemAliceFood.Api.Printing.Controller, RhemAliceFood.Infrastructure.Repositories.Printing,
  RhemAliceFood.Infrastructure.Repositories.Orders, RhemAliceFood.Infrastructure.Organization.Authorizer,
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory;

type
  IPrintServiceFactory = interface
    ['{64CC3348-1D66-5D2E-9B07-BB31FCA3E55C}']
    function CreatePrint(const AClass: TPrintUseCaseClass): TPrintUseCase;
  end;

  TPrintServiceFactory = class(TInterfacedObject, IPrintServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: IIdentityFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
      const AIdleSeconds: Integer);
    function CreatePrint(const AClass: TPrintUseCaseClass): TPrintUseCase;
  end;

constructor TPrintServiceFactory.Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
  const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

function TPrintServiceFactory.CreatePrint(const AClass: TPrintUseCaseClass): TPrintUseCase;
var
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  Work := Database;
  Result := AClass.Create(Work, TPrintRepository.Create(Database.Connection),
    TOrderRepository.Create(Database.Connection), TScopeDirectory.Create(Database.Connection),
    TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), FSecurity.CreateAuthenticator);
end;

procedure AddPrintCase(const ARequest: THorseRequest; const AFactory: IPrintServiceFactory;
  const AClass: TPrintUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    begin
      Result := AFactory.CreatePrint(AClass);
    end);
end;

class function TPrintingModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: IPrintServiceFactory;
begin
  Factory := TPrintServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      AddPrintCase(ARequest, Factory, TListPrintJobs);
      AddPrintCase(ARequest, Factory, TGetPrintJob);
      AddPrintCase(ARequest, Factory, TReportPrintJob);
      AddPrintCase(ARequest, Factory, TReprintJob);
      AddPrintCase(ARequest, Factory, TPrintOrderTicket);
      AddPrintCase(ARequest, Factory, TPrintTrackingReceipt);
    end;
end;

end.
