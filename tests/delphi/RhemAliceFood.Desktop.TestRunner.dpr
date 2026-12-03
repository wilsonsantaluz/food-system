program RhemAliceFood.Desktop.TestRunner;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, Vcl.Forms,
  DUnitX.TestFramework, DUnitX.Loggers.Console,
  RhemAliceFood.SessionClient.Tests in 'RhemAliceFood.SessionClient.Tests.pas',
  RhemAliceFood.CrudActions.Tests in 'RhemAliceFood.CrudActions.Tests.pas',
  RhemAliceFood.Desktop.Tests in 'RhemAliceFood.Desktop.Tests.pas',
  RhemAliceFood.Components.Tests in 'RhemAliceFood.Components.Tests.pas',
  RhemAliceFood.UI.Theme in '..\..\src\delphi\components\RhemAliceFood.UI.Theme.pas',
  RhemAliceFood.UI.Controls in '..\..\src\delphi\components\RhemAliceFood.UI.Controls.pas',
  RhemAliceFood.UI.ImagePicker in '..\..\src\delphi\components\RhemAliceFood.UI.ImagePicker.pas',
  RhemAliceFood.UI.DataGrid in '..\..\src\delphi\components\RhemAliceFood.UI.DataGrid.pas',
  RhemAliceFood.Desktop.Theme in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Theme.pas',
  RhemAliceFood.Desktop.StyleSource in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.StyleSource.pas',
  RhemAliceFood.Desktop.Http in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Http.pas',
  RhemAliceFood.Desktop.SessionClient in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.SessionClient.pas',
  RhemAliceFood.Desktop.Palette in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Palette.pas',
  RhemAliceFood.Desktop.Icons in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Icons.pas' {IconsModule: TDataModule},
  RhemAliceFood.Desktop.Api in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Api.pas',
  RhemAliceFood.Desktop.Crud in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Crud.pas',
  RhemAliceFood.Desktop.Login in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Login.pas' {LoginForm},
  RhemAliceFood.Desktop.Dashboard in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Dashboard.pas' {DashboardFrame: TFrame},
  RhemAliceFood.Desktop.Organization in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Organization.pas' {OrganizationFrame: TFrame},
  RhemAliceFood.Desktop.Users in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Users.pas' {UsersFrame: TFrame},
  RhemAliceFood.Desktop.Options in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Options.pas' {OptionsFrame: TFrame},
  RhemAliceFood.Desktop.Catalog in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Catalog.pas' {CatalogFrame: TFrame},
  RhemAliceFood.Desktop.Menus in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Menus.pas' {MenusFrame: TFrame},
  RhemAliceFood.Desktop.Floor in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Floor.pas' {FloorFrame: TFrame},
  RhemAliceFood.Desktop.Cash in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Cash.pas' {CashFrame: TFrame},
  RhemAliceFood.Desktop.Orders in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Orders.pas' {OrdersFrame: TFrame},
  RhemAliceFood.Desktop.CashOpen in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.CashOpen.pas' {CashOpenForm},
  RhemAliceFood.Desktop.CashMovement in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.CashMovement.pas' {CashMovementForm},
  RhemAliceFood.Desktop.FirstRun in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.FirstRun.pas' {FirstAdminForm},
  RhemAliceFood.Desktop.Station in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Station.pas' {StationForm},
  RhemAliceFood.Desktop.CashClose in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.CashClose.pas' {CashCloseForm},
  RhemAliceFood.Desktop.ItemPicker in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.ItemPicker.pas' {ItemPickerForm},
  RhemAliceFood.Desktop.Payment in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Payment.pas' {PaymentForm},
  RhemAliceFood.Desktop.PaymentEntry in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.PaymentEntry.pas' {PaymentEntryForm},
  RhemAliceFood.Desktop.CustomerPicker in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.CustomerPicker.pas' {CustomerPickerForm},
  RhemAliceFood.Desktop.ServiceRequests in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.ServiceRequests.pas' {ServiceRequestsForm},
  RhemAliceFood.Desktop.Network in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Network.pas' {NetworkForm},
  RhemAliceFood.Desktop.OrderFees in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.OrderFees.pas' {OrderFeesForm},
  RhemAliceFood.Desktop.NewOrder in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.NewOrder.pas' {NewOrderForm},
  RhemAliceFood.Desktop.EscPos in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.EscPos.pas',
  RhemAliceFood.Desktop.Danfe in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Danfe.pas',
  RhemAliceFood.Desktop.Printing in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Printing.pas' {PrintingFrame: TFrame},
  RhemAliceFood.Desktop.Main in '..\..\src\delphi\desktop\RhemAliceFood.Desktop.Main.pas' {MainForm};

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
