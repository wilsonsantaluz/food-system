program RhemAliceFood.Tests;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  RhemAliceFood.Domain.Core.Exceptions in '..\..\src\delphi\Domain\Core\RhemAliceFood.Domain.Core.Exceptions.pas',
  RhemAliceFood.Domain.Core.EntityId in '..\..\src\delphi\Domain\Core\RhemAliceFood.Domain.Core.EntityId.pas',
  RhemAliceFood.Domain.Core.DisplayName in '..\..\src\delphi\Domain\Core\RhemAliceFood.Domain.Core.DisplayName.pas',
  RhemAliceFood.Domain.Core.Cnpj in '..\..\src\delphi\Domain\Core\RhemAliceFood.Domain.Core.Cnpj.pas',
  RhemAliceFood.Domain.Core.Repositories in '..\..\src\delphi\Domain\Core\RhemAliceFood.Domain.Core.Repositories.pas',
  RhemAliceFood.Domain.Core.Formats in '..\..\src\delphi\Domain\Core\RhemAliceFood.Domain.Core.Formats.pas',
  RhemAliceFood.Domain.Core.Entity in '..\..\src\delphi\Domain\Core\RhemAliceFood.Domain.Core.Entity.pas',
  RhemAliceFood.Domain.People.Account in '..\..\src\delphi\Domain\Entities\People\RhemAliceFood.Domain.People.Account.pas',
  RhemAliceFood.Domain.People.Customer in '..\..\src\delphi\Domain\Entities\People\RhemAliceFood.Domain.People.Customer.pas',
  RhemAliceFood.Domain.People.Supplier in '..\..\src\delphi\Domain\Entities\People\RhemAliceFood.Domain.People.Supplier.pas',
  RhemAliceFood.Domain.People.Repositories in '..\..\src\delphi\Domain\Repositories\People\RhemAliceFood.Domain.People.Repositories.pas',
  RhemAliceFood.Application.Core.Service in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Service.pas',
  RhemAliceFood.Application.People.Dtos in '..\..\src\delphi\Application\Services\People\RhemAliceFood.Application.People.Dtos.pas',
  RhemAliceFood.Application.People.Mappers in '..\..\src\delphi\Application\Services\People\RhemAliceFood.Application.People.Mappers.pas',
  RhemAliceFood.Application.People.CustomerService in '..\..\src\delphi\Application\Services\People\RhemAliceFood.Application.People.CustomerService.pas',
  RhemAliceFood.Application.People.SupplierService in '..\..\src\delphi\Application\Services\People\RhemAliceFood.Application.People.SupplierService.pas',
  RhemAliceFood.Application.People.ReceiveCustomerPayment in '..\..\src\delphi\Application\UseCases\People\RhemAliceFood.Application.People.ReceiveCustomerPayment.pas',
  RhemAliceFood.Infrastructure.People.Repositories in '..\..\src\delphi\Infrastructure\Repositories\People\RhemAliceFood.Infrastructure.People.Repositories.pas',
  RhemAliceFood.Infrastructure.People.CustomerLedger in '..\..\src\delphi\Infrastructure\Repositories\People\RhemAliceFood.Infrastructure.People.CustomerLedger.pas',
  RhemAliceFood.Domain.Operations.DeploymentRules in '..\..\src\delphi\Domain\Operations\RhemAliceFood.Domain.Operations.DeploymentRules.pas',
  RhemAliceFood.Application.Core.UnitOfWork in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.UnitOfWork.pas',
  RhemAliceFood.Application.Audit.Ports in '..\..\src\delphi\Application\Audit\RhemAliceFood.Application.Audit.Ports.pas',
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
  RhemAliceFood.Infrastructure.Core.Database in '..\..\src\delphi\Infrastructure\Core\RhemAliceFood.Infrastructure.Core.Database.pas',
  RhemAliceFood.Infrastructure.Core.AppDbContext in '..\..\src\delphi\Infrastructure\Core\RhemAliceFood.Infrastructure.Core.AppDbContext.pas',
  RhemAliceFood.Infrastructure.Migrations.Runner in '..\..\src\delphi\Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Runner.pas',
  RhemAliceFood.Infrastructure.Migrations.Schema in '..\..\src\delphi\Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Schema.pas',
  RhemAliceFood.Infrastructure.Core.TrysilRepository in '..\..\src\delphi\Infrastructure\Core\RhemAliceFood.Infrastructure.Core.TrysilRepository.pas',
  RhemAliceFood.Infrastructure.Audit.Log in '..\..\src\delphi\Infrastructure\Audit\RhemAliceFood.Infrastructure.Audit.Log.pas',
  RhemAliceFood.Infrastructure.Identity.Repository in '..\..\src\delphi\Infrastructure\Identity\RhemAliceFood.Infrastructure.Identity.Repository.pas',
  RhemAliceFood.Infrastructure.Security.Sodium in '..\..\src\delphi\Infrastructure\Security\RhemAliceFood.Infrastructure.Security.Sodium.pas',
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
  RhemAliceFood.OrderTabs.Tests in 'RhemAliceFood.OrderTabs.Tests.pas',
  RhemAliceFood.TableTabs.Tests in 'RhemAliceFood.TableTabs.Tests.pas',
  RhemAliceFood.FiscalRules.Tests in 'RhemAliceFood.FiscalRules.Tests.pas',
  RhemAliceFood.Setup.Release in '..\..\src\delphi\setup\RhemAliceFood.Setup.Release.pas',
  RhemAliceFood.Setup.Tests in 'RhemAliceFood.Setup.Tests.pas',
  RhemAliceFood.Setup.Completion in '..\..\src\delphi\setup\RhemAliceFood.Setup.Completion.pas',
  RhemAliceFood.Domain.Core.Listing in '..\..\src\delphi\Domain\Core\RhemAliceFood.Domain.Core.Listing.pas',
  RhemAliceFood.Domain.Core.Validation in '..\..\src\delphi\Domain\Core\RhemAliceFood.Domain.Core.Validation.pas',
  RhemAliceFood.Application.Core.Scopes in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Scopes.pas',
  RhemAliceFood.Application.Core.Transactions in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Transactions.pas',
  RhemAliceFood.RegistryFakes in 'RhemAliceFood.RegistryFakes.pas',
  RhemAliceFood.Floor.Tests in 'RhemAliceFood.Floor.Tests.pas',
  RhemAliceFood.Catalog.Tests in 'RhemAliceFood.Catalog.Tests.pas',
  RhemAliceFood.Terminals.Tests in 'RhemAliceFood.Terminals.Tests.pas',
  RhemAliceFood.Domain.Financial.CashRules in '..\..\src\delphi\Domain\Entities\Financial\RhemAliceFood.Domain.Financial.CashRules.pas',
  RhemAliceFood.Domain.Dashboard.SalesRules in '..\..\src\delphi\Domain\Entities\Dashboard\RhemAliceFood.Domain.Dashboard.SalesRules.pas',
  RhemAliceFood.Application.Core.Dto in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Dto.pas',
  RhemAliceFood.Application.Core.RecordService in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.RecordService.pas',
  RhemAliceFood.Application.Floor.Services in '..\..\src\delphi\Application\Services\Floor\RhemAliceFood.Application.Floor.Services.pas',
  RhemAliceFood.Domain.Floor.Entities in '..\..\src\delphi\Domain\Entities\Floor\RhemAliceFood.Domain.Floor.Entities.pas',
  RhemAliceFood.Application.Catalog.Services in '..\..\src\delphi\Application\Services\Catalog\RhemAliceFood.Application.Catalog.Services.pas',
  RhemAliceFood.Domain.Catalog.Entities in '..\..\src\delphi\Domain\Entities\Catalog\RhemAliceFood.Domain.Catalog.Entities.pas',
  RhemAliceFood.Domain.Catalog.ImageRules in '..\..\src\delphi\Domain\Entities\Catalog\RhemAliceFood.Domain.Catalog.ImageRules.pas',
  RhemAliceFood.Domain.Catalog.OptionRules in '..\..\src\delphi\Domain\Entities\Catalog\RhemAliceFood.Domain.Catalog.OptionRules.pas',
  RhemAliceFood.Domain.Catalog.Views in '..\..\src\delphi\Domain\Entities\Catalog\RhemAliceFood.Domain.Catalog.Views.pas',
  RhemAliceFood.Application.Stock.Ports in '..\..\src\delphi\Application\Services\Stock\RhemAliceFood.Application.Stock.Ports.pas',
  RhemAliceFood.Application.Stock.Services in '..\..\src\delphi\Application\Services\Stock\RhemAliceFood.Application.Stock.Services.pas',
  RhemAliceFood.Domain.Stock.Entities in '..\..\src\delphi\Domain\Entities\Stock\RhemAliceFood.Domain.Stock.Entities.pas',
  RhemAliceFood.Domain.Stock.NfeRules in '..\..\src\delphi\Domain\Entities\Stock\RhemAliceFood.Domain.Stock.NfeRules.pas',
  RhemAliceFood.Domain.Stock.Rules in '..\..\src\delphi\Domain\Entities\Stock\RhemAliceFood.Domain.Stock.Rules.pas',
  RhemAliceFood.Domain.Fiscal.Rules in '..\..\src\delphi\Domain\Entities\Fiscal\RhemAliceFood.Domain.Fiscal.Rules.pas',
  RhemAliceFood.Domain.SelfService.TerminalRules in '..\..\src\delphi\Domain\Entities\SelfService\RhemAliceFood.Domain.SelfService.TerminalRules.pas',
  RhemAliceFood.Domain.Production.Rules in '..\..\src\delphi\Domain\Entities\Production\RhemAliceFood.Domain.Production.Rules.pas',
  RhemAliceFood.Domain.Orders.DeliveryRules in '..\..\src\delphi\Domain\Entities\Orders\RhemAliceFood.Domain.Orders.DeliveryRules.pas',
  RhemAliceFood.Domain.Orders.Entities in '..\..\src\delphi\Domain\Entities\Orders\RhemAliceFood.Domain.Orders.Entities.pas',
  RhemAliceFood.Domain.Orders.Rules in '..\..\src\delphi\Domain\Entities\Orders\RhemAliceFood.Domain.Orders.Rules.pas',
  RhemAliceFood.Domain.Printing.Rules in '..\..\src\delphi\Domain\Entities\Printing\RhemAliceFood.Domain.Printing.Rules.pas',
  RhemAliceFood.Application.Roles.PermissionRules in '..\..\src\delphi\Application\Services\Roles\RhemAliceFood.Application.Roles.PermissionRules.pas',
  RhemAliceFood.Application.Roles.Ports in '..\..\src\delphi\Application\Services\Roles\RhemAliceFood.Application.Roles.Ports.pas',
  RhemAliceFood.Application.Roles.Services in '..\..\src\delphi\Application\Services\Roles\RhemAliceFood.Application.Roles.Services.pas',
  RhemAliceFood.Application.Roles.Types in '..\..\src\delphi\Application\Services\Roles\RhemAliceFood.Application.Roles.Types.pas',
  RhemAliceFood.Domain.Organization.Company in '..\..\src\delphi\Domain\Entities\Organization\RhemAliceFood.Domain.Organization.Company.pas',
  RhemAliceFood.Domain.Organization.CompanyRepository in '..\..\src\delphi\Domain\Entities\Organization\RhemAliceFood.Domain.Organization.CompanyRepository.pas',
  RhemAliceFood.Domain.Organization.EconomicGroup in '..\..\src\delphi\Domain\Entities\Organization\RhemAliceFood.Domain.Organization.EconomicGroup.pas',
  RhemAliceFood.Domain.Organization.EconomicGroupRepository in '..\..\src\delphi\Domain\Entities\Organization\RhemAliceFood.Domain.Organization.EconomicGroupRepository.pas',
  RhemAliceFood.Domain.Organization.Establishment in '..\..\src\delphi\Domain\Entities\Organization\RhemAliceFood.Domain.Organization.Establishment.pas',
  RhemAliceFood.Domain.Organization.EstablishmentRepository in '..\..\src\delphi\Domain\Entities\Organization\RhemAliceFood.Domain.Organization.EstablishmentRepository.pas',
  RhemAliceFood.Infrastructure.Organization.CompanyRepository in '..\..\src\delphi\Infrastructure\Repositories\Organization\RhemAliceFood.Infrastructure.Organization.CompanyRepository.pas',
  RhemAliceFood.Infrastructure.Organization.EconomicGroupRepository in '..\..\src\delphi\Infrastructure\Repositories\Organization\RhemAliceFood.Infrastructure.Organization.EconomicGroupRepository.pas',
  RhemAliceFood.Infrastructure.Organization.EstablishmentRepository in '..\..\src\delphi\Infrastructure\Repositories\Organization\RhemAliceFood.Infrastructure.Organization.EstablishmentRepository.pas';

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
