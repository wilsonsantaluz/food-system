program FoodSystem.Tests;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  FoodSystem.Persistence.Tests in 'FoodSystem.Persistence.Tests.pas',
  FoodSystem.Application.Persistence in '..\..\src\delphi\application\FoodSystem.Application.Persistence.pas',
  FoodSystem.Infrastructure.Database in '..\..\src\delphi\infrastructure\FoodSystem.Infrastructure.Database.pas',
  FoodSystem.Infrastructure.Migrations in '..\..\src\delphi\infrastructure\FoodSystem.Infrastructure.Migrations.pas',
  FoodSystem.Domain.Tests in 'FoodSystem.Domain.Tests.pas',
  FoodSystem.Domain in '..\..\src\delphi\domain\FoodSystem.Domain.pas';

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
