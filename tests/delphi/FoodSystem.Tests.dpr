program FoodSystem.Tests;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  FoodSystem.Application.Organization in '..\..\src\delphi\application\FoodSystem.Application.Organization.pas',
  FoodSystem.Infrastructure.Organization in '..\..\src\delphi\infrastructure\FoodSystem.Infrastructure.Organization.pas',
  FoodSystem.Identity.Tests in 'FoodSystem.Identity.Tests.pas',
  FoodSystem.Infrastructure.Identity in '..\..\src\delphi\infrastructure\FoodSystem.Infrastructure.Identity.pas',
  FoodSystem.Crypto.Tests in 'FoodSystem.Crypto.Tests.pas',
  FoodSystem.Application.Security in '..\..\src\delphi\application\FoodSystem.Application.Security.pas',
  FoodSystem.Infrastructure.Sodium in '..\..\src\delphi\infrastructure\FoodSystem.Infrastructure.Sodium.pas',
  FoodSystem.Organization.Tests in 'FoodSystem.Organization.Tests.pas',
  FoodSystem.Domain.Organization in '..\..\src\delphi\domain\FoodSystem.Domain.Organization.pas',
  FoodSystem.Infrastructure.Schema in '..\..\src\delphi\infrastructure\FoodSystem.Infrastructure.Schema.pas',
  FoodSystem.Persistence.Tests in 'FoodSystem.Persistence.Tests.pas',
  FoodSystem.Application.Persistence in '..\..\src\delphi\application\FoodSystem.Application.Persistence.pas',
  FoodSystem.Infrastructure.Database in '..\..\src\delphi\infrastructure\FoodSystem.Infrastructure.Database.pas',
  FoodSystem.Infrastructure.Migrations in '..\..\src\delphi\infrastructure\FoodSystem.Infrastructure.Migrations.pas',
  FoodSystem.Domain.Tests in 'FoodSystem.Domain.Tests.pas',
  FoodSystem.Resources.Tests in 'FoodSystem.Resources.Tests.pas',
  FoodSystem.Domain.Resources in '..\..\src\delphi\domain\FoodSystem.Domain.Resources.pas',
  FoodSystem.Domain.Images in '..\..\src\delphi\domain\FoodSystem.Domain.Images.pas',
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
