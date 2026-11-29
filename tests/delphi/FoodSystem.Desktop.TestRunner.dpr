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
  FoodSystem.Desktop.Dashboard in '..\..\src\delphi\desktop\FoodSystem.Desktop.Dashboard.pas' {DashboardFrame: TFrame},
  FoodSystem.Desktop.Listing in '..\..\src\delphi\desktop\FoodSystem.Desktop.Listing.pas' {ListingFrame: TFrame},
  FoodSystem.Desktop.RecordForm in '..\..\src\delphi\desktop\FoodSystem.Desktop.RecordForm.pas' {RecordFormFrame: TFrame},
  FoodSystem.Desktop.Access in '..\..\src\delphi\desktop\FoodSystem.Desktop.Access.pas' {AccessFrame: TFrame},
  FoodSystem.Desktop.Main in '..\..\src\delphi\desktop\FoodSystem.Desktop.Main.pas' {MainForm};

var Runner: ITestRunner; Results: IRunResults;
begin
  try
    Application.Initialize;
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
