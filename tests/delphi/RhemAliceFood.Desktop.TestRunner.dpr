program RhemAliceFood.Desktop.TestRunner;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, Vcl.Forms,
  DUnitX.TestFramework, DUnitX.Loggers.Console,
  RhemAliceFood.SessionClient.Tests in 'RhemAliceFood.SessionClient.Tests.pas',
  RhemAliceFood.Desktop.TestSupport in 'RhemAliceFood.Desktop.TestSupport.pas',
  RhemAliceFood.Desktop.Cash.Tests in 'RhemAliceFood.Desktop.Cash.Tests.pas',
  RhemAliceFood.Desktop.Catalog.Tests in 'RhemAliceFood.Desktop.Catalog.Tests.pas',
  RhemAliceFood.Desktop.Floor.Tests in 'RhemAliceFood.Desktop.Floor.Tests.pas',
  RhemAliceFood.Desktop.Organization.Tests in 'RhemAliceFood.Desktop.Organization.Tests.pas',
  RhemAliceFood.Desktop.Onboarding.Tests in 'RhemAliceFood.Desktop.Onboarding.Tests.pas',
  RhemAliceFood.Desktop.Users.Tests in 'RhemAliceFood.Desktop.Users.Tests.pas',
  RhemAliceFood.Desktop.Orders.Tests in 'RhemAliceFood.Desktop.Orders.Tests.pas',
  RhemAliceFood.Desktop.Printing.Tests in 'RhemAliceFood.Desktop.Printing.Tests.pas',
  RhemAliceFood.Desktop.SelfService.Tests in 'RhemAliceFood.Desktop.SelfService.Tests.pas',
  RhemAliceFood.Desktop.Operations.Tests in 'RhemAliceFood.Desktop.Operations.Tests.pas',
  RhemAliceFood.Desktop.Shell.Tests in 'RhemAliceFood.Desktop.Shell.Tests.pas',
  RhemAliceFood.Desktop.Customers.Tests in 'RhemAliceFood.Desktop.Customers.Tests.pas',
  RhemAliceFood.CrudActions.Tests in 'RhemAliceFood.CrudActions.Tests.pas',
  RhemAliceFood.Desktop.Tests in 'RhemAliceFood.Desktop.Tests.pas',
  RhemAliceFood.Components.Tests in 'RhemAliceFood.Components.Tests.pas',
  RhemAliceFood.UI.Theme in '..\..\src\delphi\components\RhemAliceFood.UI.Theme.pas',
  RhemAliceFood.UI.Controls in '..\..\src\delphi\components\RhemAliceFood.UI.Controls.pas',
  RhemAliceFood.UI.ImagePicker in '..\..\src\delphi\components\RhemAliceFood.UI.ImagePicker.pas',
  RhemAliceFood.UI.DataGrid in '..\..\src\delphi\components\RhemAliceFood.UI.DataGrid.pas',
  RhemAliceFood.Desktop.Core.Theme in '..\..\src\delphi\desktop\Core\RhemAliceFood.Desktop.Core.Theme.pas',
  RhemAliceFood.Desktop.Core.StyleSource in '..\..\src\delphi\desktop\Core\RhemAliceFood.Desktop.Core.StyleSource.pas',
  RhemAliceFood.Desktop.Core.Http in '..\..\src\delphi\desktop\Core\RhemAliceFood.Desktop.Core.Http.pas',
  RhemAliceFood.Desktop.Core.SessionClient in '..\..\src\delphi\desktop\Core\RhemAliceFood.Desktop.Core.SessionClient.pas',
  RhemAliceFood.Desktop.Core.Palette in '..\..\src\delphi\desktop\Core\RhemAliceFood.Desktop.Core.Palette.pas',
  RhemAliceFood.Desktop.Core.Icons in '..\..\src\delphi\desktop\Core\RhemAliceFood.Desktop.Core.Icons.pas' {IconsModule: TDataModule},
  RhemAliceFood.Desktop.Core.Api in '..\..\src\delphi\desktop\Core\RhemAliceFood.Desktop.Core.Api.pas',
  RhemAliceFood.Desktop.Core.Crud in '..\..\src\delphi\desktop\Core\RhemAliceFood.Desktop.Core.Crud.pas',
  RhemAliceFood.Desktop.Shell.Login in '..\..\src\delphi\desktop\Shell\RhemAliceFood.Desktop.Shell.Login.pas' {LoginForm},
  RhemAliceFood.Desktop.Reports.DashboardFrame in '..\..\src\delphi\desktop\Reports\RhemAliceFood.Desktop.Reports.DashboardFrame.pas' {DashboardFrame: TFrame},
  RhemAliceFood.Desktop.Onboarding.Gateway in '..\..\src\delphi\desktop\Onboarding\RhemAliceFood.Desktop.Onboarding.Gateway.pas',
  RhemAliceFood.Desktop.Onboarding.Controller in '..\..\src\delphi\desktop\Onboarding\RhemAliceFood.Desktop.Onboarding.Controller.pas',
  RhemAliceFood.Desktop.Onboarding.Frame in '..\..\src\delphi\desktop\Onboarding\RhemAliceFood.Desktop.Onboarding.Frame.pas' {OnboardingFrame: TFrame},
  RhemAliceFood.Desktop.Organization.Frame in '..\..\src\delphi\desktop\Organization\RhemAliceFood.Desktop.Organization.Frame.pas' {OrganizationFrame: TFrame},
  RhemAliceFood.Desktop.Users.Frame in '..\..\src\delphi\desktop\Users\RhemAliceFood.Desktop.Users.Frame.pas' {UsersFrame: TFrame},
  RhemAliceFood.Desktop.Catalog.OptionsFrame in '..\..\src\delphi\desktop\Catalog\RhemAliceFood.Desktop.Catalog.OptionsFrame.pas' {OptionsFrame: TFrame},
  RhemAliceFood.Desktop.Catalog.Frame in '..\..\src\delphi\desktop\Catalog\RhemAliceFood.Desktop.Catalog.Frame.pas' {CatalogFrame: TFrame},
  RhemAliceFood.Desktop.Catalog.MenusFrame in '..\..\src\delphi\desktop\Catalog\RhemAliceFood.Desktop.Catalog.MenusFrame.pas' {MenusFrame: TFrame},
  RhemAliceFood.Desktop.Floor.Frame in '..\..\src\delphi\desktop\Floor\RhemAliceFood.Desktop.Floor.Frame.pas' {FloorFrame: TFrame},
  RhemAliceFood.Desktop.Cash.Frame in '..\..\src\delphi\desktop\Cash\RhemAliceFood.Desktop.Cash.Frame.pas' {CashFrame: TFrame},
  RhemAliceFood.Desktop.Orders.Frame in '..\..\src\delphi\desktop\Orders\RhemAliceFood.Desktop.Orders.Frame.pas' {OrdersFrame: TFrame},
  RhemAliceFood.Desktop.Cash.OpenForm in '..\..\src\delphi\desktop\Cash\RhemAliceFood.Desktop.Cash.OpenForm.pas' {CashOpenForm},
  RhemAliceFood.Desktop.Cash.MovementForm in '..\..\src\delphi\desktop\Cash\RhemAliceFood.Desktop.Cash.MovementForm.pas' {CashMovementForm},
  RhemAliceFood.Desktop.Identity.FirstRunForm in '..\..\src\delphi\desktop\Identity\RhemAliceFood.Desktop.Identity.FirstRunForm.pas' {FirstAdminForm},
  RhemAliceFood.Desktop.Printing.StationForm in '..\..\src\delphi\desktop\Printing\RhemAliceFood.Desktop.Printing.StationForm.pas' {StationForm},
  RhemAliceFood.Desktop.Cash.CloseForm in '..\..\src\delphi\desktop\Cash\RhemAliceFood.Desktop.Cash.CloseForm.pas' {CashCloseForm},
  RhemAliceFood.Desktop.Orders.ItemPickerForm in '..\..\src\delphi\desktop\Orders\RhemAliceFood.Desktop.Orders.ItemPickerForm.pas' {ItemPickerForm},
  RhemAliceFood.Desktop.Orders.PaymentForm in '..\..\src\delphi\desktop\Orders\RhemAliceFood.Desktop.Orders.PaymentForm.pas' {PaymentForm},
  RhemAliceFood.Desktop.Orders.PaymentEntryForm in '..\..\src\delphi\desktop\Orders\RhemAliceFood.Desktop.Orders.PaymentEntryForm.pas' {PaymentEntryForm},
  RhemAliceFood.Desktop.Customers.PickerForm in '..\..\src\delphi\desktop\Customers\RhemAliceFood.Desktop.Customers.PickerForm.pas' {CustomerPickerForm},
  RhemAliceFood.Desktop.SelfService.ServiceRequestsForm in '..\..\src\delphi\desktop\SelfService\RhemAliceFood.Desktop.SelfService.ServiceRequestsForm.pas' {ServiceRequestsForm},
  RhemAliceFood.Desktop.Operations.NetworkForm in '..\..\src\delphi\desktop\Operations\RhemAliceFood.Desktop.Operations.NetworkForm.pas' {NetworkForm},
  RhemAliceFood.Desktop.Orders.FeesForm in '..\..\src\delphi\desktop\Orders\RhemAliceFood.Desktop.Orders.FeesForm.pas' {OrderFeesForm},
  RhemAliceFood.Desktop.Orders.NewOrderForm in '..\..\src\delphi\desktop\Orders\RhemAliceFood.Desktop.Orders.NewOrderForm.pas' {NewOrderForm},
  RhemAliceFood.Desktop.Printing.EscPos in '..\..\src\delphi\desktop\Printing\RhemAliceFood.Desktop.Printing.EscPos.pas',
  RhemAliceFood.Desktop.Fiscal.Danfe in '..\..\src\delphi\desktop\Fiscal\RhemAliceFood.Desktop.Fiscal.Danfe.pas',
  RhemAliceFood.Desktop.Printing.Frame in '..\..\src\delphi\desktop\Printing\RhemAliceFood.Desktop.Printing.Frame.pas' {PrintingFrame: TFrame},
  RhemAliceFood.Desktop.Shell.Main in '..\..\src\delphi\desktop\Shell\RhemAliceFood.Desktop.Shell.Main.pas' {MainForm};

var Runner: ITestRunner; Results: IRunResults;
begin
  try
    Application.Initialize;
    Application.CreateForm(TIconsModule, IconsModule);
    TDUnitX.CheckCommandLine;
    Runner := TDUnitX.CreateRunner;
    Runner.UseRTTI := True;
    Runner.AddLogger(TDUnitXConsoleLogger.Create);
    Results := Runner.Execute;
    if not Results.AllPassed then ExitCode := 1;
  except
    on E: Exception do begin WriteLn(ErrOutput, E.ClassName + ': ' + E.Message); ExitCode := 1; end;
  end;
end.
