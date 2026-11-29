program FoodSystem.Server;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.IOUtils,
  FoodSystem.Application.Persistence in 'application\FoodSystem.Application.Persistence.pas',
  FoodSystem.Application.Security in 'application\FoodSystem.Application.Security.pas',
  FoodSystem.Infrastructure.Sodium in 'infrastructure\FoodSystem.Infrastructure.Sodium.pas',
  FoodSystem.Infrastructure.Identity in 'infrastructure\FoodSystem.Infrastructure.Identity.pas',
  FoodSystem.Infrastructure.Database in 'infrastructure\FoodSystem.Infrastructure.Database.pas',
  FoodSystem.Infrastructure.Migrations in 'infrastructure\FoodSystem.Infrastructure.Migrations.pas',
  FoodSystem.Infrastructure.Schema in 'infrastructure\FoodSystem.Infrastructure.Schema.pas',
  FoodSystem.ApiServer in 'api\FoodSystem.ApiServer.pas';

function ReadApiPort: Word;
var
  PortText: string;
  PortValue: Integer;
begin
  PortText := GetEnvironmentVariable('FOOD_SYSTEM_API_PORT');
  if PortText = '' then
    Exit(8080);

  if not TryStrToInt(PortText, PortValue) or
    (PortValue < 1) or (PortValue > High(Word)) then
    raise EConvertError.Create(
      'FOOD_SYSTEM_API_PORT deve ser um numero entre 1 e 65535.');

  Result := PortValue;
end;

var
  ApiServer: TFoodSystemApiServer;
  Database: TSqliteUnitOfWork;
  Port: Word;
  SecurityFactory: ISecurityServiceFactory;
begin
  try
    Port := ReadApiPort;
    Database := TSqliteUnitOfWork.Create(TDatabaseConfig.FromEnvironment);
    try
      // Apply approved organization foundations; no commercial HTTP routes are enabled yet.
      TMigrationRunner.Apply(Database.Connection, TProductionMigrations.All);
    finally
      Database.Free;
    end;
    SecurityFactory := TIdentityServiceFactory.Create(TDatabaseConfig.FromEnvironment,
      TPath.Combine(ExtractFilePath(ParamStr(0)), 'libsodium.dll'));
    ApiServer := TFoodSystemApiServer.Create(Port, SecurityFactory);
    try
      ApiServer.Run;
    finally
      ApiServer.Free;
    end;
  except
    on E: Exception do
    begin
      WriteLn(ErrOutput, E.ClassName + ': ' + E.Message);
      ExitCode := 1;
    end;
  end;
end.
