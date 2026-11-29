program RhemAliceFood.Server;

// Equivalente ao Program.cs: lê a configuração, aplica as migrações versionadas,
// monta o grafo pela Composition Root (Bootstrap) e inicia a API local.

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.IOUtils,
  RhemAliceFood.Domain.Exceptions in 'Domain\Exceptions\RhemAliceFood.Domain.Exceptions.pas',
  RhemAliceFood.Domain.ValueObjects.EntityId in 'Domain\ValueObjects\RhemAliceFood.Domain.ValueObjects.EntityId.pas',
  RhemAliceFood.Domain.ValueObjects.DisplayName in 'Domain\ValueObjects\RhemAliceFood.Domain.ValueObjects.DisplayName.pas',
  RhemAliceFood.Domain.ValueObjects.Cnpj in 'Domain\ValueObjects\RhemAliceFood.Domain.ValueObjects.Cnpj.pas',
  RhemAliceFood.Domain.Entities.EconomicGroup in 'Domain\Entities\RhemAliceFood.Domain.Entities.EconomicGroup.pas',
  RhemAliceFood.Domain.Entities.Company in 'Domain\Entities\RhemAliceFood.Domain.Entities.Company.pas',
  RhemAliceFood.Domain.Entities.Establishment in 'Domain\Entities\RhemAliceFood.Domain.Entities.Establishment.pas',
  RhemAliceFood.Domain.Interfaces.Common in 'Domain\Interfaces\RhemAliceFood.Domain.Interfaces.Common.pas',
  RhemAliceFood.Domain.Interfaces.EconomicGroupRepository in 'Domain\Interfaces\RhemAliceFood.Domain.Interfaces.EconomicGroupRepository.pas',
  RhemAliceFood.Domain.Interfaces.CompanyRepository in 'Domain\Interfaces\RhemAliceFood.Domain.Interfaces.CompanyRepository.pas',
  RhemAliceFood.Domain.Interfaces.EstablishmentRepository in 'Domain\Interfaces\RhemAliceFood.Domain.Interfaces.EstablishmentRepository.pas',
  RhemAliceFood.Domain.Rules.Resources in 'Domain\Rules\RhemAliceFood.Domain.Rules.Resources.pas',
  RhemAliceFood.Domain.Rules.Images in 'Domain\Rules\RhemAliceFood.Domain.Rules.Images.pas',
  RhemAliceFood.Application.Interfaces.UnitOfWork in 'Application\Interfaces\RhemAliceFood.Application.Interfaces.UnitOfWork.pas',
  RhemAliceFood.Application.Interfaces.OrganizationAccess in 'Application\Interfaces\RhemAliceFood.Application.Interfaces.OrganizationAccess.pas',
  RhemAliceFood.Application.Interfaces.AuditLog in 'Application\Interfaces\RhemAliceFood.Application.Interfaces.AuditLog.pas',
  RhemAliceFood.Application.DTOs.Organization in 'Application\DTOs\RhemAliceFood.Application.DTOs.Organization.pas',
  RhemAliceFood.Application.Services.Security in 'Application\Services\RhemAliceFood.Application.Services.Security.pas',
  RhemAliceFood.Application.Services.Organization in 'Application\Services\RhemAliceFood.Application.Services.Organization.pas',
  RhemAliceFood.Application.Services.Access in 'Application\Services\RhemAliceFood.Application.Services.Access.pas',
  RhemAliceFood.Application.Services.Records in 'Application\Services\RhemAliceFood.Application.Services.Records.pas',
  RhemAliceFood.Infrastructure.Context.Database in 'Infrastructure\Context\RhemAliceFood.Infrastructure.Context.Database.pas',
  RhemAliceFood.Infrastructure.Context.AppDbContext in 'Infrastructure\Context\RhemAliceFood.Infrastructure.Context.AppDbContext.pas',
  RhemAliceFood.Infrastructure.Migrations.Runner in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Runner.pas',
  RhemAliceFood.Infrastructure.Migrations.Schema in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Schema.pas',
  RhemAliceFood.Infrastructure.Repositories.Base in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Base.pas',
  RhemAliceFood.Infrastructure.Repositories.EconomicGroup in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.EconomicGroup.pas',
  RhemAliceFood.Infrastructure.Repositories.Company in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Company.pas',
  RhemAliceFood.Infrastructure.Repositories.Establishment in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Establishment.pas',
  RhemAliceFood.Infrastructure.Repositories.Audit in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Audit.pas',
  RhemAliceFood.Infrastructure.Repositories.Identity in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Identity.pas',
  RhemAliceFood.Infrastructure.Repositories.Access in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Access.pas',
  RhemAliceFood.Infrastructure.Repositories.Records in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Records.pas',
  RhemAliceFood.Infrastructure.Security.Sodium in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.Sodium.pas',
  RhemAliceFood.Infrastructure.Security.OrganizationAccess in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.OrganizationAccess.pas',
  RhemAliceFood.Api.Common in 'Api\RhemAliceFood.Api.Common.pas',
  RhemAliceFood.Api.Controllers.Base in 'Api\Controllers\RhemAliceFood.Api.Controllers.Base.pas',
  RhemAliceFood.Api.Controllers.Organization in 'Api\Controllers\RhemAliceFood.Api.Controllers.Organization.pas',
  RhemAliceFood.Api.Controllers.EconomicGroups in 'Api\Controllers\RhemAliceFood.Api.Controllers.EconomicGroups.pas',
  RhemAliceFood.Api.Controllers.Companies in 'Api\Controllers\RhemAliceFood.Api.Controllers.Companies.pas',
  RhemAliceFood.Api.Controllers.Establishments in 'Api\Controllers\RhemAliceFood.Api.Controllers.Establishments.pas',
  RhemAliceFood.Api.Controllers.Access in 'Api\Controllers\RhemAliceFood.Api.Controllers.Access.pas',
  RhemAliceFood.Api.Controllers.Records in 'Api\Controllers\RhemAliceFood.Api.Controllers.Records.pas',
  RhemAliceFood.Api.Controllers.Sessions in 'Api\Controllers\RhemAliceFood.Api.Controllers.Sessions.pas',
  RhemAliceFood.Api.Server in 'Api\RhemAliceFood.Api.Server.pas',
  RhemAliceFood.Bootstrap.Security in 'Bootstrap\RhemAliceFood.Bootstrap.Security.pas',
  RhemAliceFood.Bootstrap.DependencyInjection in 'Bootstrap\RhemAliceFood.Bootstrap.DependencyInjection.pas';

