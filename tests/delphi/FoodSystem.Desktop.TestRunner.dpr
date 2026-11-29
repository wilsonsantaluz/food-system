program FoodSystem.Desktop.TestRunner;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, Vcl.Forms,
  DUnitX.TestFramework, DUnitX.Loggers.Console,
  FoodSystem.SessionClient.Tests in 'FoodSystem.SessionClient.Tests.pas',
  FoodSystem.Desktop.Tests in 'FoodSystem.Desktop.Tests.pas',
  FoodSystem.Desktop.Theme in '..\..\src\delphi\desktop\FoodSystem.Desktop.Theme.pas',
  FoodSystem.Desktop.Http in '..\..\src\delphi\desktop\FoodSystem.Desktop.Http.pas',
  FoodSystem.Desktop.SessionClient in '..\..\src\delphi\desktop\FoodSystem.Desktop.SessionClient.pas',
  FoodSystem.Desktop.Palette in '..\..\src\delphi\desktop\FoodSystem.Desktop.Palette.pas',
  FoodSystem.Desktop.Icons in '..\..\src\delphi\desktop\FoodSystem.Desktop.Icons.pas' {IconsModule: TDataModule},
  FoodSystem.Desktop.Api in '..\..\src\delphi\desktop\FoodSystem.Desktop.Api.pas',
  FoodSystem.Desktop.Crud in '..\..\src\delphi\desktop\FoodSystem.Desktop.Crud.pas',
  FoodSystem.Desktop.Login in '..\..\src\delphi\desktop\FoodSystem.Desktop.Login.pas' {LoginForm},
  FoodSystem.Desktop.Dashboard in '..\..\src\delphi\desktop\FoodSystem.Desktop.Dashboard.pas' {DashboardFrame: TFrame},
  FoodSystem.Desktop.Organization in '..\..\src\delphi\desktop\FoodSystem.Desktop.Organization.pas' {OrganizationFrame: TFrame},
  FoodSystem.Desktop.Users in '..\..\src\delphi\desktop\FoodSystem.Desktop.Users.pas' {UsersFrame: TFrame},
  FoodSystem.Desktop.Catalog in '..\..\src\delphi\desktop\FoodSystem.Desktop.Catalog.pas' {CatalogFrame: TFrame},
  FoodSystem.Desktop.Menus in '..\..\src\delphi\desktop\FoodSystem.Desktop.Menus.pas' {MenusFrame: TFrame},
  FoodSystem.Desktop.Floor in '..\..\src\delphi\desktop\FoodSystem.Desktop.Floor.pas' {FloorFrame: TFrame},
  FoodSystem.Desktop.Main in '..\..\src\delphi\desktop\FoodSystem.Desktop.Main.pas' {MainForm};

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
