program RhemAliceFood.Tests;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  RhemAliceFood.Application.Organization in '..\..\src\delphi\application\RhemAliceFood.Application.Organization.pas',
  RhemAliceFood.Infrastructure.Organization in '..\..\src\delphi\infrastructure\RhemAliceFood.Infrastructure.Organization.pas',
  RhemAliceFood.Identity.Tests in 'RhemAliceFood.Identity.Tests.pas',
  RhemAliceFood.Infrastructure.Identity in '..\..\src\delphi\infrastructure\RhemAliceFood.Infrastructure.Identity.pas',
  RhemAliceFood.Crypto.Tests in 'RhemAliceFood.Crypto.Tests.pas',
  RhemAliceFood.Application.Security in '..\..\src\delphi\application\RhemAliceFood.Application.Security.pas',
  RhemAliceFood.Infrastructure.Sodium in '..\..\src\delphi\infrastructure\RhemAliceFood.Infrastructure.Sodium.pas',
  RhemAliceFood.Organization.Tests in 'RhemAliceFood.Organization.Tests.pas',
  RhemAliceFood.Domain.Organization in '..\..\src\delphi\domain\RhemAliceFood.Domain.Organization.pas',
  RhemAliceFood.Infrastructure.Schema in '..\..\src\delphi\infrastructure\RhemAliceFood.Infrastructure.Schema.pas',
  RhemAliceFood.Persistence.Tests in 'RhemAliceFood.Persistence.Tests.pas',
  RhemAliceFood.Application.Persistence in '..\..\src\delphi\application\RhemAliceFood.Application.Persistence.pas',
  RhemAliceFood.Infrastructure.Database in '..\..\src\delphi\infrastructure\RhemAliceFood.Infrastructure.Database.pas',
  RhemAliceFood.Infrastructure.Migrations in '..\..\src\delphi\infrastructure\RhemAliceFood.Infrastructure.Migrations.pas',
  RhemAliceFood.Domain.Tests in 'RhemAliceFood.Domain.Tests.pas',
  RhemAliceFood.Resources.Tests in 'RhemAliceFood.Resources.Tests.pas',
  RhemAliceFood.Domain.Resources in '..\..\src\delphi\domain\RhemAliceFood.Domain.Resources.pas',
  RhemAliceFood.Domain.Images in '..\..\src\delphi\domain\RhemAliceFood.Domain.Images.pas',
  RhemAliceFood.Domain in '..\..\src\delphi\domain\RhemAliceFood.Domain.pas';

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
