program RhemAliceFood.Tests;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  RhemAliceFood.Domain.Exceptions in '..\..\src\delphi\Domain\Exceptions\RhemAliceFood.Domain.Exceptions.pas',
  RhemAliceFood.Domain.ValueObjects.EntityId in '..\..\src\delphi\Domain\ValueObjects\RhemAliceFood.Domain.ValueObjects.EntityId.pas',
  RhemAliceFood.Domain.ValueObjects.DisplayName in '..\..\src\delphi\Domain\ValueObjects\RhemAliceFood.Domain.ValueObjects.DisplayName.pas',
  RhemAliceFood.Domain.ValueObjects.Cnpj in '..\..\src\delphi\Domain\ValueObjects\RhemAliceFood.Domain.ValueObjects.Cnpj.pas',
  RhemAliceFood.Domain.Entities.EconomicGroup in '..\..\src\delphi\Domain\Entities\RhemAliceFood.Domain.Entities.EconomicGroup.pas',
  RhemAliceFood.Domain.Entities.Company in '..\..\src\delphi\Domain\Entities\RhemAliceFood.Domain.Entities.Company.pas',
  RhemAliceFood.Domain.Entities.Establishment in '..\..\src\delphi\Domain\Entities\RhemAliceFood.Domain.Entities.Establishment.pas',
  RhemAliceFood.Domain.Interfaces.Common in '..\..\src\delphi\Domain\Interfaces\RhemAliceFood.Domain.Interfaces.Common.pas',
  RhemAliceFood.Domain.Interfaces.EconomicGroupRepository in '..\..\src\delphi\Domain\Interfaces\RhemAliceFood.Domain.Interfaces.EconomicGroupRepository.pas',
  RhemAliceFood.Domain.Interfaces.CompanyRepository in '..\..\src\delphi\Domain\Interfaces\RhemAliceFood.Domain.Interfaces.CompanyRepository.pas',
  RhemAliceFood.Domain.Interfaces.EstablishmentRepository in '..\..\src\delphi\Domain\Interfaces\RhemAliceFood.Domain.Interfaces.EstablishmentRepository.pas',
  RhemAliceFood.Domain.Rules.Resources in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Resources.pas',
  RhemAliceFood.Domain.Rules.Images in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Images.pas',
  RhemAliceFood.Domain.Rules.Cash in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Cash.pas',
  RhemAliceFood.Domain.Rules.Orders in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Orders.pas',
  RhemAliceFood.Domain.Customers.Account in '..\..\src\delphi\Domain\Customers\RhemAliceFood.Domain.Customers.Account.pas',
  RhemAliceFood.Domain.Rules.Delivery in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Delivery.pas',
  RhemAliceFood.Domain.Rules.Options in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Options.pas',
  RhemAliceFood.Domain.Rules.Printing in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Printing.pas',
  RhemAliceFood.Domain.Rules.Stock in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Stock.pas',
  RhemAliceFood.Domain.Rules.Reports in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Reports.pas',
  RhemAliceFood.Domain.Rules.Nfe in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Nfe.pas',
  RhemAliceFood.Domain.Rules.Fiscal in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Fiscal.pas',
  RhemAliceFood.Domain.Rules.Terminals in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Terminals.pas',
  RhemAliceFood.Domain.Rules.Deployment in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Deployment.pas',
  RhemAliceFood.Application.Core.UnitOfWork in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.UnitOfWork.pas',
  RhemAliceFood.Application.Interfaces.OrganizationAccess in '..\..\src\delphi\Application\Interfaces\RhemAliceFood.Application.Interfaces.OrganizationAccess.pas',
  RhemAliceFood.Application.Interfaces.AuditLog in '..\..\src\delphi\Application\Interfaces\RhemAliceFood.Application.Interfaces.AuditLog.pas',
  RhemAliceFood.Application.DTOs.Organization in '..\..\src\delphi\Application\DTOs\RhemAliceFood.Application.DTOs.Organization.pas',
  RhemAliceFood.Application.Core.Errors in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Errors.pas',
  RhemAliceFood.Application.Core.Access in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Access.pas',
  RhemAliceFood.Application.Core.Random in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Random.pas',
  RhemAliceFood.Application.Services.Security in '..\..\src\delphi\Application\Services\RhemAliceFood.Application.Services.Security.pas',
  RhemAliceFood.Application.Services.Records in '..\..\src\delphi\Application\Services\RhemAliceFood.Application.Services.Records.pas',
  RhemAliceFood.Application.Services.Stock in '..\..\src\delphi\Application\Services\RhemAliceFood.Application.Services.Stock.pas',
  RhemAliceFood.Application.Services.Organization in '..\..\src\delphi\Application\Services\RhemAliceFood.Application.Services.Organization.pas',
  RhemAliceFood.Infrastructure.Context.Database in '..\..\src\delphi\Infrastructure\Context\RhemAliceFood.Infrastructure.Context.Database.pas',
  RhemAliceFood.Infrastructure.Context.AppDbContext in '..\..\src\delphi\Infrastructure\Context\RhemAliceFood.Infrastructure.Context.AppDbContext.pas',
  RhemAliceFood.Infrastructure.Migrations.Runner in '..\..\src\delphi\Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Runner.pas',
  RhemAliceFood.Infrastructure.Migrations.Schema in '..\..\src\delphi\Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Schema.pas',
  RhemAliceFood.Infrastructure.Repositories.Base in '..\..\src\delphi\Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Base.pas',
  RhemAliceFood.Infrastructure.Repositories.EconomicGroup in '..\..\src\delphi\Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.EconomicGroup.pas',
  RhemAliceFood.Infrastructure.Repositories.Company in '..\..\src\delphi\Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Company.pas',
  RhemAliceFood.Infrastructure.Repositories.Establishment in '..\..\src\delphi\Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Establishment.pas',
  RhemAliceFood.Infrastructure.Repositories.Audit in '..\..\src\delphi\Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Audit.pas',
  RhemAliceFood.Infrastructure.Repositories.Identity in '..\..\src\delphi\Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Identity.pas',
  RhemAliceFood.Infrastructure.Security.Sodium in '..\..\src\delphi\Infrastructure\Security\RhemAliceFood.Infrastructure.Security.Sodium.pas',
  RhemAliceFood.Infrastructure.Security.OrganizationAccess in '..\..\src\delphi\Infrastructure\Security\RhemAliceFood.Infrastructure.Security.OrganizationAccess.pas',
  RhemAliceFood.Identity.Tests in 'RhemAliceFood.Identity.Tests.pas',
  RhemAliceFood.Crypto.Tests in 'RhemAliceFood.Crypto.Tests.pas',
  RhemAliceFood.Organization.Tests in 'RhemAliceFood.Organization.Tests.pas',
  RhemAliceFood.OrganizationRepository.Tests in 'RhemAliceFood.OrganizationRepository.Tests.pas',
  RhemAliceFood.Persistence.Tests in 'RhemAliceFood.Persistence.Tests.pas',
  RhemAliceFood.Resources.Tests in 'RhemAliceFood.Resources.Tests.pas',
  RhemAliceFood.Cash.Tests in 'RhemAliceFood.Cash.Tests.pas',
  RhemAliceFood.Customers.Tests in 'RhemAliceFood.Customers.Tests.pas',
  RhemAliceFood.CustomerRegistry.Tests in 'RhemAliceFood.CustomerRegistry.Tests.pas',
  RhemAliceFood.Delivery.Tests in 'RhemAliceFood.Delivery.Tests.pas',
  RhemAliceFood.Options.Tests in 'RhemAliceFood.Options.Tests.pas',
  RhemAliceFood.Printing.Tests in 'RhemAliceFood.Printing.Tests.pas',
  RhemAliceFood.Production.Tests in 'RhemAliceFood.Production.Tests.pas',
  RhemAliceFood.Stock.Tests in 'RhemAliceFood.Stock.Tests.pas',
  RhemAliceFood.Reports.Tests in 'RhemAliceFood.Reports.Tests.pas',
  RhemAliceFood.StockNfe.Tests in 'RhemAliceFood.StockNfe.Tests.pas',
  RhemAliceFood.StockInventory.Tests in 'RhemAliceFood.StockInventory.Tests.pas',
  RhemAliceFood.Split.Tests in 'RhemAliceFood.Split.Tests.pas',
  RhemAliceFood.FiscalRules.Tests in 'RhemAliceFood.FiscalRules.Tests.pas',
  RhemAliceFood.Setup.Release in '..\..\src\delphi\setup\RhemAliceFood.Setup.Release.pas',
  RhemAliceFood.Setup.Tests in 'RhemAliceFood.Setup.Tests.pas',
  RhemAliceFood.Setup.Completion in '..\..\src\delphi\setup\RhemAliceFood.Setup.Completion.pas',
  RhemAliceFood.Terminals.Tests in 'RhemAliceFood.Terminals.Tests.pas';

var
  Runner: ITestRunner;
  Results: IRunResults;
begin
  try
    TDUnitX.CheckCommandLine;
    Runner := TDUnitX.CreateRunner;
    Runner.UseRTTI := True;
    Runner.AddLogger(TDUnitXConsoleLogger.Create);
    Results := Runner.Execute;
    if not Results.AllPassed then
      ExitCode := 1;
  except
    on E: Exception do
    begin
      WriteLn(ErrOutput, E.ClassName + ': ' + E.Message);
      ExitCode := 1;
    end;
  end;
end.
