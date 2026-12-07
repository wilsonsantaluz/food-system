unit RhemAliceFood.Desktop.SelfService.Tests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.JSON, RhemAliceFood.Desktop.SelfService.Controllers,
  RhemAliceFood.Desktop.PublicPanel.Controller;

type
  [TestFixture]
  TSelfServiceTests = class
  public
    [Test] procedure KindIsSentOnlyWhenCreating;
    [Test] procedure PanelNeedsAChannel;
    [Test] procedure PanelAddressFallsBackToThisComputer;
  end;

implementation

procedure TSelfServiceTests.KindIsSentOnlyWhenCreating;
begin
  Assert.Contains(TerminalBody('', 'Mesa 1', True, True), '"kind":"display"');
  Assert.DoesNotContain(TerminalBody('abc', 'Mesa 1', True, True), 'kind');
end;

procedure TSelfServiceTests.PanelNeedsAChannel;
var
  Settings: TPanelSettings;
  Body: string;
begin
  Settings := Default(TPanelSettings);
  Settings.DisplayName := 'Painel';
  Assert.AreNotEqual('', PanelBody(Settings, Body));
  Assert.AreEqual('', Body);
end;

procedure TSelfServiceTests.PanelAddressFallsBackToThisComputer;
var
  Deployment: TJSONValue;
begin
  Assert.AreEqual('http://127.0.0.1:8090/painel', PanelAddressOf(nil).Url);
  Deployment := TJSONObject.ParseJSONValue('{"setup_urls":["http://10.0.0.5:8090/setup"]}');
  try
    Assert.AreEqual('http://10.0.0.5:8090/painel', PanelAddressOf(Deployment as TJSONObject).Url);
  finally
    Deployment.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TSelfServiceTests);

end.
