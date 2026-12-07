unit RhemAliceFood.Desktop.Users.Tests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.JSON,
  RhemAliceFood.Desktop.Users.Controller, RhemAliceFood.Desktop.Users.AccessController;

type
  [TestFixture]
  TUsersControllerTests = class
  public
    [Test] procedure CompanyRoleNeedsTheCompany;
    [Test] procedure PinWithoutSixDigitsIsRefused;
    [Test] procedure OriginComesFromTheDeploymentReport;
  end;

implementation

uses
  RhemAliceFood.Desktop.TestSupport, RhemAliceFood.Desktop.Core.Fields;

function NewController: TUsersController;
begin
  Result := TUsersController.Create(TImmediateRunner.Create, TImmediateRunner.Create, nil);
end;

procedure TUsersControllerTests.CompanyRoleNeedsTheCompany;
var
  Controller: TUsersController;
  Form: TRoleForm;
begin
  Controller := NewController;
  try
    Form := Default(TRoleForm);
    Form.Name := 'Gerente';
    Form.Scope := 'company';
    try
      Controller.RoleBody(Form, True).Free;
      Assert.Fail('esperava erro de empresa');
    except
      on E: EFieldError do
        Assert.AreNotEqual('', E.HintFor('company'));
    end;
  finally
    Controller.Free;
  end;
end;

procedure TUsersControllerTests.PinWithoutSixDigitsIsRefused;
var
  Controller: TUsersController;
  Status: string;
begin
  // Sem gateway (nil): se a validação deixasse passar, a chamada falharia.
  Controller := NewController;
  try
    Controller.OnStatus := procedure(AText: string) begin Status := AText; end;
    Controller.SelectUser('u1');
    Controller.SetPin('12-34');
    Assert.Contains(Status, '6');
  finally
    Controller.Free;
  end;
end;

procedure TUsersControllerTests.OriginComesFromTheDeploymentReport;
var
  Report: TJSONObject;
begin
  Report := TJSONObject.ParseJSONValue(
    '{"tablet_url":"","setup_url":"","https":{"enabled":true,"port":8443},"addresses":["10.0.0.5"]}') as TJSONObject;
  try
    Assert.AreEqual('https://10.0.0.5:8443', DeploymentOrigin(Report));
  finally
    Report.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TUsersControllerTests);

end.
