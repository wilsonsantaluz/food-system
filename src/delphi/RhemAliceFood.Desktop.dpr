program RhemAliceFood.Desktop;

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Vcl.Forms,
  RhemAliceFood.UI.Theme in 'components\RhemAliceFood.UI.Theme.pas',
  RhemAliceFood.UI.Controls in 'components\RhemAliceFood.UI.Controls.pas',
  RhemAliceFood.UI.Dialog in 'components\RhemAliceFood.UI.Dialog.pas' {RhemDialogForm},
  RhemAliceFood.UI.ImagePicker in 'components\RhemAliceFood.UI.ImagePicker.pas',
  RhemAliceFood.UI.DataGrid in 'components\RhemAliceFood.UI.DataGrid.pas',
  RhemAliceFood.Desktop.Core.Theme in 'desktop\Core\RhemAliceFood.Desktop.Core.Theme.pas',
  RhemAliceFood.Desktop.Core.StyleSource in 'desktop\Core\RhemAliceFood.Desktop.Core.StyleSource.pas',
  RhemAliceFood.Desktop.Core.Http in 'desktop\Core\RhemAliceFood.Desktop.Core.Http.pas',
  RhemAliceFood.Desktop.Core.SessionClient in 'desktop\Core\RhemAliceFood.Desktop.Core.SessionClient.pas',
  RhemAliceFood.Desktop.Core.Palette in 'desktop\Core\RhemAliceFood.Desktop.Core.Palette.pas',
  RhemAliceFood.Desktop.Core.Icons in 'desktop\Core\RhemAliceFood.Desktop.Core.Icons.pas' {IconsModule: TDataModule},
  RhemAliceFood.Desktop.Core.Api in 'desktop\Core\RhemAliceFood.Desktop.Core.Api.pas',
  RhemAliceFood.Desktop.Core.Crud in 'desktop\Core\RhemAliceFood.Desktop.Core.Crud.pas',
  RhemAliceFood.Desktop.Identity.PasswordRecoveryForm in 'desktop\Identity\RhemAliceFood.Desktop.Identity.PasswordRecoveryForm.pas' {PasswordRecoveryForm},
  RhemAliceFood.Desktop.Shell.Login in 'desktop\Shell\RhemAliceFood.Desktop.Shell.Login.pas' {LoginForm},
  RhemAliceFood.Desktop.Reports.DashboardFrame in 'desktop\Reports\RhemAliceFood.Desktop.Reports.DashboardFrame.pas' {DashboardFrame: TFrame},
  RhemAliceFood.Desktop.Organization.Frame in 'desktop\Organization\RhemAliceFood.Desktop.Organization.Frame.pas' {OrganizationFrame: TFrame},
  RhemAliceFood.Desktop.Users.InviteForm in 'desktop\Users\RhemAliceFood.Desktop.Users.InviteForm.pas' {InviteUserForm},
  RhemAliceFood.Desktop.Users.Frame in 'desktop\Users\RhemAliceFood.Desktop.Users.Frame.pas' {UsersFrame: TFrame},
  RhemAliceFood.Desktop.Catalog.OptionsFrame in 'desktop\Catalog\RhemAliceFood.Desktop.Catalog.OptionsFrame.pas' {OptionsFrame: TFrame},
  RhemAliceFood.Desktop.Catalog.Frame in 'desktop\Catalog\RhemAliceFood.Desktop.Catalog.Frame.pas' {CatalogFrame: TFrame},
  RhemAliceFood.Desktop.Catalog.MenusFrame in 'desktop\Catalog\RhemAliceFood.Desktop.Catalog.MenusFrame.pas' {MenusFrame: TFrame},
  RhemAliceFood.Desktop.Floor.Frame in 'desktop\Floor\RhemAliceFood.Desktop.Floor.Frame.pas' {FloorFrame: TFrame},
  RhemAliceFood.Desktop.Cash.Frame in 'desktop\Cash\RhemAliceFood.Desktop.Cash.Frame.pas' {CashFrame: TFrame},
  RhemAliceFood.Desktop.Orders.Frame in 'desktop\Orders\RhemAliceFood.Desktop.Orders.Frame.pas' {OrdersFrame: TFrame},
  RhemAliceFood.Desktop.Cash.OpenForm in 'desktop\Cash\RhemAliceFood.Desktop.Cash.OpenForm.pas' {CashOpenForm},
  RhemAliceFood.Desktop.Cash.MovementForm in 'desktop\Cash\RhemAliceFood.Desktop.Cash.MovementForm.pas' {CashMovementForm},
  RhemAliceFood.Desktop.Identity.FirstRunForm in 'desktop\Identity\RhemAliceFood.Desktop.Identity.FirstRunForm.pas' {FirstAdminForm},
  RhemAliceFood.Desktop.Printing.StationForm in 'desktop\Printing\RhemAliceFood.Desktop.Printing.StationForm.pas' {StationForm},
  RhemAliceFood.Desktop.Cash.CloseForm in 'desktop\Cash\RhemAliceFood.Desktop.Cash.CloseForm.pas' {CashCloseForm},
  RhemAliceFood.Desktop.Orders.ItemPickerForm in 'desktop\Orders\RhemAliceFood.Desktop.Orders.ItemPickerForm.pas' {ItemPickerForm},
  RhemAliceFood.Desktop.Orders.PaymentForm in 'desktop\Orders\RhemAliceFood.Desktop.Orders.PaymentForm.pas' {PaymentForm},
  RhemAliceFood.Desktop.Orders.PaymentEntryForm in 'desktop\Orders\RhemAliceFood.Desktop.Orders.PaymentEntryForm.pas' {PaymentEntryForm},
  RhemAliceFood.Desktop.Customers.PickerForm in 'desktop\Customers\RhemAliceFood.Desktop.Customers.PickerForm.pas' {CustomerPickerForm},
  RhemAliceFood.Desktop.SelfService.ServiceRequestsForm in 'desktop\SelfService\RhemAliceFood.Desktop.SelfService.ServiceRequestsForm.pas' {ServiceRequestsForm},
  RhemAliceFood.Desktop.Operations.NetworkForm in 'desktop\Operations\RhemAliceFood.Desktop.Operations.NetworkForm.pas' {NetworkForm},
  RhemAliceFood.Desktop.PublicPanel.Form in 'desktop\PublicPanel\RhemAliceFood.Desktop.PublicPanel.Form.pas' {PublicPanelForm},
  RhemAliceFood.Desktop.SelfService.TerminalEditForm in 'desktop\SelfService\RhemAliceFood.Desktop.SelfService.TerminalEditForm.pas' {TerminalEditForm},
  RhemAliceFood.Desktop.SelfService.PairingForm in 'desktop\SelfService\RhemAliceFood.Desktop.SelfService.PairingForm.pas' {PairingForm},
  RhemAliceFood.Desktop.Cash.Gateway in 'desktop\Cash\RhemAliceFood.Desktop.Cash.Gateway.pas',
  RhemAliceFood.Desktop.Cash.Grid in 'desktop\Cash\RhemAliceFood.Desktop.Cash.Grid.pas',
  RhemAliceFood.Desktop.Cash.Controller in 'desktop\Cash\RhemAliceFood.Desktop.Cash.Controller.pas',
  RhemAliceFood.Desktop.Core.Fields in 'desktop\Core\RhemAliceFood.Desktop.Core.Fields.pas',
  RhemAliceFood.Desktop.Catalog.Gateway in 'desktop\Catalog\RhemAliceFood.Desktop.Catalog.Gateway.pas',
  RhemAliceFood.Desktop.Catalog.Controller in 'desktop\Catalog\RhemAliceFood.Desktop.Catalog.Controller.pas',
  RhemAliceFood.Desktop.Catalog.OptionsController in 'desktop\Catalog\RhemAliceFood.Desktop.Catalog.OptionsController.pas',
  RhemAliceFood.Desktop.Catalog.MenusGateway in 'desktop\Catalog\RhemAliceFood.Desktop.Catalog.MenusGateway.pas',
  RhemAliceFood.Desktop.Catalog.MenusController in 'desktop\Catalog\RhemAliceFood.Desktop.Catalog.MenusController.pas',
  RhemAliceFood.Desktop.Floor.Gateway in 'desktop\Floor\RhemAliceFood.Desktop.Floor.Gateway.pas',
  RhemAliceFood.Desktop.Floor.Controller in 'desktop\Floor\RhemAliceFood.Desktop.Floor.Controller.pas',
  RhemAliceFood.Desktop.Organization.Gateway in 'desktop\Organization\RhemAliceFood.Desktop.Organization.Gateway.pas',
  RhemAliceFood.Desktop.Organization.Controller in 'desktop\Organization\RhemAliceFood.Desktop.Organization.Controller.pas',
  RhemAliceFood.Desktop.Organization.FiscalController in 'desktop\Organization\RhemAliceFood.Desktop.Organization.FiscalController.pas',
  RhemAliceFood.Desktop.Users.Gateway in 'desktop\Users\RhemAliceFood.Desktop.Users.Gateway.pas',
  RhemAliceFood.Desktop.Users.Controller in 'desktop\Users\RhemAliceFood.Desktop.Users.Controller.pas',
  RhemAliceFood.Desktop.Users.AccessController in 'desktop\Users\RhemAliceFood.Desktop.Users.AccessController.pas',
  RhemAliceFood.Desktop.Orders.Gateway in 'desktop\Orders\RhemAliceFood.Desktop.Orders.Gateway.pas',
  RhemAliceFood.Desktop.Orders.View in 'desktop\Orders\RhemAliceFood.Desktop.Orders.View.pas',
  RhemAliceFood.Desktop.Orders.Controller in 'desktop\Orders\RhemAliceFood.Desktop.Orders.Controller.pas',
  RhemAliceFood.Desktop.Orders.EntryControllers in 'desktop\Orders\RhemAliceFood.Desktop.Orders.EntryControllers.pas',
  RhemAliceFood.Desktop.Orders.CardController in 'desktop\Orders\RhemAliceFood.Desktop.Orders.CardController.pas',
  RhemAliceFood.Desktop.Orders.CardForm in 'desktop\Orders\RhemAliceFood.Desktop.Orders.CardForm.pas' {CardForm},
  RhemAliceFood.Desktop.Orders.PaymentController in 'desktop\Orders\RhemAliceFood.Desktop.Orders.PaymentController.pas',
  RhemAliceFood.Desktop.Customers.PickerController in 'desktop\Customers\RhemAliceFood.Desktop.Customers.PickerController.pas',
  RhemAliceFood.Desktop.Printing.Gateway in 'desktop\Printing\RhemAliceFood.Desktop.Printing.Gateway.pas',
  RhemAliceFood.Desktop.Printing.Preferences in 'desktop\Printing\RhemAliceFood.Desktop.Printing.Preferences.pas',
  RhemAliceFood.Desktop.Printing.Output in 'desktop\Printing\RhemAliceFood.Desktop.Printing.Output.pas',
  RhemAliceFood.Desktop.Printing.QueueController in 'desktop\Printing\RhemAliceFood.Desktop.Printing.QueueController.pas',
  RhemAliceFood.Desktop.Printing.NfceController in 'desktop\Printing\RhemAliceFood.Desktop.Printing.NfceController.pas',
  RhemAliceFood.Desktop.Printing.Registry in 'desktop\Printing\RhemAliceFood.Desktop.Printing.Registry.pas',
  RhemAliceFood.Desktop.Printing.StationController in 'desktop\Printing\RhemAliceFood.Desktop.Printing.StationController.pas',
  RhemAliceFood.Desktop.SelfService.Gateway in 'desktop\SelfService\RhemAliceFood.Desktop.SelfService.Gateway.pas',
  RhemAliceFood.Desktop.SelfService.Controllers in 'desktop\SelfService\RhemAliceFood.Desktop.SelfService.Controllers.pas',
  RhemAliceFood.Desktop.PublicPanel.Gateway in 'desktop\PublicPanel\RhemAliceFood.Desktop.PublicPanel.Gateway.pas',
  RhemAliceFood.Desktop.PublicPanel.Controller in 'desktop\PublicPanel\RhemAliceFood.Desktop.PublicPanel.Controller.pas',
  RhemAliceFood.Desktop.Operations.Gateway in 'desktop\Operations\RhemAliceFood.Desktop.Operations.Gateway.pas',
  RhemAliceFood.Desktop.Operations.BackupController in 'desktop\Operations\RhemAliceFood.Desktop.Operations.BackupController.pas',
  RhemAliceFood.Desktop.Operations.EmailController in 'desktop\Operations\RhemAliceFood.Desktop.Operations.EmailController.pas',
  RhemAliceFood.Desktop.Operations.NetworkReport in 'desktop\Operations\RhemAliceFood.Desktop.Operations.NetworkReport.pas',
  RhemAliceFood.Desktop.Identity.Gateway in 'desktop\Identity\RhemAliceFood.Desktop.Identity.Gateway.pas',
  RhemAliceFood.Desktop.Identity.Controllers in 'desktop\Identity\RhemAliceFood.Desktop.Identity.Controllers.pas',
  RhemAliceFood.Desktop.Identity.ServerProcess in 'desktop\Identity\RhemAliceFood.Desktop.Identity.ServerProcess.pas',
  RhemAliceFood.Desktop.Reports.DashboardData in 'desktop\Reports\RhemAliceFood.Desktop.Reports.DashboardData.pas',
  RhemAliceFood.Desktop.Reports.Gateway in 'desktop\Reports\RhemAliceFood.Desktop.Reports.Gateway.pas',
  RhemAliceFood.Desktop.Reports.DashboardController in 'desktop\Reports\RhemAliceFood.Desktop.Reports.DashboardController.pas',
  RhemAliceFood.Desktop.Shell.Context in 'desktop\Shell\RhemAliceFood.Desktop.Shell.Context.pas',
  RhemAliceFood.Desktop.Shell.Gateway in 'desktop\Shell\RhemAliceFood.Desktop.Shell.Gateway.pas',
  RhemAliceFood.Desktop.Shell.Controllers in 'desktop\Shell\RhemAliceFood.Desktop.Shell.Controllers.pas',
  RhemAliceFood.Desktop.Shell.UpdateController in 'desktop\Shell\RhemAliceFood.Desktop.Shell.UpdateController.pas',
  RhemAliceFood.Desktop.Shell.UpdateForm in 'desktop\Shell\RhemAliceFood.Desktop.Shell.UpdateForm.pas' {UpdateForm},
  RhemAliceFood.Desktop.Core.Tasks in 'desktop\Core\RhemAliceFood.Desktop.Core.Tasks.pas',
  RhemAliceFood.Desktop.Customers.Gateway in 'desktop\Customers\RhemAliceFood.Desktop.Customers.Gateway.pas',
  RhemAliceFood.Desktop.Customers.Controller in 'desktop\Customers\RhemAliceFood.Desktop.Customers.Controller.pas',
  RhemAliceFood.Desktop.Customers.Frame in 'desktop\Customers\RhemAliceFood.Desktop.Customers.Frame.pas' {CustomersFrame: TFrame},
  RhemAliceFood.Desktop.Users.PinForm in 'desktop\Users\RhemAliceFood.Desktop.Users.PinForm.pas' {PinDisplayForm},
  RhemAliceFood.Desktop.Orders.FeesForm in 'desktop\Orders\RhemAliceFood.Desktop.Orders.FeesForm.pas' {OrderFeesForm},
  RhemAliceFood.Desktop.Orders.NewOrderForm in 'desktop\Orders\RhemAliceFood.Desktop.Orders.NewOrderForm.pas' {NewOrderForm},
  RhemAliceFood.Desktop.Printing.EscPos in 'desktop\Printing\RhemAliceFood.Desktop.Printing.EscPos.pas',
  RhemAliceFood.Desktop.Fiscal.Danfe in 'desktop\Fiscal\RhemAliceFood.Desktop.Fiscal.Danfe.pas',
  RhemAliceFood.Desktop.Printing.Frame in 'desktop\Printing\RhemAliceFood.Desktop.Printing.Frame.pas' {PrintingFrame: TFrame},
  RhemAliceFood.Desktop.Shell.Main in 'desktop\Shell\RhemAliceFood.Desktop.Shell.Main.pas' {MainForm},
  RhemAliceFood.Desktop.Onboarding.Frame in 'desktop\Onboarding\RhemAliceFood.Desktop.Onboarding.Frame.pas' {OnboardingFrame: TFrame},
  RhemAliceFood.Desktop.Onboarding.Controller in 'desktop\Onboarding\RhemAliceFood.Desktop.Onboarding.Controller.pas',
  RhemAliceFood.Desktop.Onboarding.Gateway in 'desktop\Onboarding\RhemAliceFood.Desktop.Onboarding.Gateway.pas',
  RhemAliceFood.Desktop.Users.AccessCenterFrame in 'desktop\Users\RhemAliceFood.Desktop.Users.AccessCenterFrame.pas' {AccessCenterFrame: TFrame},
  RhemAliceFood.Desktop.Operations.BackupFrame in 'desktop\Operations\RhemAliceFood.Desktop.Operations.BackupFrame.pas' {BackupFrame: TFrame},
  RhemAliceFood.Desktop.Operations.EmailSettingsForm in 'desktop\Operations\RhemAliceFood.Desktop.Operations.EmailSettingsForm.pas' {EmailSettingsForm},
  RhemAliceFood.Desktop.Support.Controller in 'desktop\Support\RhemAliceFood.Desktop.Support.Controller.pas',
  RhemAliceFood.Desktop.Support.Frame in 'desktop\Support\RhemAliceFood.Desktop.Support.Frame.pas' {SupportFrame: TFrame};

