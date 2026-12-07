unit RhemAliceFood.Desktop.Floor.Tests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.JSON, RhemAliceFood.Desktop.Floor.Controller;

type
  [TestFixture]
  TFloorControllerTests = class
  public
    [Test] procedure InactiveTerminalOnlyAllowsActivation;
    [Test] procedure EmptyCapacityIsSentAsNull;
  end;

implementation

uses
  RhemAliceFood.Desktop.TestSupport;

procedure TFloorControllerTests.InactiveTerminalOnlyAllowsActivation;
var
  Actions: TTerminalActions;
begin
  Actions := TerminalActions('inactive', True);
  Assert.IsTrue(Actions.Activate);
  Assert.IsFalse(Actions.Pair);
  Assert.IsFalse(Actions.Deactivate);
  Assert.IsFalse(TerminalActions('paired', False).Revoke);
end;

procedure TFloorControllerTests.EmptyCapacityIsSentAsNull;
var
  Controller: TFloorController;
  Form: TTableForm;
  Body: TJSONObject;
begin
  Controller := TFloorController.Create(TImmediateRunner.Create, TImmediateRunner.Create,
    TImmediateRunner.Create, nil);
  try
    Form := Default(TTableForm);
    Form.RoomId := 'r1';
    Form.Identification := ' 12 ';
    Body := Controller.TableBody(Form, True);
    try
      Assert.AreEqual('12', Body.GetValue('identification').Value);
      Assert.IsTrue(Body.GetValue('capacity') is TJSONNull);
    finally
      Body.Free;
    end;
  finally
    Controller.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TFloorControllerTests);

end.
