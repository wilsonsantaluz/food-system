program RhemAliceFood.Server;

// Equivalente ao Program.cs: escolhe o modo de execução e delega ao host compartilhado.
//   RhemAliceFood.Server.exe             modo console (desenvolvimento/debug; Enter encerra)
//   RhemAliceFood.Server.exe --service [nome]   modo serviço do Windows (scripts\install-service.ps1)
// Configuração, migrações, Composition Root, middlewares e controllers são os mesmos.

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils,
  RhemAliceFood.Domain.Exceptions in 'Domain\Exceptions\RhemAliceFood.Domain.Exceptions.pas',
  RhemAliceFood.Domain.ValueObjects.EntityId in 'Domain\ValueObjects\RhemAliceFood.Domain.ValueObjects.EntityId.pas',
  RhemAliceFood.Domain.ValueObjects.DisplayName in 'Domain\ValueObjects\RhemAliceFood.Domain.ValueObjects.DisplayName.pas',
  RhemAliceFood.Domain.ValueObjects.Cnpj in 'Domain\ValueObjects\RhemAliceFood.Domain.ValueObjects.Cnpj.pas',
  RhemAliceFood.Domain.Organization.EconomicGroup in 'Domain\Organization\RhemAliceFood.Domain.Organization.EconomicGroup.pas',
  RhemAliceFood.Domain.Organization.Company in 'Domain\Organization\RhemAliceFood.Domain.Organization.Company.pas',
  RhemAliceFood.Domain.Organization.Establishment in 'Domain\Organization\RhemAliceFood.Domain.Organization.Establishment.pas',
  RhemAliceFood.Domain.Interfaces.Common in 'Domain\Interfaces\RhemAliceFood.Domain.Interfaces.Common.pas',
  RhemAliceFood.Domain.Organization.EconomicGroupRepository in 'Domain\Organization\RhemAliceFood.Domain.Organization.EconomicGroupRepository.pas',
  RhemAliceFood.Domain.Organization.CompanyRepository in 'Domain\Organization\RhemAliceFood.Domain.Organization.CompanyRepository.pas',
  RhemAliceFood.Domain.Organization.EstablishmentRepository in 'Domain\Organization\RhemAliceFood.Domain.Organization.EstablishmentRepository.pas',
  RhemAliceFood.Domain.Rules.Resources in 'Domain\Rules\RhemAliceFood.Domain.Rules.Resources.pas',
  RhemAliceFood.Domain.Rules.Orders in 'Domain\Rules\RhemAliceFood.Domain.Rules.Orders.pas',
  RhemAliceFood.Domain.Rules.Production in 'Domain\Rules\RhemAliceFood.Domain.Rules.Production.pas',
  RhemAliceFood.Domain.Rules.Stock in 'Domain\Rules\RhemAliceFood.Domain.Rules.Stock.pas',
  RhemAliceFood.Domain.Reports.SalesRules in 'Domain\Reports\RhemAliceFood.Domain.Reports.SalesRules.pas',
  RhemAliceFood.Domain.Rules.Nfe in 'Domain\Rules\RhemAliceFood.Domain.Rules.Nfe.pas',
  RhemAliceFood.Domain.Rules.Cash in 'Domain\Rules\RhemAliceFood.Domain.Rules.Cash.pas',
  RhemAliceFood.Domain.Customers.Account in 'Domain\Customers\RhemAliceFood.Domain.Customers.Account.pas',
  RhemAliceFood.Domain.Rules.Printing in 'Domain\Rules\RhemAliceFood.Domain.Rules.Printing.pas',
  RhemAliceFood.Domain.Rules.Fiscal in 'Domain\Rules\RhemAliceFood.Domain.Rules.Fiscal.pas',
  RhemAliceFood.Domain.Rules.Terminals in 'Domain\Rules\RhemAliceFood.Domain.Rules.Terminals.pas',
  RhemAliceFood.Domain.Rules.Delivery in 'Domain\Rules\RhemAliceFood.Domain.Rules.Delivery.pas',
  RhemAliceFood.Domain.Rules.Options in 'Domain\Rules\RhemAliceFood.Domain.Rules.Options.pas',
  RhemAliceFood.Domain.Rules.Images in 'Domain\Rules\RhemAliceFood.Domain.Rules.Images.pas',
  RhemAliceFood.Domain.Rules.Deployment in 'Domain\Rules\RhemAliceFood.Domain.Rules.Deployment.pas',
  RhemAliceFood.Domain.Entities.FiscalSettings in 'Domain\Entities\RhemAliceFood.Domain.Entities.FiscalSettings.pas',
  RhemAliceFood.Application.Core.UnitOfWork in 'Application\Core\RhemAliceFood.Application.Core.UnitOfWork.pas',
  RhemAliceFood.Application.Organization.Ports in 'Application\Organization\RhemAliceFood.Application.Organization.Ports.pas',
  RhemAliceFood.Application.Audit.Ports in 'Application\Audit\RhemAliceFood.Application.Audit.Ports.pas',
  RhemAliceFood.Application.Interfaces.ServerLog in 'Application\Interfaces\RhemAliceFood.Application.Interfaces.ServerLog.pas',
  RhemAliceFood.Application.Organization.Types in 'Application\Organization\RhemAliceFood.Application.Organization.Types.pas',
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
  RhemAliceFood.Application.Identity.Types in 'Application\Identity\RhemAliceFood.Application.Identity.Types.pas',
  RhemAliceFood.Application.Organization.CreateOrganization in 'Application\Organization\RhemAliceFood.Application.Organization.CreateOrganization.pas',
  RhemAliceFood.Application.Organization.GetOrganization in 'Application\Organization\RhemAliceFood.Application.Organization.GetOrganization.pas',
  RhemAliceFood.Application.Organization.ListOrganizations in 'Application\Organization\RhemAliceFood.Application.Organization.ListOrganizations.pas',
  RhemAliceFood.Application.Organization.UpdateOrganization in 'Application\Organization\RhemAliceFood.Application.Organization.UpdateOrganization.pas',
  RhemAliceFood.Application.Organization.UseCase in 'Application\Organization\RhemAliceFood.Application.Organization.UseCase.pas',
  RhemAliceFood.Application.Organization.Views in 'Application\Organization\RhemAliceFood.Application.Organization.Views.pas',
  RhemAliceFood.Application.Users.ClearPin in 'Application\Users\RhemAliceFood.Application.Users.ClearPin.pas',
  RhemAliceFood.Application.Users.CompletePasswordReset in 'Application\Users\RhemAliceFood.Application.Users.CompletePasswordReset.pas',
  RhemAliceFood.Application.Users.CreateUser in 'Application\Users\RhemAliceFood.Application.Users.CreateUser.pas',
  RhemAliceFood.Application.Users.DeleteUser in 'Application\Users\RhemAliceFood.Application.Users.DeleteUser.pas',
  RhemAliceFood.Application.Users.GeneratePin in 'Application\Users\RhemAliceFood.Application.Users.GeneratePin.pas',
  RhemAliceFood.Application.Users.GetMyContexts in 'Application\Users\RhemAliceFood.Application.Users.GetMyContexts.pas',
  RhemAliceFood.Application.Users.GetUser in 'Application\Users\RhemAliceFood.Application.Users.GetUser.pas',
  RhemAliceFood.Application.Users.InviteUser in 'Application\Users\RhemAliceFood.Application.Users.InviteUser.pas',
  RhemAliceFood.Application.Users.ListUsers in 'Application\Users\RhemAliceFood.Application.Users.ListUsers.pas',
  RhemAliceFood.Application.Users.Ports in 'Application\Users\RhemAliceFood.Application.Users.Ports.pas',
  RhemAliceFood.Application.Users.RequestPasswordReset in 'Application\Users\RhemAliceFood.Application.Users.RequestPasswordReset.pas',
  RhemAliceFood.Application.Users.ResetUserPassword in 'Application\Users\RhemAliceFood.Application.Users.ResetUserPassword.pas',
  RhemAliceFood.Application.Users.SetPin in 'Application\Users\RhemAliceFood.Application.Users.SetPin.pas',
  RhemAliceFood.Application.Users.Types in 'Application\Users\RhemAliceFood.Application.Users.Types.pas',
  RhemAliceFood.Application.Users.UpdateUser in 'Application\Users\RhemAliceFood.Application.Users.UpdateUser.pas',
  RhemAliceFood.Application.Users.UseCase in 'Application\Users\RhemAliceFood.Application.Users.UseCase.pas',
  RhemAliceFood.Application.Roles.CreateRole in 'Application\Roles\RhemAliceFood.Application.Roles.CreateRole.pas',
  RhemAliceFood.Application.Roles.CreateRoleBinding in 'Application\Roles\RhemAliceFood.Application.Roles.CreateRoleBinding.pas',
  RhemAliceFood.Application.Roles.DeleteRoleBinding in 'Application\Roles\RhemAliceFood.Application.Roles.DeleteRoleBinding.pas',
  RhemAliceFood.Application.Roles.GetRole in 'Application\Roles\RhemAliceFood.Application.Roles.GetRole.pas',
  RhemAliceFood.Application.Roles.ListPermissions in 'Application\Roles\RhemAliceFood.Application.Roles.ListPermissions.pas',
  RhemAliceFood.Application.Roles.ListRoleBindings in 'Application\Roles\RhemAliceFood.Application.Roles.ListRoleBindings.pas',
  RhemAliceFood.Application.Roles.ListRoles in 'Application\Roles\RhemAliceFood.Application.Roles.ListRoles.pas',
  RhemAliceFood.Application.Roles.PermissionRules in 'Application\Roles\RhemAliceFood.Application.Roles.PermissionRules.pas',
  RhemAliceFood.Application.Roles.Ports in 'Application\Roles\RhemAliceFood.Application.Roles.Ports.pas',
  RhemAliceFood.Application.Roles.Types in 'Application\Roles\RhemAliceFood.Application.Roles.Types.pas',
  RhemAliceFood.Application.Roles.UpdateRole in 'Application\Roles\RhemAliceFood.Application.Roles.UpdateRole.pas',
  RhemAliceFood.Application.Roles.UseCase in 'Application\Roles\RhemAliceFood.Application.Roles.UseCase.pas',
  RhemAliceFood.Application.Services.Records in 'Application\Services\RhemAliceFood.Application.Services.Records.pas',
  RhemAliceFood.Application.Services.FiscalSettings in 'Application\Services\RhemAliceFood.Application.Services.FiscalSettings.pas',
  RhemAliceFood.Application.Services.Orders in 'Application\Services\RhemAliceFood.Application.Services.Orders.pas',
  RhemAliceFood.Application.Services.Production in 'Application\Services\RhemAliceFood.Application.Services.Production.pas',
  RhemAliceFood.Application.Services.Stock in 'Application\Services\RhemAliceFood.Application.Services.Stock.pas',
  RhemAliceFood.Application.Reports.Types in 'Application\Reports\RhemAliceFood.Application.Reports.Types.pas',
  RhemAliceFood.Application.Reports.Ports in 'Application\Reports\RhemAliceFood.Application.Reports.Ports.pas',
  RhemAliceFood.Application.Reports.GetSalesReport in 'Application\Reports\RhemAliceFood.Application.Reports.GetSalesReport.pas',
  RhemAliceFood.Application.Services.PublicPanel in 'Application\Services\RhemAliceFood.Application.Services.PublicPanel.pas',
  RhemAliceFood.Application.Services.Cash in 'Application\Services\RhemAliceFood.Application.Services.Cash.pas',
  RhemAliceFood.Application.Services.TableTerminals in 'Application\Services\RhemAliceFood.Application.Services.TableTerminals.pas',
  RhemAliceFood.Domain.Customers.Repository in 'Domain\Customers\RhemAliceFood.Domain.Customers.Repository.pas',
  RhemAliceFood.Application.Core.Transactions in 'Application\Core\RhemAliceFood.Application.Core.Transactions.pas',
  RhemAliceFood.Application.Customers.Types in 'Application\Customers\RhemAliceFood.Application.Customers.Types.pas',
  RhemAliceFood.Application.Customers.Ports in 'Application\Customers\RhemAliceFood.Application.Customers.Ports.pas',
  RhemAliceFood.Application.Customers.GetCustomerAccount in 'Application\Customers\RhemAliceFood.Application.Customers.GetCustomerAccount.pas',
  RhemAliceFood.Application.Customers.ReceiveCustomerPayment in 'Application\Customers\RhemAliceFood.Application.Customers.ReceiveCustomerPayment.pas',
  RhemAliceFood.Api.Customers.Contracts in 'Api\Customers\RhemAliceFood.Api.Customers.Contracts.pas',
  RhemAliceFood.Application.Services.Printing in 'Application\Services\RhemAliceFood.Application.Services.Printing.pas',
  RhemAliceFood.Application.Services.FiscalDocuments in 'Application\Services\RhemAliceFood.Application.Services.FiscalDocuments.pas',
  RhemAliceFood.Infrastructure.Context.Database in 'Infrastructure\Context\RhemAliceFood.Infrastructure.Context.Database.pas',
  RhemAliceFood.Infrastructure.Context.AppDbContext in 'Infrastructure\Context\RhemAliceFood.Infrastructure.Context.AppDbContext.pas',
  RhemAliceFood.Infrastructure.Migrations.Runner in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Runner.pas',
  RhemAliceFood.Infrastructure.Migrations.Schema in 'Infrastructure\Migrations\RhemAliceFood.Infrastructure.Migrations.Schema.pas',
  RhemAliceFood.Infrastructure.Repositories.Base in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Base.pas',
  RhemAliceFood.Infrastructure.Organization.EconomicGroupRepository in 'Infrastructure\Organization\RhemAliceFood.Infrastructure.Organization.EconomicGroupRepository.pas',
  RhemAliceFood.Infrastructure.Organization.CompanyRepository in 'Infrastructure\Organization\RhemAliceFood.Infrastructure.Organization.CompanyRepository.pas',
  RhemAliceFood.Infrastructure.Organization.EstablishmentRepository in 'Infrastructure\Organization\RhemAliceFood.Infrastructure.Organization.EstablishmentRepository.pas',
  RhemAliceFood.Infrastructure.Audit.Log in 'Infrastructure\Audit\RhemAliceFood.Infrastructure.Audit.Log.pas',
  RhemAliceFood.Infrastructure.Identity.Repository in 'Infrastructure\Identity\RhemAliceFood.Infrastructure.Identity.Repository.pas',
  RhemAliceFood.Infrastructure.Users.Repository in 'Infrastructure\Users\RhemAliceFood.Infrastructure.Users.Repository.pas',
  RhemAliceFood.Infrastructure.Roles.Repository in 'Infrastructure\Roles\RhemAliceFood.Infrastructure.Roles.Repository.pas',
  RhemAliceFood.Infrastructure.Repositories.Records in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Records.pas',
  RhemAliceFood.Infrastructure.Security.Sodium in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.Sodium.pas',
  RhemAliceFood.Infrastructure.Organization.Access in 'Infrastructure\Organization\RhemAliceFood.Infrastructure.Organization.Access.pas',
  RhemAliceFood.Infrastructure.Repositories.FiscalSettings in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.FiscalSettings.pas',
  RhemAliceFood.Infrastructure.Repositories.Orders in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Orders.pas',
  RhemAliceFood.Infrastructure.Repositories.Production in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Production.pas',
  RhemAliceFood.Infrastructure.Repositories.Stock in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Stock.pas',
  RhemAliceFood.Infrastructure.Reports.Repository in 'Infrastructure\Reports\RhemAliceFood.Infrastructure.Reports.Repository.pas',
  RhemAliceFood.Infrastructure.Repositories.PublicPanel in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.PublicPanel.pas',
  RhemAliceFood.Infrastructure.Repositories.Cash in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Cash.pas',
  RhemAliceFood.Infrastructure.Repositories.TableTerminals in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.TableTerminals.pas',
  RhemAliceFood.Domain.Customers.Customer in 'Domain\Customers\RhemAliceFood.Domain.Customers.Customer.pas',
  RhemAliceFood.Domain.Customers.Registry in 'Domain\Customers\RhemAliceFood.Domain.Customers.Registry.pas',
  RhemAliceFood.Application.Customers.RegistryUseCase in 'Application\Customers\RhemAliceFood.Application.Customers.RegistryUseCase.pas',
  RhemAliceFood.Application.Customers.ListCustomers in 'Application\Customers\RhemAliceFood.Application.Customers.ListCustomers.pas',
  RhemAliceFood.Application.Customers.GetCustomer in 'Application\Customers\RhemAliceFood.Application.Customers.GetCustomer.pas',
  RhemAliceFood.Application.Customers.CreateCustomer in 'Application\Customers\RhemAliceFood.Application.Customers.CreateCustomer.pas',
  RhemAliceFood.Application.Customers.UpdateCustomer in 'Application\Customers\RhemAliceFood.Application.Customers.UpdateCustomer.pas',
  RhemAliceFood.Application.Customers.DeleteCustomer in 'Application\Customers\RhemAliceFood.Application.Customers.DeleteCustomer.pas',
  RhemAliceFood.Application.Customers.ListCustomerAddresses in 'Application\Customers\RhemAliceFood.Application.Customers.ListCustomerAddresses.pas',
  RhemAliceFood.Application.Customers.GetCustomerAddress in 'Application\Customers\RhemAliceFood.Application.Customers.GetCustomerAddress.pas',
  RhemAliceFood.Application.Customers.CreateCustomerAddress in 'Application\Customers\RhemAliceFood.Application.Customers.CreateCustomerAddress.pas',
  RhemAliceFood.Application.Customers.UpdateCustomerAddress in 'Application\Customers\RhemAliceFood.Application.Customers.UpdateCustomerAddress.pas',
  RhemAliceFood.Application.Customers.DeleteCustomerAddress in 'Application\Customers\RhemAliceFood.Application.Customers.DeleteCustomerAddress.pas',
  RhemAliceFood.Infrastructure.Customers.Registry in 'Infrastructure\Customers\RhemAliceFood.Infrastructure.Customers.Registry.pas',
  RhemAliceFood.Api.Customers.RegistryContracts in 'Api\Customers\RhemAliceFood.Api.Customers.RegistryContracts.pas',
  RhemAliceFood.Domain.Core.Listing in 'Domain\Core\RhemAliceFood.Domain.Core.Listing.pas',
  RhemAliceFood.Domain.Core.Validation in 'Domain\Core\RhemAliceFood.Domain.Core.Validation.pas',
  RhemAliceFood.Application.Core.Scopes in 'Application\Core\RhemAliceFood.Application.Core.Scopes.pas',
  RhemAliceFood.Application.Core.ScopedUseCase in 'Application\Core\RhemAliceFood.Application.Core.ScopedUseCase.pas',
  RhemAliceFood.Infrastructure.Core.ScopedTable in 'Infrastructure\Core\RhemAliceFood.Infrastructure.Core.ScopedTable.pas',
  RhemAliceFood.Infrastructure.Organization.ScopeDirectory in 'Infrastructure\Organization\RhemAliceFood.Infrastructure.Organization.ScopeDirectory.pas',
  RhemAliceFood.Api.Core.Resources in 'Api\Core\RhemAliceFood.Api.Core.Resources.pas',
  RhemAliceFood.Domain.Floor.Room in 'Domain\Floor\RhemAliceFood.Domain.Floor.Room.pas',
  RhemAliceFood.Application.Floor.RoomPorts in 'Application\Floor\RhemAliceFood.Application.Floor.RoomPorts.pas',
  RhemAliceFood.Application.Floor.ListRooms in 'Application\Floor\RhemAliceFood.Application.Floor.ListRooms.pas',
  RhemAliceFood.Application.Floor.GetRoom in 'Application\Floor\RhemAliceFood.Application.Floor.GetRoom.pas',
  RhemAliceFood.Application.Floor.CreateRoom in 'Application\Floor\RhemAliceFood.Application.Floor.CreateRoom.pas',
  RhemAliceFood.Application.Floor.UpdateRoom in 'Application\Floor\RhemAliceFood.Application.Floor.UpdateRoom.pas',
  RhemAliceFood.Application.Floor.DeleteRoom in 'Application\Floor\RhemAliceFood.Application.Floor.DeleteRoom.pas',
  RhemAliceFood.Infrastructure.Floor.RoomRepository in 'Infrastructure\Floor\RhemAliceFood.Infrastructure.Floor.RoomRepository.pas',
  RhemAliceFood.Api.Floor.RoomContracts in 'Api\Floor\RhemAliceFood.Api.Floor.RoomContracts.pas',
  RhemAliceFood.Api.Floor.RoomsController in 'Api\Floor\RhemAliceFood.Api.Floor.RoomsController.pas',
  RhemAliceFood.Domain.Floor.DiningTable in 'Domain\Floor\RhemAliceFood.Domain.Floor.DiningTable.pas',
  RhemAliceFood.Application.Floor.DiningTablePorts in 'Application\Floor\RhemAliceFood.Application.Floor.DiningTablePorts.pas',
  RhemAliceFood.Application.Floor.ListDiningTables in 'Application\Floor\RhemAliceFood.Application.Floor.ListDiningTables.pas',
  RhemAliceFood.Application.Floor.GetDiningTable in 'Application\Floor\RhemAliceFood.Application.Floor.GetDiningTable.pas',
  RhemAliceFood.Application.Floor.CreateDiningTable in 'Application\Floor\RhemAliceFood.Application.Floor.CreateDiningTable.pas',
  RhemAliceFood.Application.Floor.UpdateDiningTable in 'Application\Floor\RhemAliceFood.Application.Floor.UpdateDiningTable.pas',
  RhemAliceFood.Application.Floor.DeleteDiningTable in 'Application\Floor\RhemAliceFood.Application.Floor.DeleteDiningTable.pas',
  RhemAliceFood.Infrastructure.Floor.DiningTableRepository in 'Infrastructure\Floor\RhemAliceFood.Infrastructure.Floor.DiningTableRepository.pas',
  RhemAliceFood.Api.Floor.DiningTableContracts in 'Api\Floor\RhemAliceFood.Api.Floor.DiningTableContracts.pas',
  RhemAliceFood.Api.Floor.DiningTablesController in 'Api\Floor\RhemAliceFood.Api.Floor.DiningTablesController.pas',
  RhemAliceFood.Api.Floor.Module in 'Api\Floor\RhemAliceFood.Api.Floor.Module.pas',
  RhemAliceFood.Api.Customers.RegistryController in 'Api\Customers\RhemAliceFood.Api.Customers.RegistryController.pas',
  RhemAliceFood.Infrastructure.Customers.Repository in 'Infrastructure\Customers\RhemAliceFood.Infrastructure.Customers.Repository.pas',
  RhemAliceFood.Infrastructure.Repositories.Printing in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Printing.pas',
  RhemAliceFood.Infrastructure.Repositories.FiscalDocuments in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.FiscalDocuments.pas',
  RhemAliceFood.Infrastructure.Fiscal.Simulated in 'Infrastructure\Fiscal\RhemAliceFood.Infrastructure.Fiscal.Simulated.pas',
  RhemAliceFood.Infrastructure.Security.Dpapi in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.Dpapi.pas',
  RhemAliceFood.Infrastructure.Security.Random in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.Random.pas',
  RhemAliceFood.Infrastructure.Security.PinKey in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.PinKey.pas',
  RhemAliceFood.Infrastructure.Fiscal.Certificate in 'Infrastructure\Fiscal\RhemAliceFood.Infrastructure.Fiscal.Certificate.pas',
  RhemAliceFood.Infrastructure.Fiscal.Acbr in 'Infrastructure\Fiscal\RhemAliceFood.Infrastructure.Fiscal.Acbr.pas',
  RhemAliceFood.Infrastructure.Logging.FileLog in 'Infrastructure\Logging\RhemAliceFood.Infrastructure.Logging.FileLog.pas',
  RhemAliceFood.Infrastructure.Windows.Deployment in 'Infrastructure\Windows\RhemAliceFood.Infrastructure.Windows.Deployment.pas',
  RhemAliceFood.Api.Common in 'Api\RhemAliceFood.Api.Common.pas',
  RhemAliceFood.Api.Core.RequestContext in 'Api\Core\RhemAliceFood.Api.Core.RequestContext.pas',
  RhemAliceFood.Api.Core.HttpSys in 'Api\Core\RhemAliceFood.Api.Core.HttpSys.pas',
  RhemAliceFood.Api.Middlewares in 'Api\RhemAliceFood.Api.Middlewares.pas',
  RhemAliceFood.Api.Core.Controller in 'Api\Core\RhemAliceFood.Api.Core.Controller.pas',
  RhemAliceFood.Api.Organization.Controller in 'Api\Organization\RhemAliceFood.Api.Organization.Controller.pas',
  RhemAliceFood.Api.Organization.EconomicGroupsController in 'Api\Organization\RhemAliceFood.Api.Organization.EconomicGroupsController.pas',
  RhemAliceFood.Api.Organization.CompaniesController in 'Api\Organization\RhemAliceFood.Api.Organization.CompaniesController.pas',
  RhemAliceFood.Api.Organization.EstablishmentsController in 'Api\Organization\RhemAliceFood.Api.Organization.EstablishmentsController.pas',
  RhemAliceFood.Api.Users.Controller in 'Api\Users\RhemAliceFood.Api.Users.Controller.pas',
  RhemAliceFood.Api.Roles.Controller in 'Api\Roles\RhemAliceFood.Api.Roles.Controller.pas',
  RhemAliceFood.Api.Catalog.Controller in 'Api\Catalog\RhemAliceFood.Api.Catalog.Controller.pas',
  RhemAliceFood.Api.Fiscal.Controller in 'Api\Fiscal\RhemAliceFood.Api.Fiscal.Controller.pas',
  RhemAliceFood.Api.Orders.Controller in 'Api\Orders\RhemAliceFood.Api.Orders.Controller.pas',
  RhemAliceFood.Api.Production.Controller in 'Api\Production\RhemAliceFood.Api.Production.Controller.pas',
  RhemAliceFood.Api.Stock.Controller in 'Api\Stock\RhemAliceFood.Api.Stock.Controller.pas',
  RhemAliceFood.Api.Reports.Controller in 'Api\Reports\RhemAliceFood.Api.Reports.Controller.pas',
  RhemAliceFood.Api.PublicPanel.Controller in 'Api\PublicPanel\RhemAliceFood.Api.PublicPanel.Controller.pas',
  RhemAliceFood.Api.Cash.Controller in 'Api\Cash\RhemAliceFood.Api.Cash.Controller.pas',
  RhemAliceFood.Api.SelfService.Controller in 'Api\SelfService\RhemAliceFood.Api.SelfService.Controller.pas',
  RhemAliceFood.Api.Customers.Controller in 'Api\Customers\RhemAliceFood.Api.Customers.Controller.pas',
  RhemAliceFood.Api.Printing.Controller in 'Api\Printing\RhemAliceFood.Api.Printing.Controller.pas',
  RhemAliceFood.Api.Fiscal.DocumentsController in 'Api\Fiscal\RhemAliceFood.Api.Fiscal.DocumentsController.pas',
  RhemAliceFood.Api.Identity.Controller in 'Api\Identity\RhemAliceFood.Api.Identity.Controller.pas',
  RhemAliceFood.Api.Identity.SetupController in 'Api\Identity\RhemAliceFood.Api.Identity.SetupController.pas',
  RhemAliceFood.Api.Operations.DeploymentController in 'Api\Operations\RhemAliceFood.Api.Operations.DeploymentController.pas',
  RhemAliceFood.Api.Operations.BackupController in 'Api\Operations\RhemAliceFood.Api.Operations.BackupController.pas',
  RhemAliceFood.Infrastructure.Backup.LocalBackup in 'Infrastructure\Backup\RhemAliceFood.Infrastructure.Backup.LocalBackup.pas',
  RhemAliceFood.Api.Operations.NotificationsController in 'Api\Operations\RhemAliceFood.Api.Operations.NotificationsController.pas',
  RhemAliceFood.Infrastructure.Notification.Mail in 'Infrastructure\Notification\RhemAliceFood.Infrastructure.Notification.Mail.pas',
  RhemAliceFood.Infrastructure.Security.AccountRecovery in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.AccountRecovery.pas',
  RhemAliceFood.Api.Organization.Module in 'Api\Organization\RhemAliceFood.Api.Organization.Module.pas',
  RhemAliceFood.Api.Users.Module in 'Api\Users\RhemAliceFood.Api.Users.Module.pas',
  RhemAliceFood.Api.Roles.Module in 'Api\Roles\RhemAliceFood.Api.Roles.Module.pas',
  RhemAliceFood.Api.Catalog.Module in 'Api\Catalog\RhemAliceFood.Api.Catalog.Module.pas',
  RhemAliceFood.Api.Fiscal.Module in 'Api\Fiscal\RhemAliceFood.Api.Fiscal.Module.pas',
  RhemAliceFood.Api.Orders.Module in 'Api\Orders\RhemAliceFood.Api.Orders.Module.pas',
  RhemAliceFood.Api.Cash.Module in 'Api\Cash\RhemAliceFood.Api.Cash.Module.pas',
  RhemAliceFood.Api.Customers.Module in 'Api\Customers\RhemAliceFood.Api.Customers.Module.pas',
  RhemAliceFood.Api.Printing.Module in 'Api\Printing\RhemAliceFood.Api.Printing.Module.pas',
  RhemAliceFood.Api.Production.Module in 'Api\Production\RhemAliceFood.Api.Production.Module.pas',
  RhemAliceFood.Api.Stock.Module in 'Api\Stock\RhemAliceFood.Api.Stock.Module.pas',
  RhemAliceFood.Api.Reports.Module in 'Api\Reports\RhemAliceFood.Api.Reports.Module.pas',
  RhemAliceFood.Api.PublicPanel.Module in 'Api\PublicPanel\RhemAliceFood.Api.PublicPanel.Module.pas',
  RhemAliceFood.Api.SelfService.Module in 'Api\SelfService\RhemAliceFood.Api.SelfService.Module.pas',
  RhemAliceFood.Api.Modules in 'Api\RhemAliceFood.Api.Modules.pas',
  RhemAliceFood.Api.Server in 'Api\RhemAliceFood.Api.Server.pas',
  RhemAliceFood.Bootstrap.Settings in 'Bootstrap\RhemAliceFood.Bootstrap.Settings.pas',
  RhemAliceFood.Bootstrap.Security in 'Bootstrap\RhemAliceFood.Bootstrap.Security.pas',
  RhemAliceFood.Bootstrap.DependencyInjection in 'Bootstrap\RhemAliceFood.Bootstrap.DependencyInjection.pas',
  RhemAliceFood.Bootstrap.Host in 'Bootstrap\RhemAliceFood.Bootstrap.Host.pas',
  RhemAliceFood.Bootstrap.WindowsService in 'Bootstrap\RhemAliceFood.Bootstrap.WindowsService.pas';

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
        Host.Start;
        WaitForSingleObject(StopEvent, INFINITE);
        Host.Stop;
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