function ReadApiPort: Word;
var
  PortText: string;
  PortValue: Integer;
begin
  PortText := GetEnvironmentVariable('RHEMALICE_FOOD_API_PORT');
  if PortText = '' then
    Exit(8090);
  if not TryStrToInt(PortText, PortValue) or (PortValue < 1) or (PortValue > High(Word)) then
    raise EConvertError.Create('RHEMALICE_FOOD_API_PORT deve ser um numero entre 1 e 65535.');
  Result := PortValue;
end;

var
  Config: TDatabaseConfig;
  Database: TSqliteUnitOfWork;
  Server: TRhemAliceFoodApiServer;
  Port: Word;
begin
  try
    Port := ReadApiPort;
    Config := TDatabaseConfig.FromEnvironment;
    // Migrações versionadas antes de abrir a porta (ADR-0002).
    Database := TSqliteUnitOfWork.Create(Config);
    try
      TMigrationRunner.Apply(Database.Connection, TProductionMigrations.All);
    finally
      Database.Free;
    end;
    Server := TCompositionRoot.CreateApiServer(Port, Config,
      TPath.Combine(ExtractFilePath(ParamStr(0)), 'libsodium.dll'));
    try
      Server.Run;
    finally
      Server.Free;
    end;
  except
    on E: Exception do
    begin
      WriteLn(ErrOutput, E.ClassName + ': ' + E.Message);
      ExitCode := 1;
    end;
  end;
end.
