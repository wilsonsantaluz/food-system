program FoodSystem.Server;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  FoodSystem.Application.Persistence in 'application\FoodSystem.Application.Persistence.pas',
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
    ApiServer := TFoodSystemApiServer.Create(Port);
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
