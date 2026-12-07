unit RhemAliceFood.Api.Modules;

// Dependências de processo entregues aos módulos de feature pela Composition Root.

interface

uses
  RhemAliceFood.Application.Interfaces.ServerLog, RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Application.Services.Access, RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Security.PinKey;

type
  TModuleContext = record
    Config: TDatabaseConfig;
    DataDirectory: string;
    Log: IServerLog;
    Security: ISecurityServiceFactory;
    Clock: IClock;
    Tokens: ITokenGenerator;
    IdleSeconds: Integer;
    PinKey: IPinLookupKey;
  end;

implementation

end.
