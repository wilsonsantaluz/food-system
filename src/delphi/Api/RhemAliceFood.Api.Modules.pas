unit RhemAliceFood.Api.Modules;

// Dependências de processo entregues aos módulos de feature pela Composition Root.

interface

uses
  RhemAliceFood.Application.Core.ServerLog, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Infrastructure.Core.Database,
  RhemAliceFood.Infrastructure.Security.PinKey;

type
  TModuleContext = record
    Config: TDatabaseConfig;
    DataDirectory: string;
    Log: IServerLog;
    Security: IIdentityFactory;
    Clock: IClock;
    Tokens: ITokenGenerator;
    IdleSeconds: Integer;
    PinKey: IPinLookupKey;
  end;

implementation

end.
