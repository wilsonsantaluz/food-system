unit RhemAliceFood.Desktop.Shell.Tests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.JSON, RhemAliceFood.Desktop.Shell.Context,
  RhemAliceFood.Desktop.Reports.DashboardData, RhemAliceFood.Desktop.Reports.DashboardController;

type
  [TestFixture]
  TShellTests = class
  public
    [Test] procedure MenuFollowsPermissions;
    [Test] procedure DashboardCountsOnlyTodaysPaidSales;
  end;

implementation

procedure TShellTests.MenuFollowsPermissions;
var
  Access: TMenuAccess;
begin
  Access := MenuAccess(
    function(ACode: string): Boolean
    begin
      Result := ACode = 'prices.read';
    end);
  Assert.IsTrue(Access.Menus);
  Assert.IsFalse(Access.Catalog);
end;

procedure TShellTests.DashboardCountsOnlyTodaysPaidSales;
var
  Data: TJSONValue;
  Info: TDashboardData;
begin
  Data := TJSONObject.ParseJSONValue('{"orders":{"data":[' +
    '{"id":"1","status":"paid","business_date":"2026-12-07","channel":"counter","total_cents":1500},' +
    '{"id":"2","status":"paid","business_date":"2026-12-06","channel":"counter","total_cents":900},' +
    '{"id":"3","status":"open","business_date":"2026-12-07","table_id":"t1","total_cents":700}]},' +
    '"rooms":{"data":[]},"tables":{"data":[{"id":"t1","identification":"1"}]},"cash":null}');
  try
    Info := BuildDashboard(Data as TJSONObject, 'Filial', '2026-12-07');
    Assert.AreEqual(Int64(1500), Info.SalesCents);
    Assert.AreEqual(2, Info.OrdersToday);
    Assert.AreEqual('3', Info.Tables[0].OrderId);
    Assert.IsTrue(Info.CashAvailable);
    Assert.IsFalse(Info.CashOpen);
  finally
    Data.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellTests);

end.
