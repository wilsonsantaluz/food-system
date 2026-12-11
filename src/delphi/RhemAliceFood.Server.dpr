program RhemAliceFood.Server;

// Equivalente ao Program.cs: escolhe o modo de execução e delega ao host compartilhado.
//   RhemAliceFood.Server.exe             modo console (desenvolvimento/debug; Enter encerra)
//   RhemAliceFood.Server.exe --service [nome]   modo serviço do Windows (scripts\install-service.ps1)
// Configuração, migrações, Composition Root, middlewares e controllers são os mesmos.

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils,
  RhemAliceFood.Domain.Core.Exceptions in 'Domain\Core\RhemAliceFood.Domain.Core.Exceptions.pas',
  RhemAliceFood.Domain.Core.EntityId in 'Domain\Core\RhemAliceFood.Domain.Core.EntityId.pas',
  RhemAliceFood.Domain.Core.DisplayName in 'Domain\Core\RhemAliceFood.Domain.Core.DisplayName.pas',
  RhemAliceFood.Domain.Core.Cnpj in 'Domain\Core\RhemAliceFood.Domain.Core.Cnpj.pas',
  RhemAliceFood.Domain.Core.Repositories in 'Domain\Core\RhemAliceFood.Domain.Core.Repositories.pas',
  RhemAliceFood.Domain.Core.Formats in 'Domain\Core\RhemAliceFood.Domain.Core.Formats.pas',
  RhemAliceFood.Domain.Core.Entity in 'Domain\Core\RhemAliceFood.Domain.Core.Entity.pas',
  RhemAliceFood.Domain.People.Account in 'Domain\Entities\People\RhemAliceFood.Domain.People.Account.pas',
  RhemAliceFood.Domain.People.Customer in 'Domain\Entities\People\RhemAliceFood.Domain.People.Customer.pas',
  RhemAliceFood.Domain.People.Supplier in 'Domain\Entities\People\RhemAliceFood.Domain.People.Supplier.pas',
  RhemAliceFood.Domain.People.StaffRole in 'Domain\Entities\People\RhemAliceFood.Domain.People.StaffRole.pas',
  RhemAliceFood.Domain.People.Repositories in 'Domain\Repositories\People\RhemAliceFood.Domain.People.Repositories.pas',
  RhemAliceFood.Application.Core.Service in 'Application\Core\RhemAliceFood.Application.Core.Service.pas',
  RhemAliceFood.Application.People.Dtos in 'Application\Services\People\RhemAliceFood.Application.People.Dtos.pas',
  RhemAliceFood.Application.People.Mappers in 'Application\Services\People\RhemAliceFood.Application.People.Mappers.pas',
  RhemAliceFood.Application.People.CustomerService in 'Application\Services\People\RhemAliceFood.Application.People.CustomerService.pas',
  RhemAliceFood.Application.People.SupplierService in 'Application\Services\People\RhemAliceFood.Application.People.SupplierService.pas',
  RhemAliceFood.Application.People.StaffRoleService in 'Application\Services\People\RhemAliceFood.Application.People.StaffRoleService.pas',
  RhemAliceFood.Application.People.ReceiveCustomerPayment in 'Application\UseCases\People\RhemAliceFood.Application.People.ReceiveCustomerPayment.pas',
  RhemAliceFood.Infrastructure.People.Repositories in 'Infrastructure\Repositories\People\RhemAliceFood.Infrastructure.People.Repositories.pas',
  RhemAliceFood.Infrastructure.People.CustomerLedger in 'Infrastructure\Repositories\People\RhemAliceFood.Infrastructure.People.CustomerLedger.pas',
  RhemAliceFood.Api.Core.Json in 'Api\Core\RhemAliceFood.Api.Core.Json.pas',
  RhemAliceFood.Api.People.Controller in 'Api\Controllers\RhemAliceFood.Api.People.Controller.pas',
  RhemAliceFood.Bootstrap.Services in 'Bootstrap\RhemAliceFood.Bootstrap.Services.pas',
  RhemAliceFood.Domain.Operations.DeploymentRules in 'Domain\Operations\RhemAliceFood.Domain.Operations.DeploymentRules.pas',
  RhemAliceFood.Application.Core.UnitOfWork in 'Application\Core\RhemAliceFood.Application.Core.UnitOfWork.pas',
  RhemAliceFood.Application.Audit.Ports in 'Application\Audit\RhemAliceFood.Application.Audit.Ports.pas',
  RhemAliceFood.Application.Core.ServerLog in 'Application\Core\RhemAliceFood.Application.Core.ServerLog.pas',
  RhemAliceFood.Application.Core.Errors in 'Application\Core\RhemAliceFood.Application.Core.Errors.pas',
  RhemAliceFood.Application.Core.Access in 'Application\Core\RhemAliceFood.Application.Core.Access.pas',
  RhemAliceFood.Application.Core.Random in 'Application\Core\RhemAliceFood.Application.Core.Random.pas',
  RhemAliceFood.Application.Identity.AuthenticateSession in 'Application\Identity\RhemAliceFood.Application.Identity.AuthenticateSession.pas',
  RhemAliceFood.Application.Identity.BootstrapAdministrator in 'Application\Identity\RhemAliceFood.Application.Identity.BootstrapAdministrator.pas',
  RhemAliceFood.Application.Identity.Credentials in 'Application\Identity\RhemAliceFood.Application.Identity.Credentials.pas',
  RhemAliceFood.Application.Identity.Ports in 'Application\Identity\RhemAliceFood.Application.Identity.Ports.pas',
  RhemAliceFood.Application.Identity.RecoverAdministrator in 'Application\Identity\RhemAliceFood.Application.Identity.RecoverAdministrator.pas',
  RhemAliceFood.Application.Identity.SignIn in 'Application\Identity\RhemAliceFood.Application.Identity.SignIn.pas',
  RhemAliceFood.Application.Identity.SignOut in 'Application\Identity\RhemAliceFood.Application.Identity.SignOut.pas',
  RhemAliceFood.Application.Identity.SessionHandoff in 'Application\Identity\RhemAliceFood.Application.Identity.SessionHandoff.pas',
  RhemAliceFood.Application.Identity.Types in 'Application\Identity\RhemAliceFood.Application.Identity.Types.pas',
  RhemAliceFood.Application.Core.Transactions in 'Application\Core\RhemAliceFood.Application.Core.Transactions.pas',
  RhemAliceFood.Infrastructure.Core.Database in 'Infrastructure\Core\RhemAliceFood.Infrastructure.Core.Database.pas',
  RhemAliceFood.Infrastructure.Core.AppDbContext in 'Infrastructure\Core\RhemAliceFood.Infrastructure.Core.AppDbContext.pas',
  RhemAliceFood.Infrastructure.Migrations.Runner in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Runner.pas',
  RhemAliceFood.Infrastructure.Migrations.SampleData in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.SampleData.pas',
  RhemAliceFood.Infrastructure.Migrations.Schema in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Schema.pas',
  RhemAliceFood.Infrastructure.Core.TrysilRepository in 'Infrastructure\Core\RhemAliceFood.Infrastructure.Core.TrysilRepository.pas',
  RhemAliceFood.Infrastructure.Audit.Log in 'Infrastructure\Audit\RhemAliceFood.Infrastructure.Audit.Log.pas',
  RhemAliceFood.Infrastructure.Identity.Repository in 'Infrastructure\Identity\RhemAliceFood.Infrastructure.Identity.Repository.pas',
  RhemAliceFood.Infrastructure.Security.Sodium in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.Sodium.pas',
  RhemAliceFood.Domain.Core.Listing in 'Domain\Core\RhemAliceFood.Domain.Core.Listing.pas',
  RhemAliceFood.Domain.Core.Validation in 'Domain\Core\RhemAliceFood.Domain.Core.Validation.pas',
  RhemAliceFood.Application.Core.Scopes in 'Application\Core\RhemAliceFood.Application.Core.Scopes.pas',
  RhemAliceFood.Infrastructure.Core.ScopedTable in 'Infrastructure\Core\RhemAliceFood.Infrastructure.Core.ScopedTable.pas',
  RhemAliceFood.Api.Core.Resources in 'Api\Core\RhemAliceFood.Api.Core.Resources.pas',
  RhemAliceFood.Infrastructure.Fiscal.Simulated in 'Infrastructure\Fiscal\RhemAliceFood.Infrastructure.Fiscal.Simulated.pas',
  RhemAliceFood.Infrastructure.Security.Dpapi in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.Dpapi.pas',
  RhemAliceFood.Infrastructure.Security.Random in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.Random.pas',
  RhemAliceFood.Infrastructure.Security.PinKey in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.PinKey.pas',
  RhemAliceFood.Infrastructure.Fiscal.Certificate in 'Infrastructure\Fiscal\RhemAliceFood.Infrastructure.Fiscal.Certificate.pas',
  RhemAliceFood.Infrastructure.Fiscal.Acbr in 'Infrastructure\Fiscal\RhemAliceFood.Infrastructure.Fiscal.Acbr.pas',
  RhemAliceFood.Infrastructure.Logging.FileLog in 'Infrastructure\Logging\RhemAliceFood.Infrastructure.Logging.FileLog.pas',
  RhemAliceFood.Infrastructure.Windows.Deployment in 'Infrastructure\Windows\RhemAliceFood.Infrastructure.Windows.Deployment.pas',
  RhemAliceFood.Infrastructure.Windows.InstanceGuard in 'Infrastructure\Windows\RhemAliceFood.Infrastructure.Windows.InstanceGuard.pas',
  RhemAliceFood.Api.Core.Http in 'Api\Core\RhemAliceFood.Api.Core.Http.pas',
  RhemAliceFood.Api.Core.RequestContext in 'Api\Core\RhemAliceFood.Api.Core.RequestContext.pas',
  RhemAliceFood.Api.Core.HttpSys in 'Api\Core\RhemAliceFood.Api.Core.HttpSys.pas',
  RhemAliceFood.Api.Core.Errors in 'Api\Core\RhemAliceFood.Api.Core.Errors.pas',
  RhemAliceFood.Api.Identity.Errors in 'Api\Identity\RhemAliceFood.Api.Identity.Errors.pas',
  RhemAliceFood.Infrastructure.Core.DatabaseErrors in 'Infrastructure\Core\RhemAliceFood.Infrastructure.Core.DatabaseErrors.pas',
  RhemAliceFood.Bootstrap.DatabaseErrors in 'Bootstrap\RhemAliceFood.Bootstrap.DatabaseErrors.pas',
  RhemAliceFood.Api.Middlewares in 'Api\RhemAliceFood.Api.Middlewares.pas',
  RhemAliceFood.Api.Core.Controller in 'Api\Core\RhemAliceFood.Api.Core.Controller.pas',
  RhemAliceFood.Api.Identity.Controller in 'Api\Identity\RhemAliceFood.Api.Identity.Controller.pas',
  RhemAliceFood.Api.Identity.SetupController in 'Api\Identity\RhemAliceFood.Api.Identity.SetupController.pas',
  RhemAliceFood.Api.Operations.DeploymentController in 'Api\Operations\RhemAliceFood.Api.Operations.DeploymentController.pas',
  RhemAliceFood.Application.Operations.Ports in 'Application\Operations\RhemAliceFood.Application.Operations.Ports.pas',
  RhemAliceFood.Infrastructure.Operations.Adapters in 'Infrastructure\Operations\RhemAliceFood.Infrastructure.Operations.Adapters.pas',
  RhemAliceFood.Api.Operations.Module in 'Api\Operations\RhemAliceFood.Api.Operations.Module.pas',
  RhemAliceFood.Api.Operations.BackupController in 'Api\Operations\RhemAliceFood.Api.Operations.BackupController.pas',
  RhemAliceFood.Infrastructure.Backup.LocalBackup in 'Infrastructure\Backup\RhemAliceFood.Infrastructure.Backup.LocalBackup.pas',
  RhemAliceFood.Api.Operations.NotificationsController in 'Api\Operations\RhemAliceFood.Api.Operations.NotificationsController.pas',
  RhemAliceFood.Infrastructure.Operations.Updates in 'Infrastructure\Operations\RhemAliceFood.Infrastructure.Operations.Updates.pas',
  RhemAliceFood.Infrastructure.Operations.Support in 'Infrastructure\Operations\RhemAliceFood.Infrastructure.Operations.Support.pas',
  RhemAliceFood.Api.Operations.SupportController in 'Api\Operations\RhemAliceFood.Api.Operations.SupportController.pas',
  RhemAliceFood.Setup.Release in 'setup\RhemAliceFood.Setup.Release.pas',
  RhemAliceFood.Infrastructure.Notification.Mail in 'Infrastructure\Notification\RhemAliceFood.Infrastructure.Notification.Mail.pas',
  RhemAliceFood.Infrastructure.Security.AccountRecovery in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.AccountRecovery.pas',
  RhemAliceFood.Api.Modules in 'Api\RhemAliceFood.Api.Modules.pas',
  RhemAliceFood.Api.Server in 'Api\RhemAliceFood.Api.Server.pas',
  RhemAliceFood.Bootstrap.Settings in 'Bootstrap\RhemAliceFood.Bootstrap.Settings.pas',
  RhemAliceFood.Bootstrap.Security in 'Bootstrap\RhemAliceFood.Bootstrap.Security.pas',
  RhemAliceFood.Bootstrap.DependencyInjection in 'Bootstrap\RhemAliceFood.Bootstrap.DependencyInjection.pas',
  RhemAliceFood.Bootstrap.Host in 'Bootstrap\RhemAliceFood.Bootstrap.Host.pas',
  RhemAliceFood.Bootstrap.WindowsService in 'Bootstrap\RhemAliceFood.Bootstrap.WindowsService.pas',
  RhemAliceFood.Api.Core.RecordRoutes in 'Api\Core\RhemAliceFood.Api.Core.RecordRoutes.pas',
  RhemAliceFood.Api.Financial.Controller in 'Api\Controllers\RhemAliceFood.Api.Financial.Controller.pas',
  RhemAliceFood.Api.Financial.PayablesController in 'Api\Financial\RhemAliceFood.Api.Financial.PayablesController.pas',
  RhemAliceFood.Api.Financial.ReceivablesController in 'Api\Financial\RhemAliceFood.Api.Financial.ReceivablesController.pas',
  RhemAliceFood.Api.Financial.ReportsController in 'Api\Financial\RhemAliceFood.Api.Financial.ReportsController.pas',
  RhemAliceFood.Application.Core.Dto in 'Application\Core\RhemAliceFood.Application.Core.Dto.pas',
  RhemAliceFood.Application.Core.RecordService in 'Application\Core\RhemAliceFood.Application.Core.RecordService.pas',
  RhemAliceFood.Application.Financial.Services in 'Application\Services\Financial\RhemAliceFood.Application.Financial.Services.pas',
  RhemAliceFood.Application.Financial.Payables in 'Application\Services\Financial\RhemAliceFood.Application.Financial.Payables.pas',
  RhemAliceFood.Application.Financial.Receivables in 'Application\Services\Financial\RhemAliceFood.Application.Financial.Receivables.pas',
  RhemAliceFood.Application.Financial.Reports in 'Application\Services\Financial\RhemAliceFood.Application.Financial.Reports.pas',
  RhemAliceFood.Domain.Financial.CashRules in 'Domain\Entities\Financial\RhemAliceFood.Domain.Financial.CashRules.pas',
  RhemAliceFood.Domain.Financial.PaymentMethod in 'Domain\Entities\Financial\RhemAliceFood.Domain.Financial.PaymentMethod.pas',
  RhemAliceFood.Domain.Financial.Category in 'Domain\Entities\Financial\RhemAliceFood.Domain.Financial.Category.pas',
  RhemAliceFood.Domain.Financial.Payable in 'Domain\Entities\Financial\RhemAliceFood.Domain.Financial.Payable.pas',
  RhemAliceFood.Domain.Financial.Receivable in 'Domain\Entities\Financial\RhemAliceFood.Domain.Financial.Receivable.pas',
  RhemAliceFood.Domain.Financial.Report in 'Domain\Entities\Financial\RhemAliceFood.Domain.Financial.Report.pas',
  RhemAliceFood.Domain.Orders.CardRules in 'Domain\Entities\Orders\RhemAliceFood.Domain.Orders.CardRules.pas',
  RhemAliceFood.Application.Orders.CardPorts in 'Application\Services\Orders\RhemAliceFood.Application.Orders.CardPorts.pas',
  RhemAliceFood.Application.Orders.CardPayments in 'Application\Services\Orders\RhemAliceFood.Application.Orders.CardPayments.pas',
  RhemAliceFood.Infrastructure.Orders.CardRepository in 'Infrastructure\Repositories\Orders\RhemAliceFood.Infrastructure.Orders.CardRepository.pas',
  RhemAliceFood.Infrastructure.Orders.CardSimulator in 'Infrastructure\Orders\RhemAliceFood.Infrastructure.Orders.CardSimulator.pas',
  RhemAliceFood.Infrastructure.Orders.SmartTef in 'Infrastructure\Orders\RhemAliceFood.Infrastructure.Orders.SmartTef.pas',
  RhemAliceFood.Api.Orders.CardPaymentsController in 'Api\Orders\RhemAliceFood.Api.Orders.CardPaymentsController.pas',
  RhemAliceFood.Domain.Financial.Repositories in 'Domain\Repositories\Financial\RhemAliceFood.Domain.Financial.Repositories.pas',
  RhemAliceFood.Infrastructure.Financial.CashRepository in 'Infrastructure\Repositories\Financial\RhemAliceFood.Infrastructure.Financial.CashRepository.pas',
  RhemAliceFood.Infrastructure.Financial.PayableRepository in 'Infrastructure\Repositories\Financial\RhemAliceFood.Infrastructure.Financial.PayableRepository.pas',
  RhemAliceFood.Infrastructure.Financial.ReceivableRepository in 'Infrastructure\Repositories\Financial\RhemAliceFood.Infrastructure.Financial.ReceivableRepository.pas',
  RhemAliceFood.Infrastructure.Financial.ReportRepository in 'Infrastructure\Repositories\Financial\RhemAliceFood.Infrastructure.Financial.ReportRepository.pas',
  RhemAliceFood.Infrastructure.Financial.Repositories in 'Infrastructure\Repositories\Financial\RhemAliceFood.Infrastructure.Financial.Repositories.pas',
  RhemAliceFood.Api.Dashboard.Controller in 'Api\Controllers\RhemAliceFood.Api.Dashboard.Controller.pas',
  RhemAliceFood.Api.Organization.DemoDataController in 'Api\Organization\RhemAliceFood.Api.Organization.DemoDataController.pas',
  RhemAliceFood.Application.Organization.DemoData in 'Application\Services\Organization\RhemAliceFood.Application.Organization.DemoData.pas',
  RhemAliceFood.Infrastructure.Organization.DemoDataLoader in 'Infrastructure\Repositories\Organization\RhemAliceFood.Infrastructure.Organization.DemoDataLoader.pas',
  RhemAliceFood.Application.Dashboard.Services in 'Application\Services\Dashboard\RhemAliceFood.Application.Dashboard.Services.pas',
  RhemAliceFood.Domain.Dashboard.SalesRules in 'Domain\Entities\Dashboard\RhemAliceFood.Domain.Dashboard.SalesRules.pas',
  RhemAliceFood.Infrastructure.Dashboard.SalesReportRepository in 'Infrastructure\Repositories\Dashboard\RhemAliceFood.Infrastructure.Dashboard.SalesReportRepository.pas',
  RhemAliceFood.Api.Floor.Controller in 'Api\Controllers\RhemAliceFood.Api.Floor.Controller.pas',
  RhemAliceFood.Application.Floor.Services in 'Application\Services\Floor\RhemAliceFood.Application.Floor.Services.pas',
  RhemAliceFood.Domain.Floor.Entities in 'Domain\Entities\Floor\RhemAliceFood.Domain.Floor.Entities.pas',
  RhemAliceFood.Infrastructure.Floor.Repositories in 'Infrastructure\Repositories\Floor\RhemAliceFood.Infrastructure.Floor.Repositories.pas',
  RhemAliceFood.Api.Catalog.Controller in 'Api\Controllers\RhemAliceFood.Api.Catalog.Controller.pas',
  RhemAliceFood.Application.Catalog.Services in 'Application\Services\Catalog\RhemAliceFood.Application.Catalog.Services.pas',
  RhemAliceFood.Domain.Catalog.Entities in 'Domain\Entities\Catalog\RhemAliceFood.Domain.Catalog.Entities.pas',
  RhemAliceFood.Domain.Catalog.ImageRules in 'Domain\Entities\Catalog\RhemAliceFood.Domain.Catalog.ImageRules.pas',
  RhemAliceFood.Domain.Catalog.OptionRules in 'Domain\Entities\Catalog\RhemAliceFood.Domain.Catalog.OptionRules.pas',
  RhemAliceFood.Domain.Catalog.Views in 'Domain\Entities\Catalog\RhemAliceFood.Domain.Catalog.Views.pas',
  RhemAliceFood.Infrastructure.Catalog.ImageStore in 'Infrastructure\Repositories\Catalog\RhemAliceFood.Infrastructure.Catalog.ImageStore.pas',
  RhemAliceFood.Infrastructure.Catalog.Repositories in 'Infrastructure\Repositories\Catalog\RhemAliceFood.Infrastructure.Catalog.Repositories.pas',
  RhemAliceFood.Infrastructure.Catalog.Views in 'Infrastructure\Repositories\Catalog\RhemAliceFood.Infrastructure.Catalog.Views.pas',
  RhemAliceFood.Api.Stock.Controller in 'Api\Controllers\RhemAliceFood.Api.Stock.Controller.pas',
  RhemAliceFood.Application.Stock.Ports in 'Application\Services\Stock\RhemAliceFood.Application.Stock.Ports.pas',
  RhemAliceFood.Application.Stock.Services in 'Application\Services\Stock\RhemAliceFood.Application.Stock.Services.pas',
  RhemAliceFood.Domain.Stock.Entities in 'Domain\Entities\Stock\RhemAliceFood.Domain.Stock.Entities.pas',
  RhemAliceFood.Domain.Stock.NfeRules in 'Domain\Entities\Stock\RhemAliceFood.Domain.Stock.NfeRules.pas',
  RhemAliceFood.Domain.Stock.Rules in 'Domain\Entities\Stock\RhemAliceFood.Domain.Stock.Rules.pas',
  RhemAliceFood.Infrastructure.Stock.Repositories in 'Infrastructure\Repositories\Stock\RhemAliceFood.Infrastructure.Stock.Repositories.pas',
  RhemAliceFood.Infrastructure.Stock.Repository in 'Infrastructure\Repositories\Stock\RhemAliceFood.Infrastructure.Stock.Repository.pas',
  RhemAliceFood.Api.Fiscal.Controller in 'Api\Controllers\RhemAliceFood.Api.Fiscal.Controller.pas',
  RhemAliceFood.Application.Fiscal.DocumentPorts in 'Application\Services\Fiscal\RhemAliceFood.Application.Fiscal.DocumentPorts.pas',
  RhemAliceFood.Application.Fiscal.Services in 'Application\Services\Fiscal\RhemAliceFood.Application.Fiscal.Services.pas',
  RhemAliceFood.Application.Fiscal.SettingsPorts in 'Application\Services\Fiscal\RhemAliceFood.Application.Fiscal.SettingsPorts.pas',
  RhemAliceFood.Domain.Fiscal.Rules in 'Domain\Entities\Fiscal\RhemAliceFood.Domain.Fiscal.Rules.pas',
  RhemAliceFood.Domain.Fiscal.Settings in 'Domain\Entities\Fiscal\RhemAliceFood.Domain.Fiscal.Settings.pas',
  RhemAliceFood.Infrastructure.Fiscal.DocumentRepository in 'Infrastructure\Repositories\Fiscal\RhemAliceFood.Infrastructure.Fiscal.DocumentRepository.pas',
  RhemAliceFood.Infrastructure.Fiscal.SettingsRepository in 'Infrastructure\Repositories\Fiscal\RhemAliceFood.Infrastructure.Fiscal.SettingsRepository.pas',
  RhemAliceFood.Api.SelfService.Controller in 'Api\Controllers\RhemAliceFood.Api.SelfService.Controller.pas',
  RhemAliceFood.Application.SelfService.Ports in 'Application\Services\SelfService\RhemAliceFood.Application.SelfService.Ports.pas',
  RhemAliceFood.Application.SelfService.Services in 'Application\Services\SelfService\RhemAliceFood.Application.SelfService.Services.pas',
  RhemAliceFood.Application.SelfService.TabletAuthentication in 'Application\Services\SelfService\RhemAliceFood.Application.SelfService.TabletAuthentication.pas',
  RhemAliceFood.Domain.SelfService.TerminalRules in 'Domain\Entities\SelfService\RhemAliceFood.Domain.SelfService.TerminalRules.pas',
  RhemAliceFood.Infrastructure.SelfService.TerminalRepository in 'Infrastructure\Repositories\SelfService\RhemAliceFood.Infrastructure.SelfService.TerminalRepository.pas',
  RhemAliceFood.Api.Production.Controller in 'Api\Controllers\RhemAliceFood.Api.Production.Controller.pas',
  RhemAliceFood.Application.Production.KitchenQueue in 'Application\Services\Production\RhemAliceFood.Application.Production.KitchenQueue.pas',
  RhemAliceFood.Application.Production.Ports in 'Application\Services\Production\RhemAliceFood.Application.Production.Ports.pas',
  RhemAliceFood.Application.Production.Services in 'Application\Services\Production\RhemAliceFood.Application.Production.Services.pas',
  RhemAliceFood.Domain.Production.Entities in 'Domain\Entities\Production\RhemAliceFood.Domain.Production.Entities.pas',
  RhemAliceFood.Domain.Production.Rules in 'Domain\Entities\Production\RhemAliceFood.Domain.Production.Rules.pas',
  RhemAliceFood.Infrastructure.Production.Repositories in 'Infrastructure\Repositories\Production\RhemAliceFood.Infrastructure.Production.Repositories.pas',
  RhemAliceFood.Infrastructure.Production.Repository in 'Infrastructure\Repositories\Production\RhemAliceFood.Infrastructure.Production.Repository.pas',
  RhemAliceFood.Api.Orders.Controller in 'Api\Controllers\RhemAliceFood.Api.Orders.Controller.pas',
  RhemAliceFood.Application.Orders.Ports in 'Application\Services\Orders\RhemAliceFood.Application.Orders.Ports.pas',
  RhemAliceFood.Application.Orders.Services in 'Application\Services\Orders\RhemAliceFood.Application.Orders.Services.pas',
  RhemAliceFood.Domain.Orders.DeliveryRules in 'Domain\Entities\Orders\RhemAliceFood.Domain.Orders.DeliveryRules.pas',
  RhemAliceFood.Domain.Orders.Entities in 'Domain\Entities\Orders\RhemAliceFood.Domain.Orders.Entities.pas',
  RhemAliceFood.Domain.Orders.Rules in 'Domain\Entities\Orders\RhemAliceFood.Domain.Orders.Rules.pas',
  RhemAliceFood.Infrastructure.Orders.Repositories in 'Infrastructure\Repositories\Orders\RhemAliceFood.Infrastructure.Orders.Repositories.pas',
  RhemAliceFood.Infrastructure.Orders.Repository in 'Infrastructure\Repositories\Orders\RhemAliceFood.Infrastructure.Orders.Repository.pas',
  RhemAliceFood.Api.Printing.Controller in 'Api\Controllers\RhemAliceFood.Api.Printing.Controller.pas',
  RhemAliceFood.Api.PublicPanel.Controller in 'Api\Controllers\RhemAliceFood.Api.PublicPanel.Controller.pas',
  RhemAliceFood.Application.Printing.Ports in 'Application\Services\Printing\RhemAliceFood.Application.Printing.Ports.pas',
  RhemAliceFood.Application.Printing.PrintQueue in 'Application\Services\Printing\RhemAliceFood.Application.Printing.PrintQueue.pas',
  RhemAliceFood.Application.Printing.Services in 'Application\Services\Printing\RhemAliceFood.Application.Printing.Services.pas',
  RhemAliceFood.Application.PublicPanel.Ports in 'Application\Services\PublicPanel\RhemAliceFood.Application.PublicPanel.Ports.pas',
  RhemAliceFood.Application.PublicPanel.Services in 'Application\Services\PublicPanel\RhemAliceFood.Application.PublicPanel.Services.pas',
  RhemAliceFood.Domain.Printing.Rules in 'Domain\Entities\Printing\RhemAliceFood.Domain.Printing.Rules.pas',
  RhemAliceFood.Infrastructure.Printing.Repository in 'Infrastructure\Repositories\Printing\RhemAliceFood.Infrastructure.Printing.Repository.pas',
  RhemAliceFood.Infrastructure.PublicPanel.Repository in 'Infrastructure\Repositories\PublicPanel\RhemAliceFood.Infrastructure.PublicPanel.Repository.pas',
  RhemAliceFood.Api.Organization.Controller in 'Api\Controllers\RhemAliceFood.Api.Organization.Controller.pas',
  RhemAliceFood.Api.Roles.Controller in 'Api\Controllers\RhemAliceFood.Api.Roles.Controller.pas',
  RhemAliceFood.Api.Users.Controller in 'Api\Controllers\RhemAliceFood.Api.Users.Controller.pas',
  RhemAliceFood.Application.Organization.Ports in 'Application\Services\Organization\RhemAliceFood.Application.Organization.Ports.pas',
  RhemAliceFood.Application.Organization.Services in 'Application\Services\Organization\RhemAliceFood.Application.Organization.Services.pas',
  RhemAliceFood.Application.Organization.Types in 'Application\Services\Organization\RhemAliceFood.Application.Organization.Types.pas',
  RhemAliceFood.Application.Organization.Views in 'Application\Services\Organization\RhemAliceFood.Application.Organization.Views.pas',
  RhemAliceFood.Application.Roles.PermissionRules in 'Application\Services\Roles\RhemAliceFood.Application.Roles.PermissionRules.pas',
  RhemAliceFood.Application.Roles.Ports in 'Application\Services\Roles\RhemAliceFood.Application.Roles.Ports.pas',
  RhemAliceFood.Application.Roles.Services in 'Application\Services\Roles\RhemAliceFood.Application.Roles.Services.pas',
  RhemAliceFood.Application.Roles.Types in 'Application\Services\Roles\RhemAliceFood.Application.Roles.Types.pas',
  RhemAliceFood.Application.Users.Ports in 'Application\Services\Users\RhemAliceFood.Application.Users.Ports.pas',
  RhemAliceFood.Application.Users.Services in 'Application\Services\Users\RhemAliceFood.Application.Users.Services.pas',
  RhemAliceFood.Application.Users.Types in 'Application\Services\Users\RhemAliceFood.Application.Users.Types.pas',
  RhemAliceFood.Domain.Organization.Company in 'Domain\Entities\Organization\RhemAliceFood.Domain.Organization.Company.pas',
  RhemAliceFood.Domain.Organization.CompanyRepository in 'Domain\Entities\Organization\RhemAliceFood.Domain.Organization.CompanyRepository.pas',
  RhemAliceFood.Domain.Organization.EconomicGroup in 'Domain\Entities\Organization\RhemAliceFood.Domain.Organization.EconomicGroup.pas',
  RhemAliceFood.Domain.Organization.EconomicGroupRepository in 'Domain\Entities\Organization\RhemAliceFood.Domain.Organization.EconomicGroupRepository.pas',
  RhemAliceFood.Domain.Organization.Establishment in 'Domain\Entities\Organization\RhemAliceFood.Domain.Organization.Establishment.pas',
  RhemAliceFood.Domain.Organization.EstablishmentRepository in 'Domain\Entities\Organization\RhemAliceFood.Domain.Organization.EstablishmentRepository.pas',
  RhemAliceFood.Infrastructure.Organization.Access in 'Infrastructure\Repositories\Organization\RhemAliceFood.Infrastructure.Organization.Access.pas',
  RhemAliceFood.Infrastructure.Organization.Authorizer in 'Infrastructure\Repositories\Organization\RhemAliceFood.Infrastructure.Organization.Authorizer.pas',
  RhemAliceFood.Infrastructure.Organization.CompanyRepository in 'Infrastructure\Repositories\Organization\RhemAliceFood.Infrastructure.Organization.CompanyRepository.pas',
  RhemAliceFood.Infrastructure.Organization.EconomicGroupRepository in 'Infrastructure\Repositories\Organization\RhemAliceFood.Infrastructure.Organization.EconomicGroupRepository.pas',
  RhemAliceFood.Infrastructure.Organization.EstablishmentRepository in 'Infrastructure\Repositories\Organization\RhemAliceFood.Infrastructure.Organization.EstablishmentRepository.pas',
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory in 'Infrastructure\Repositories\Organization\RhemAliceFood.Infrastructure.Organization.ScopeDirectory.pas',
  RhemAliceFood.Infrastructure.Roles.Repository in 'Infrastructure\Repositories\Roles\RhemAliceFood.Infrastructure.Roles.Repository.pas',
  RhemAliceFood.Infrastructure.Users.Repository in 'Infrastructure\Repositories\Users\RhemAliceFood.Infrastructure.Users.Repository.pas';

