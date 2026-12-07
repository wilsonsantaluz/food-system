unit RhemAliceFood.Desktop.Organization.Tests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.JSON,
  RhemAliceFood.Desktop.Organization.Controller, RhemAliceFood.Desktop.Organization.FiscalController;

type
  [TestFixture]
  TOrganizationControllerTests = class
  public
    [Test] procedure ParentIsRequiredOnlyForNewCompanies;
    [Test] procedure FiscalBodyKeepsTheStoredCscWhenBlank;
  end;

implementation

uses
  RhemAliceFood.Desktop.TestSupport, RhemAliceFood.Desktop.Core.Fields;

procedure TOrganizationControllerTests.ParentIsRequiredOnlyForNewCompanies;
var
  Controller: TOrganizationController;
  Body: TJSONObject;
begin
  Controller := TOrganizationController.Create(TImmediateRunner.Create, TImmediateRunner.Create, nil);
  try
    try
      Controller.CompanyBody('Casa', '', True, True).Free;
      Assert.Fail('esperava erro de grupo');
    except
      on E: EFieldError do
        Assert.AreNotEqual('', E.HintFor('parent'));
    end;
    Body := Controller.CompanyBody('Casa', '', False, False);
    try
      Assert.IsNull(Body.GetValue('economic_group_id'));
    finally
      Body.Free;
    end;
  finally
    Controller.Free;
  end;
end;

procedure TOrganizationControllerTests.FiscalBodyKeepsTheStoredCscWhenBlank;
var
  Controller: TFiscalController;
  Form: TFiscalForm;
  Body: TJSONObject;
begin
  Controller := TFiscalController.Create(TImmediateRunner.Create, nil);
  try
    Form := Default(TFiscalForm);
    Form.Series := '1';
    Form.NextNumber := '10';
    Body := Controller.BuildBody(Form);
    try
      Assert.IsNull(Body.GetValue('csc_token'));
      Assert.AreEqual('homologation', Body.GetValue('environment').Value);
      Assert.IsTrue(Body.GetValue('tax_regime') is TJSONNull);
    finally
      Body.Free;
    end;
  finally
    Controller.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TOrganizationControllerTests);

end.