{$R 'RhemAliceFood.Desktop.res'}

type
  TExceptionLogger = class
    procedure Handle(Sender: TObject; E: Exception);
  end;

procedure TExceptionLogger.Handle(Sender: TObject; E: Exception);
begin
  try
    TFile.AppendAllText(TPath.Combine(TPath.GetTempPath, 'rhemalice-desktop-error.log'),
      FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + E.ClassName + ': ' + E.Message + sLineBreak);
  except
  end;
end;

var
  Logger: TExceptionLogger;
  Themes: TThemeManager;
  HealthClient: IHealthClient;
  StylesDirectory: string;
begin
  try
    Application.Initialize;
    Application.MainFormOnTaskbar := True;
    Application.Title := 'RhemAlice-Food - Administrativo';
    Logger := TExceptionLogger.Create;
    Application.OnException := Logger.Handle;
    HealthClient := TApiHealthClient.Create(TApiHealthClient.PortFromEnvironment, TNetHttpTransport.Create);
    Application.CreateForm(TIconsModule, IconsModule);
    Application.CreateForm(TMainForm, MainForm);
    Themes := TThemeManager.Create(TThemeManager.DefaultPreferenceFile);
    try
      StylesDirectory := GetEnvironmentVariable('RHEMALICE_FOOD_STYLES_DIR');
      if StylesDirectory = '' then StylesDirectory := TPath.Combine(ExtractFilePath(ParamStr(0)), 'styles');
      Themes.LoadInstalledStyles(StylesDirectory);
    except
      Themes.Free;
      raise;
    end;
    MainForm.Configure(Themes, HealthClient,
      TIdentityClient.Create(TNetAdminTransport.Create(TApiHealthClient.PortFromEnvironment)),
      TApiClient.Create(TNetAdminTransport.Create(TApiHealthClient.PortFromEnvironment), TApiHealthClient.PortFromEnvironment));
    // Login antes de exibir o administrativo; após autenticar abre o dashboard.
    if MainForm.SignInInteractive then
      Application.Run;
  except
    on E: Exception do
    begin
      MessageBox(0, PChar(E.ClassName + ': ' + E.Message), 'RhemAlice-Food - erro', MB_OK or MB_ICONERROR);
      ExitCode := 1;
    end;
  end;
end.