var
  Host: TServerHost;
  StopEvent: THandle;

function ConsoleControl(ACtrlType: DWORD): BOOL; stdcall;
begin
  // Ctrl+C / fechar a janela: drena as requisições ativas antes do encerramento padrão.
  if Assigned(Host) then
    Host.Stop;
  Result := False;
end;

begin
  if SameText(ParamStr(1), '--service') or SameText(ParamStr(1), '/service') then
  begin
    // ParamStr(2): nome registrado no SCM (padrão RhemAliceFoodServer).
    RunWindowsService(ParamStr(2));
    Exit;
  end;
  if SameText(ParamStr(1), '--background') then
  begin
    // Iniciado pelo Desktop quando não há serviço instalado (primeira execução, como no Consumer):
    // sem janela, até o evento "RhemAliceFoodServerStop" ser sinalizado ou o processo terminar.
    StopEvent := CreateEvent(nil, True, False, 'Local\RhemAliceFoodServerStop');
    try
      Host := TServerHost.Create(False);
      try
        try
          Host.Start;
          WaitForSingleObject(StopEvent, INFINITE);
          Host.Stop;
        except
          // Falha já registrada no log (instância duplicada, porta ocupada, banco em uso).
          ExitCode := 1;
        end;
      finally
        FreeAndNil(Host);
      end;
    finally
      CloseHandle(StopEvent);
    end;
    Exit;
  end;
  try
    Host := TServerHost.Create(False);
    try
      Host.Start;
      SetConsoleCtrlHandler(@ConsoleControl, True);
      WriteLn('Pressione Enter para encerrar.');
      ReadLn;
      Host.Stop;
    finally
      SetConsoleCtrlHandler(@ConsoleControl, False);
      FreeAndNil(Host);
    end;
  except
    on E: Exception do
    begin
      WriteLn(ErrOutput, E.ClassName + ': ' + E.Message);
      ExitCode := 1;
    end;
  end;
end.
