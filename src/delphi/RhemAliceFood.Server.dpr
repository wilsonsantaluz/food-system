program RhemAliceFood.Server;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.IOUtils,
  RhemAliceFood.Domain.Organization in 'domain\RhemAliceFood.Domain.Organization.pas',
  RhemAliceFood.Application.Organization in 'application\RhemAliceFood.Application.Organization.pas',
  RhemAliceFood.Infrastructure.Organization in 'infrastructure\RhemAliceFood.Infrastructure.Organization.pas',
  RhemAliceFood.Api.Organization in 'api\RhemAliceFood.Api.Organization.pas',
  RhemAliceFood.Domain.Resources in 'domain\RhemAliceFood.Domain.Resources.pas',
  RhemAliceFood.Domain.Images in 'domain\RhemAliceFood.Domain.Images.pas',
  RhemAliceFood.Application.Records in 'application\RhemAliceFood.Application.Records.pas',
  RhemAliceFood.Application.Access in 'application\RhemAliceFood.Application.Access.pas',
  RhemAliceFood.Infrastructure.Records in 'infrastructure\RhemAliceFood.Infrastructure.Records.pas',
  RhemAliceFood.Infrastructure.Access in 'infrastructure\RhemAliceFood.Infrastructure.Access.pas',
  RhemAliceFood.Api.Common in 'api\RhemAliceFood.Api.Common.pas',
  RhemAliceFood.Api.Records in 'api\RhemAliceFood.Api.Records.pas',
  RhemAliceFood.Api.Access in 'api\RhemAliceFood.Api.Access.pas',
  RhemAliceFood.Application.Persistence in 'application\RhemAliceFood.Application.Persistence.pas',
  RhemAliceFood.Application.Security in 'application\RhemAliceFood.Application.Security.pas',
  RhemAliceFood.Infrastructure.Sodium in 'infrastructure\RhemAliceFood.Infrastructure.Sodium.pas',
  RhemAliceFood.Infrastructure.Identity in 'infrastructure\RhemAliceFood.Infrastructure.Identity.pas',
  RhemAliceFood.Infrastructure.Database in 'infrastructure\RhemAliceFood.Infrastructure.Database.pas',
  RhemAliceFood.Infrastructure.Migrations in 'infrastructure\RhemAliceFood.Infrastructure.Migrations.pas',
  RhemAliceFood.Infrastructure.Schema in 'infrastructure\RhemAliceFood.Infrastructure.Schema.pas',
  RhemAliceFood.ApiServer in 'api\RhemAliceFood.ApiServer.pas';

function ReadApiPort: Word;
var
  PortText: string;
  PortValue: Integer;
begin
  PortText := GetEnvironmentVariable('RHEMALICE_FOOD_API_PORT');
  if PortText = '' then
    Exit(8090);

  if not TryStrToInt(PortText, PortValue) or
    (PortValue < 1) or (PortValue > High(Word)) then
    raise EConvertError.Create(
      'RHEMALICE_FOOD_API_PORT deve ser um numero entre 1 e 65535.');

  Result := PortValue;
end;

var
  ApiServer: TRhemAliceFoodApiServer;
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
    ApiServer := TRhemAliceFoodApiServer.Create(Port, SecurityFactory, OrganizationFactory,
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
