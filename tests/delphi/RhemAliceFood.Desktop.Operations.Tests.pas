unit RhemAliceFood.Desktop.Operations.Tests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, RhemAliceFood.Desktop.Operations.NetworkReport,
  RhemAliceFood.Desktop.Operations.BackupController, RhemAliceFood.Desktop.Identity.Controllers,
  RhemAliceFood.Desktop.Identity.Gateway;

type
  [TestFixture]
  TOperationsTests = class
  public
    [Test] procedure CaCertificateUsesTheHttpPort;
    [Test] procedure HealthIsAtTheRootOfTheSetupAddress;
    [Test] procedure SizesAreReadable;
    [Test] procedure AdministratorPasswordMustMatch;
  end;

implementation

uses
  RhemAliceFood.Desktop.Core.Fields, RhemAliceFood.Desktop.TestSupport;

type
  TFakeIdentity = class(TInterfacedObject, IIdentityGateway)
  public
    function AdministratorRequired: Boolean;
    procedure CreateAdministrator(const ABody: string);
    procedure ForgotPassword(const ABody: string);
    procedure ResetPassword(const ABody: string);
  end;

function TFakeIdentity.AdministratorRequired: Boolean;
begin
  Result := True;
end;

procedure TFakeIdentity.CreateAdministrator(const ABody: string);
begin
end;

procedure TFakeIdentity.ForgotPassword(const ABody: string);
begin
end;

procedure TFakeIdentity.ResetPassword(const ABody: string);
begin
end;

procedure TOperationsTests.CaCertificateUsesTheHttpPort;
begin
  Assert.AreEqual('http://10.0.0.5:8090/rhemalice-food-ca.crt',
    CaCertificateUrl('http://10.0.0.5:8090/setup', 8090));
end;

procedure TOperationsTests.HealthIsAtTheRootOfTheSetupAddress;
begin
  Assert.AreEqual('http://10.0.0.5:8090/health', HealthUrl('http://10.0.0.5:8090/setup'));
  Assert.AreEqual('http://10.0.0.5:8090/health', HealthUrl('http://10.0.0.5:8090'));
end;

procedure TOperationsTests.SizesAreReadable;
begin
  Assert.AreEqual('512 B', FormatBytes(512));
  Assert.EndsWith('KB', FormatBytes(2048));
end;

procedure TOperationsTests.AdministratorPasswordMustMatch;
var
  Controller: TFirstAdminController;
begin
  Controller := TFirstAdminController.Create(TImmediateRunner.Create,
    function: IIdentityGateway
    begin
      Result := TFakeIdentity.Create;
    end);
  try
    try
      Controller.CreateAdministrator('ana', 'Ana', 'segredo1', 'segredo2');
      Assert.Fail('esperava senhas diferentes');
    except
      on E: EFieldError do
        Assert.AreNotEqual('', E.HintFor('repeat'));
    end;
  finally
    Controller.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TOperationsTests);

end.
