unit RhemAliceFood.Api.Users.Module;

// Composição da feature Users: serviço por requisição com contexto de persistência próprio.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TUsersModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Application.Services.Access, RhemAliceFood.Api.Users.Controller,
  RhemAliceFood.Infrastructure.Repositories.Access, RhemAliceFood.Infrastructure.Security.PinKey,
  RhemAliceFood.Infrastructure.Security.AccountRecovery,
  RhemAliceFood.Infrastructure.Repositories.Records,
  RhemAliceFood.Infrastructure.Security.Random;

type
  // Usuários, perfis e vínculos (ainda em repositório SQL próprio; migra depois para entidades).
  TAccessServiceFactory = class(TInterfacedObject, IAccessServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FSecurity: ISecurityServiceFactory;
    FClock: IClock;
    FIdleSeconds: Integer;
    FPinKey: IPinLookupKey;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ASecurity: ISecurityServiceFactory;
      const AClock: IClock; const AIdleSeconds: Integer; const APinKey: IPinLookupKey = nil);
    function CreateAccessService: TAccessService;
  end;

constructor TAccessServiceFactory.Create(const AConfig: TDatabaseConfig;
  const ASecurity: ISecurityServiceFactory; const AClock: IClock; const AIdleSeconds: Integer;
  const APinKey: IPinLookupKey = nil);
begin
  inherited Create;
  FConfig := AConfig;
  FSecurity := ASecurity;
  FClock := AClock;
  FIdleSeconds := AIdleSeconds;
  FPinKey := APinKey;
end;

function TAccessServiceFactory.CreateAccessService: TAccessService;
var
  Security: TSecurityService;
  Database: TDbUnitOfWork;
  Work: IUnitOfWork;
begin
  Security := FSecurity.CreateService;
  try
    Database := TDbUnitOfWork.Create(FConfig);
    Work := Database;
    Result := TAccessService.Create(Work, TAccessRepository.Create(Database.Connection),
      TScopedAuthorizer.Create(Database.Connection, FIdleSeconds), Security,
      TSystemSecureRandom.Create, FSecurity.PasswordHasher, FClock, FPinKey, TAccountRecovery.Create);
  except
    Security.Free;
    raise;
  end;
end;

class function TUsersModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
var
  Factory: IAccessServiceFactory;
begin
  Factory := TAccessServiceFactory.Create(AContext.Config, AContext.Security, AContext.Clock,
    AContext.IdleSeconds, AContext.PinKey);
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TAccessService,
        function: TObject
        begin
          Result := Factory.CreateAccessService;
        end);
    end;
end;

end.
