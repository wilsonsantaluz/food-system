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
  RhemAliceFood.Domain.Organization.EconomicGroup in '..\..\src\delphi\Domain\Organization\RhemAliceFood.Domain.Organization.EconomicGroup.pas',
  RhemAliceFood.Domain.Organization.Company in '..\..\src\delphi\Domain\Organization\RhemAliceFood.Domain.Organization.Company.pas',
  RhemAliceFood.Domain.Organization.Establishment in '..\..\src\delphi\Domain\Organization\RhemAliceFood.Domain.Organization.Establishment.pas',
  RhemAliceFood.Domain.Interfaces.Common in '..\..\src\delphi\Domain\Interfaces\RhemAliceFood.Domain.Interfaces.Common.pas',
  RhemAliceFood.Domain.Organization.EconomicGroupRepository in '..\..\src\delphi\Domain\Organization\RhemAliceFood.Domain.Organization.EconomicGroupRepository.pas',
  RhemAliceFood.Domain.Organization.CompanyRepository in '..\..\src\delphi\Domain\Organization\RhemAliceFood.Domain.Organization.CompanyRepository.pas',
  RhemAliceFood.Domain.Organization.EstablishmentRepository in '..\..\src\delphi\Domain\Organization\RhemAliceFood.Domain.Organization.EstablishmentRepository.pas',
  RhemAliceFood.Domain.Rules.Resources in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Resources.pas',
  RhemAliceFood.Domain.Rules.Images in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Images.pas',
  RhemAliceFood.Domain.Rules.Cash in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Cash.pas',
  RhemAliceFood.Domain.Rules.Orders in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Orders.pas',
  RhemAliceFood.Domain.Customers.Account in '..\..\src\delphi\Domain\Customers\RhemAliceFood.Domain.Customers.Account.pas',
  RhemAliceFood.Domain.Rules.Delivery in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Delivery.pas',
  RhemAliceFood.Domain.Rules.Options in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Options.pas',
  RhemAliceFood.Domain.Rules.Printing in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Printing.pas',
  RhemAliceFood.Domain.Rules.Stock in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Stock.pas',
  RhemAliceFood.Domain.Reports.SalesRules in '..\..\src\delphi\Domain\Reports\RhemAliceFood.Domain.Reports.SalesRules.pas',
  RhemAliceFood.Domain.Rules.Nfe in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Nfe.pas',
  RhemAliceFood.Domain.Rules.Fiscal in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Fiscal.pas',
  RhemAliceFood.Domain.Rules.Terminals in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Terminals.pas',
  RhemAliceFood.Domain.Rules.Deployment in '..\..\src\delphi\Domain\Rules\RhemAliceFood.Domain.Rules.Deployment.pas',
  RhemAliceFood.Application.Core.UnitOfWork in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.UnitOfWork.pas',
  RhemAliceFood.Application.Organization.Ports in '..\..\src\delphi\Application\Organization\RhemAliceFood.Application.Organization.Ports.pas',
  RhemAliceFood.Application.Audit.Ports in '..\..\src\delphi\Application\Audit\RhemAliceFood.Application.Audit.Ports.pas',
  RhemAliceFood.Application.Organization.Types in '..\..\src\delphi\Application\Organization\RhemAliceFood.Application.Organization.Types.pas',
  RhemAliceFood.Application.Core.Errors in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Errors.pas',
  RhemAliceFood.Application.Core.Access in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Access.pas',
  RhemAliceFood.Application.Core.Random in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Random.pas',
  RhemAliceFood.Application.Identity.AuthenticateSession in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.AuthenticateSession.pas',
  RhemAliceFood.Application.Identity.BootstrapAdministrator in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.BootstrapAdministrator.pas',
  RhemAliceFood.Application.Identity.Credentials in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.Credentials.pas',
  RhemAliceFood.Application.Identity.Ports in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.Ports.pas',
  RhemAliceFood.Application.Identity.RecoverAdministrator in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.RecoverAdministrator.pas',
  RhemAliceFood.Application.Identity.SignIn in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.SignIn.pas',
  RhemAliceFood.Application.Identity.SignOut in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.SignOut.pas',
  RhemAliceFood.Application.Identity.Types in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.Types.pas',
  RhemAliceFood.Application.Services.Records in '..\..\src\delphi\Application\Services\RhemAliceFood.Application.Services.Records.pas',
  RhemAliceFood.Application.Services.Stock in '..\..\src\delphi\Application\Services\RhemAliceFood.Application.Services.Stock.pas',
  RhemAliceFood.Application.Organization.CreateOrganization in '..\..\src\delphi\Application\Organization\RhemAliceFood.Application.Organization.CreateOrganization.pas',
  RhemAliceFood.Application.Organization.GetOrganization in '..\..\src\delphi\Application\Organization\RhemAliceFood.Application.Organization.GetOrganization.pas',
  RhemAliceFood.Application.Organization.ListOrganizations in '..\..\src\delphi\Application\Organization\RhemAliceFood.Application.Organization.ListOrganizations.pas',
  RhemAliceFood.Application.Organization.UpdateOrganization in '..\..\src\delphi\Application\Organization\RhemAliceFood.Application.Organization.UpdateOrganization.pas',
  RhemAliceFood.Application.Organization.UseCase in '..\..\src\delphi\Application\Organization\RhemAliceFood.Application.Organization.UseCase.pas',
  RhemAliceFood.Application.Organization.Views in '..\..\src\delphi\Application\Organization\RhemAliceFood.Application.Organization.Views.pas',
  RhemAliceFood.Infrastructure.Context.Database in '..\..\src\delphi\Infrastructure\Context\RhemAliceFood.Infrastructure.Context.Database.pas',
  RhemAliceFood.Infrastructure.Context.AppDbContext in '..\..\src\delphi\Infrastructure\Context\RhemAliceFood.Infrastructure.Context.AppDbContext.pas',
  RhemAliceFood.Infrastructure.Migrations.Runner in '..\..\src\delphi\Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Runner.pas',
  RhemAliceFood.Infrastructure.Migrations.Schema in '..\..\src\delphi\Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Schema.pas',
  RhemAliceFood.Infrastructure.Repositories.Base in '..\..\src\delphi\Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Base.pas',
  RhemAliceFood.Infrastructure.Organization.EconomicGroupRepository in '..\..\src\delphi\Infrastructure\Organization\RhemAliceFood.Infrastructure.Organization.EconomicGroupRepository.pas',
  RhemAliceFood.Infrastructure.Organization.CompanyRepository in '..\..\src\delphi\Infrastructure\Organization\RhemAliceFood.Infrastructure.Organization.CompanyRepository.pas',
  RhemAliceFood.Infrastructure.Organization.EstablishmentRepository in '..\..\src\delphi\Infrastructure\Organization\RhemAliceFood.Infrastructure.Organization.EstablishmentRepository.pas',
  RhemAliceFood.Infrastructure.Audit.Log in '..\..\src\delphi\Infrastructure\Audit\RhemAliceFood.Infrastructure.Audit.Log.pas',
  RhemAliceFood.Infrastructure.Identity.Repository in '..\..\src\delphi\Infrastructure\Identity\RhemAliceFood.Infrastructure.Identity.Repository.pas',
  RhemAliceFood.Infrastructure.Security.Sodium in '..\..\src\delphi\Infrastructure\Security\RhemAliceFood.Infrastructure.Security.Sodium.pas',
  RhemAliceFood.Infrastructure.Organization.Access in '..\..\src\delphi\Infrastructure\Organization\RhemAliceFood.Infrastructure.Organization.Access.pas',
  RhemAliceFood.Identity.Tests in 'RhemAliceFood.Identity.Tests.pas',
  RhemAliceFood.Roles.Tests in 'RhemAliceFood.Roles.Tests.pas',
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
  RhemAliceFood.Domain.Core.Listing in '..\..\src\delphi\Domain\Core\RhemAliceFood.Domain.Core.Listing.pas',
  RhemAliceFood.Domain.Core.Validation in '..\..\src\delphi\Domain\Core\RhemAliceFood.Domain.Core.Validation.pas',
  RhemAliceFood.Application.Core.Scopes in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Scopes.pas',
  RhemAliceFood.Application.Core.Transactions in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Transactions.pas',
  RhemAliceFood.Application.Core.ScopedUseCase in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.ScopedUseCase.pas',
  RhemAliceFood.Domain.Floor.DiningTable in '..\..\src\delphi\Domain\Floor\RhemAliceFood.Domain.Floor.DiningTable.pas',
  RhemAliceFood.Application.Floor.DiningTablePorts in '..\..\src\delphi\Application\Floor\RhemAliceFood.Application.Floor.DiningTablePorts.pas',
  RhemAliceFood.Application.Floor.CreateDiningTable in '..\..\src\delphi\Application\Floor\RhemAliceFood.Application.Floor.CreateDiningTable.pas',
  RhemAliceFood.Application.Floor.UpdateDiningTable in '..\..\src\delphi\Application\Floor\RhemAliceFood.Application.Floor.UpdateDiningTable.pas',
  RhemAliceFood.RegistryFakes in 'RhemAliceFood.RegistryFakes.pas',
  RhemAliceFood.Floor.Tests in 'RhemAliceFood.Floor.Tests.pas',
  RhemAliceFood.Domain.Catalog.Views in '..\..\src\delphi\Domain\Catalog\RhemAliceFood.Domain.Catalog.Views.pas',
  RhemAliceFood.Domain.Catalog.Price in '..\..\src\delphi\Domain\Catalog\RhemAliceFood.Domain.Catalog.Price.pas',
  RhemAliceFood.Domain.Catalog.UnitOfMeasure in '..\..\src\delphi\Domain\Catalog\RhemAliceFood.Domain.Catalog.UnitOfMeasure.pas',
  RhemAliceFood.Domain.Catalog.OptionGroup in '..\..\src\delphi\Domain\Catalog\RhemAliceFood.Domain.Catalog.OptionGroup.pas',
  RhemAliceFood.Application.Catalog.PricePorts in '..\..\src\delphi\Application\Catalog\RhemAliceFood.Application.Catalog.PricePorts.pas',
  RhemAliceFood.Application.Catalog.CreatePrice in '..\..\src\delphi\Application\Catalog\RhemAliceFood.Application.Catalog.CreatePrice.pas',
  RhemAliceFood.Catalog.Tests in 'RhemAliceFood.Catalog.Tests.pas',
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
