program FoodSystem.Server;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.IOUtils,
  FoodSystem.Domain.Organization in 'domain\FoodSystem.Domain.Organization.pas',
  FoodSystem.Application.Organization in 'application\FoodSystem.Application.Organization.pas',
  FoodSystem.Infrastructure.Organization in 'infrastructure\FoodSystem.Infrastructure.Organization.pas',
  FoodSystem.Api.Organization in 'api\FoodSystem.Api.Organization.pas',
  FoodSystem.Domain.Resources in 'domain\FoodSystem.Domain.Resources.pas',
  FoodSystem.Domain.Images in 'domain\FoodSystem.Domain.Images.pas',
  FoodSystem.Application.Records in 'application\FoodSystem.Application.Records.pas',
  FoodSystem.Application.Access in 'application\FoodSystem.Application.Access.pas',
  FoodSystem.Infrastructure.Records in 'infrastructure\FoodSystem.Infrastructure.Records.pas',
  FoodSystem.Infrastructure.Access in 'infrastructure\FoodSystem.Infrastructure.Access.pas',
  FoodSystem.Api.Common in 'api\FoodSystem.Api.Common.pas',
  FoodSystem.Api.Records in 'api\FoodSystem.Api.Records.pas',
  FoodSystem.Api.Access in 'api\FoodSystem.Api.Access.pas',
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
  OrganizationFactory: IOrganizationServiceFactory;
  AccessFactory: IAccessServiceFactory;
  RecordFactory: IRecordServiceFactory;
begin
  try
    Port := ReadApiPort;
    Database := TSqliteUnitOfWork.Create(TDatabaseConfig.FromEnvironment);
    try
      // Versioned migrations; every commercial route requires authentication and authorization.
      TMigrationRunner.Apply(Database.Connection, TProductionMigrations.All);
    finally
      Database.Free;
    end;
    SecurityFactory := TIdentityServiceFactory.Create(TDatabaseConfig.FromEnvironment,
      TPath.Combine(ExtractFilePath(ParamStr(0)), 'libsodium.dll'));
    OrganizationFactory := TOrganizationServiceFactory.Create(TDatabaseConfig.FromEnvironment, SecurityFactory);
    AccessFactory := TAccessServiceFactory.Create(TDatabaseConfig.FromEnvironment, SecurityFactory);
    RecordFactory := TRecordServiceFactory.Create(TDatabaseConfig.FromEnvironment, SecurityFactory);
    ApiServer := TFoodSystemApiServer.Create(Port, SecurityFactory, OrganizationFactory,
      AccessFactory, RecordFactory);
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
