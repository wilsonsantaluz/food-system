unit RhemAliceFood.Api.Cash.Module;

// Composição da feature Cash: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TCashModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Cash.UseCase,
  RhemAliceFood.Application.Cash.OpenCashSession,
  RhemAliceFood.Application.Cash.GetCurrentCashSession,
  RhemAliceFood.Application.Cash.GetCashSession,
  RhemAliceFood.Application.Cash.ListCashSessions,
  RhemAliceFood.Application.Cash.AddCashMovement,
  RhemAliceFood.Application.Cash.CloseCashSession,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Infrastructure.Context.Database, RhemAliceFood.Application.Cash.Ports,
  RhemAliceFood.Api.Cash.Controller, RhemAliceFood.Infrastructure.Repositories.Cash,
  RhemAliceFood.Infrastructure.Organization.Authorizer, RhemAliceFood.Infrastructure.Organization.ScopeDirectory;

type
  ICashServiceFactory = interface
    ['{F66C2C34-5127-5617-8CEB-6F1976279BE1}']
    function CreateCash(const AClass: TCashUseCaseClass): TCashUseCase;
  end;

  TCashServiceFactory = class(TInterfacedObject, ICashServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: IIdentityFactory;
    FIdleSeconds: Integer;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
      const AIdleSeconds: Integer);
    function CreateCash(const AClass: TCashUseCaseClass): TCashUseCase;
  end;

constructor TCashServiceFactory.Create(const AConfig: TDatabaseConfig; const ASecurity: IIdentityFactory;
  const AIdleSeconds: Integer);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FIdleSeconds := AIdleSeconds;
end;

function TCashServiceFactory.CreateCash(const AClass: TCashUseCaseClass): TCashUseCase;
var
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Database := TDbUnitOfWork.Create(FConfig);
  Work := Database;
  Result := AClass.Create(Work, TCashRepository.Create(Database.Connection),
    TScopeDirectory.Create(Database.Connection), TScopedAuthorizer.Create(Database.Connection, FIdleSeconds),
    FSecurity.CreateAuthenticator);
end;

procedure AddCashCase(const ARequest: THorseRequest; const AFactory: ICashServiceFactory;
  const AClass: TCashUseCaseClass);
begin
  ARequest.Services.AddFactory(AClass,
    function: TObject
    begin
      Result := AFactory.CreateCash(AClass);
    end);
end;

class function TCashModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: ICashServiceFactory;
begin
  Factory := TCashServiceFactory.Create(AContext.Config, AContext.Security, AContext.IdleSeconds);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      AddCashCase(ARequest, Factory, TOpenCashSession);
      AddCashCase(ARequest, Factory, TGetCurrentCashSession);
      AddCashCase(ARequest, Factory, TGetCashSession);
      AddCashCase(ARequest, Factory, TListCashSessions);
      AddCashCase(ARequest, Factory, TAddCashMovement);
      AddCashCase(ARequest, Factory, TCloseCashSession);
    end;
end;

end.
