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
  RhemAliceFood.Domain.Entities.EconomicGroup in 'Domain\Entities\RhemAliceFood.Domain.Entities.EconomicGroup.pas',
  RhemAliceFood.Domain.Entities.Company in 'Domain\Entities\RhemAliceFood.Domain.Entities.Company.pas',
  RhemAliceFood.Domain.Entities.Establishment in 'Domain\Entities\RhemAliceFood.Domain.Entities.Establishment.pas',
  RhemAliceFood.Domain.Interfaces.Common in 'Domain\Interfaces\RhemAliceFood.Domain.Interfaces.Common.pas',
  RhemAliceFood.Domain.Interfaces.EconomicGroupRepository in 'Domain\Interfaces\RhemAliceFood.Domain.Interfaces.EconomicGroupRepository.pas',
  RhemAliceFood.Domain.Interfaces.CompanyRepository in 'Domain\Interfaces\RhemAliceFood.Domain.Interfaces.CompanyRepository.pas',
  RhemAliceFood.Domain.Interfaces.EstablishmentRepository in 'Domain\Interfaces\RhemAliceFood.Domain.Interfaces.EstablishmentRepository.pas',
  RhemAliceFood.Domain.Rules.Resources in 'Domain\Rules\RhemAliceFood.Domain.Rules.Resources.pas',
  RhemAliceFood.Domain.Rules.Orders in 'Domain\Rules\RhemAliceFood.Domain.Rules.Orders.pas',
  RhemAliceFood.Domain.Rules.Production in 'Domain\Rules\RhemAliceFood.Domain.Rules.Production.pas',
  RhemAliceFood.Domain.Rules.Stock in 'Domain\Rules\RhemAliceFood.Domain.Rules.Stock.pas',
  RhemAliceFood.Domain.Rules.Reports in 'Domain\Rules\RhemAliceFood.Domain.Rules.Reports.pas',
  RhemAliceFood.Domain.Rules.Nfe in 'Domain\Rules\RhemAliceFood.Domain.Rules.Nfe.pas',
  RhemAliceFood.Domain.Rules.Cash in 'Domain\Rules\RhemAliceFood.Domain.Rules.Cash.pas',
  RhemAliceFood.Domain.Rules.Customers in 'Domain\Rules\RhemAliceFood.Domain.Rules.Customers.pas',
  RhemAliceFood.Domain.Rules.Printing in 'Domain\Rules\RhemAliceFood.Domain.Rules.Printing.pas',
  RhemAliceFood.Domain.Rules.Fiscal in 'Domain\Rules\RhemAliceFood.Domain.Rules.Fiscal.pas',
  RhemAliceFood.Domain.Rules.Terminals in 'Domain\Rules\RhemAliceFood.Domain.Rules.Terminals.pas',
  RhemAliceFood.Domain.Rules.Delivery in 'Domain\Rules\RhemAliceFood.Domain.Rules.Delivery.pas',
  RhemAliceFood.Domain.Rules.Options in 'Domain\Rules\RhemAliceFood.Domain.Rules.Options.pas',
  RhemAliceFood.Domain.Rules.Images in 'Domain\Rules\RhemAliceFood.Domain.Rules.Images.pas',
  RhemAliceFood.Domain.Rules.Deployment in 'Domain\Rules\RhemAliceFood.Domain.Rules.Deployment.pas',
  RhemAliceFood.Domain.Entities.FiscalSettings in 'Domain\Entities\RhemAliceFood.Domain.Entities.FiscalSettings.pas',
  RhemAliceFood.Application.Interfaces.UnitOfWork in 'Application\Interfaces\RhemAliceFood.Application.Interfaces.UnitOfWork.pas',
  RhemAliceFood.Application.Interfaces.OrganizationAccess in 'Application\Interfaces\RhemAliceFood.Application.Interfaces.OrganizationAccess.pas',
  RhemAliceFood.Application.Interfaces.AuditLog in 'Application\Interfaces\RhemAliceFood.Application.Interfaces.AuditLog.pas',
  RhemAliceFood.Application.Interfaces.ServerLog in 'Application\Interfaces\RhemAliceFood.Application.Interfaces.ServerLog.pas',
  RhemAliceFood.Application.DTOs.Organization in 'Application\DTOs\RhemAliceFood.Application.DTOs.Organization.pas',
  RhemAliceFood.Application.Services.Security in 'Application\Services\RhemAliceFood.Application.Services.Security.pas',
  RhemAliceFood.Application.Services.Organization in 'Application\Services\RhemAliceFood.Application.Services.Organization.pas',
  RhemAliceFood.Application.Services.Access in 'Application\Services\RhemAliceFood.Application.Services.Access.pas',
  RhemAliceFood.Application.Services.Records in 'Application\Services\RhemAliceFood.Application.Services.Records.pas',
  RhemAliceFood.Application.Services.FiscalSettings in 'Application\Services\RhemAliceFood.Application.Services.FiscalSettings.pas',
  RhemAliceFood.Application.Services.Orders in 'Application\Services\RhemAliceFood.Application.Services.Orders.pas',
  RhemAliceFood.Application.Services.Production in 'Application\Services\RhemAliceFood.Application.Services.Production.pas',
  RhemAliceFood.Application.Services.Stock in 'Application\Services\RhemAliceFood.Application.Services.Stock.pas',
  RhemAliceFood.Application.Services.Reports in 'Application\Services\RhemAliceFood.Application.Services.Reports.pas',
  RhemAliceFood.Application.Services.PublicPanel in 'Application\Services\RhemAliceFood.Application.Services.PublicPanel.pas',
  RhemAliceFood.Application.Services.Cash in 'Application\Services\RhemAliceFood.Application.Services.Cash.pas',
  RhemAliceFood.Application.Services.TableTerminals in 'Application\Services\RhemAliceFood.Application.Services.TableTerminals.pas',
  RhemAliceFood.Application.Services.Customers in 'Application\Services\RhemAliceFood.Application.Services.Customers.pas',
  RhemAliceFood.Application.Services.Printing in 'Application\Services\RhemAliceFood.Application.Services.Printing.pas',
  RhemAliceFood.Application.Services.FiscalDocuments in 'Application\Services\RhemAliceFood.Application.Services.FiscalDocuments.pas',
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
  RhemAliceFood.Infrastructure.Repositories.FiscalSettings in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.FiscalSettings.pas',
  RhemAliceFood.Infrastructure.Repositories.Orders in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Orders.pas',
  RhemAliceFood.Infrastructure.Repositories.Production in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Production.pas',
  RhemAliceFood.Infrastructure.Repositories.Stock in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Stock.pas',
  RhemAliceFood.Infrastructure.Repositories.Reports in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Reports.pas',
  RhemAliceFood.Infrastructure.Repositories.PublicPanel in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.PublicPanel.pas',
  RhemAliceFood.Infrastructure.Repositories.Cash in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Cash.pas',
  RhemAliceFood.Infrastructure.Repositories.TableTerminals in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.TableTerminals.pas',
  RhemAliceFood.Infrastructure.Repositories.Customers in 'Infrastructure\Repositories\RhemAliceFood.Infrastructure.Repositories.Customers.pas',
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
  RhemAliceFood.Api.RequestContext in 'Api\RhemAliceFood.Api.RequestContext.pas',
  RhemAliceFood.Api.HttpSys in 'Api\RhemAliceFood.Api.HttpSys.pas',
  RhemAliceFood.Api.Middlewares in 'Api\RhemAliceFood.Api.Middlewares.pas',
  RhemAliceFood.Api.Controllers.Base in 'Api\Controllers\RhemAliceFood.Api.Controllers.Base.pas',
  RhemAliceFood.Api.Controllers.Organization in 'Api\Controllers\RhemAliceFood.Api.Controllers.Organization.pas',
  RhemAliceFood.Api.Controllers.EconomicGroups in 'Api\Controllers\RhemAliceFood.Api.Controllers.EconomicGroups.pas',
  RhemAliceFood.Api.Controllers.Companies in 'Api\Controllers\RhemAliceFood.Api.Controllers.Companies.pas',
  RhemAliceFood.Api.Controllers.Establishments in 'Api\Controllers\RhemAliceFood.Api.Controllers.Establishments.pas',
  RhemAliceFood.Api.Controllers.Access in 'Api\Controllers\RhemAliceFood.Api.Controllers.Access.pas',
  RhemAliceFood.Api.Controllers.Records in 'Api\Controllers\RhemAliceFood.Api.Controllers.Records.pas',
  RhemAliceFood.Api.Controllers.Fiscal in 'Api\Controllers\RhemAliceFood.Api.Controllers.Fiscal.pas',
  RhemAliceFood.Api.Controllers.Orders in 'Api\Controllers\RhemAliceFood.Api.Controllers.Orders.pas',
  RhemAliceFood.Api.Controllers.Production in 'Api\Controllers\RhemAliceFood.Api.Controllers.Production.pas',
  RhemAliceFood.Api.Controllers.Stock in 'Api\Controllers\RhemAliceFood.Api.Controllers.Stock.pas',
  RhemAliceFood.Api.Controllers.Reports in 'Api\Controllers\RhemAliceFood.Api.Controllers.Reports.pas',
  RhemAliceFood.Api.Controllers.PublicPanel in 'Api\Controllers\RhemAliceFood.Api.Controllers.PublicPanel.pas',
  RhemAliceFood.Api.Controllers.Cash in 'Api\Controllers\RhemAliceFood.Api.Controllers.Cash.pas',
  RhemAliceFood.Api.Controllers.TableTerminals in 'Api\Controllers\RhemAliceFood.Api.Controllers.TableTerminals.pas',
  RhemAliceFood.Api.Controllers.Customers in 'Api\Controllers\RhemAliceFood.Api.Controllers.Customers.pas',
  RhemAliceFood.Api.Controllers.Printing in 'Api\Controllers\RhemAliceFood.Api.Controllers.Printing.pas',
  RhemAliceFood.Api.Controllers.FiscalDocuments in 'Api\Controllers\RhemAliceFood.Api.Controllers.FiscalDocuments.pas',
  RhemAliceFood.Api.Controllers.Sessions in 'Api\Controllers\RhemAliceFood.Api.Controllers.Sessions.pas',
  RhemAliceFood.Api.Controllers.Setup in 'Api\Controllers\RhemAliceFood.Api.Controllers.Setup.pas',
  RhemAliceFood.Api.Controllers.Deployment in 'Api\Controllers\RhemAliceFood.Api.Controllers.Deployment.pas',
  RhemAliceFood.Api.Controllers.Backup in 'Api\Controllers\RhemAliceFood.Api.Controllers.Backup.pas',
  RhemAliceFood.Infrastructure.Backup.LocalBackup in 'Infrastructure\Backup\RhemAliceFood.Infrastructure.Backup.LocalBackup.pas',
  RhemAliceFood.Api.Controllers.Notifications in 'Api\Controllers\RhemAliceFood.Api.Controllers.Notifications.pas',
  RhemAliceFood.Infrastructure.Notification.Mail in 'Infrastructure\Notification\RhemAliceFood.Infrastructure.Notification.Mail.pas',
  RhemAliceFood.Infrastructure.Security.AccountRecovery in 'Infrastructure\Security\RhemAliceFood.Infrastructure.Security.AccountRecovery.pas',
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
