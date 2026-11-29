unit FoodSystem.Desktop.Tests;

interface

uses
  DUnitX.TestFramework, FoodSystem.Desktop.Theme, FoodSystem.Desktop.Http;

type
  TStubTransport = class(TInterfacedObject, IHttpTransport)
  public
    Response: THttpResult;
    Url: string;
    Fail: Boolean;
    function Get(const AUrl: string): THttpResult;
  end;

  {$M+}
  [TestFixture]
  TDesktopTests = class
  private
    FDirectory, FOriginalStyle: string;
    FThemes: TThemeManager;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
  published
    [Test] procedure ThemeRoundTrip;
    [Test] procedure MissingStyleFallsBackToNative;
    [Test] procedure InvalidStyleFileIsReported;
    [Test] procedure InstalledStylesCanSwitchAtRuntime;
    [Test] procedure PreferenceWriteFailureIsSurfaced;
    [Test] procedure ShellNavigatesAndCollapses;
    [Test] procedure AccessStartsWithoutSession;
    [Test] procedure ScreensAreDesignedInDfm;
    [Test] procedure MoneyIsParsedAsIntegerCents;
    [Test] procedure LocalTimesAreSentAsUtc;
    [Test] procedure ApiErrorsBecomeFriendlyMessages;
    [Test] procedure ApiClientSendsBearerAndIfMatch;
    [Test] procedure CrudControllerRequiresSessionAndContext;
    [Test] procedure ValidHealthResponse;
    [Test] procedure HttpErrorsAreNotSuccess;
    [Test] procedure InvalidJsonIsNotSuccess;
    [Test] procedure InvalidContractIsNotSuccess;
    [Test] procedure MissingRequestIdIsNotSuccess;
    [Test] procedure WrongContentTypeIsNotSuccess;
    [Test] procedure TransportFailureIsSurfaced;
    [Test] procedure InvalidPortIsRejected;
  end;
  {$M-}

implementation

uses
  System.SysUtils, System.IOUtils, Vcl.Themes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls,
  System.JSON, System.DateUtils, Vcl.ComCtrls,
  FoodSystem.Desktop.Main, FoodSystem.Desktop.Access, FoodSystem.Desktop.Api, FoodSystem.Desktop.Crud,
  FoodSystem.Desktop.Menus, FoodSystem.Desktop.SessionClient, FoodSystem.SessionClient.Tests;

function TStubTransport.Get(const AUrl: string): THttpResult;
begin
  Url := AUrl;
  if Fail then raise EApiClientError.Create('fixture network failure');
  Result := Response;
end;

procedure TDesktopTests.Setup;
var Id: TGUID;
begin
  CreateGUID(Id);
  FDirectory := TPath.Combine(TPath.GetTempPath, 'FoodSystem.Desktop.Tests.' + GUIDToString(Id));
  TDirectory.CreateDirectory(FDirectory);
  FOriginalStyle := TStyleManager.ActiveStyle.Name;
  FThemes := TThemeManager.Create(TPath.Combine(FDirectory, 'theme.txt'));
end;

procedure TDesktopTests.TearDown;
begin
  FThemes.Free;
  TStyleManager.TrySetStyle(FOriginalStyle, False);
  // FDirectory is exclusively the unique temporary fixture created in Setup.
  TDirectory.Delete(FDirectory, True);
end;

procedure TDesktopTests.ThemeRoundTrip;
begin
  FThemes.Apply(TStyleManager.SystemStyle.Name);
  Assert.AreEqual(TStyleManager.SystemStyle.Name, TFile.ReadAllText(TPath.Combine(FDirectory, 'theme.txt'), TEncoding.UTF8));
  Assert.AreEqual('', FThemes.Restore);
end;

procedure TDesktopTests.MissingStyleFallsBackToNative;
begin
  TFile.WriteAllText(TPath.Combine(FDirectory, 'theme.txt'), 'Nonexistent fixture style', TEncoding.UTF8);
  Assert.IsTrue(FThemes.Restore <> '');
  Assert.AreEqual(TStyleManager.SystemStyle.Name, TStyleManager.ActiveStyle.Name);
end;

procedure TDesktopTests.InvalidStyleFileIsReported;
begin
  TFile.WriteAllText(TPath.Combine(FDirectory, 'invalid.vsf'), 'invalid');
  FThemes.LoadInstalledStyles(FDirectory);
  Assert.AreEqual(1, FThemes.Warnings.Count);
end;

procedure TDesktopTests.InstalledStylesCanSwitchAtRuntime;
var Name: string; Count: Integer;
begin
  FThemes.LoadInstalledStyles(TPath.Combine(ExtractFilePath(ParamStr(0)), 'styles'));
  Count := 0;
  for Name in FThemes.AvailableStyles do
  begin
    FThemes.Apply(Name);
    Assert.AreEqual(Name, TStyleManager.ActiveStyle.Name);
    Assert.AreEqual('', FThemes.Restore);
    Inc(Count);
  end;
  Assert.IsTrue(Count >= 1);
end;

procedure TDesktopTests.PreferenceWriteFailureIsSurfaced;
var Themes: TThemeManager;
begin
  TFile.WriteAllText(TPath.Combine(FDirectory, 'file'), 'fixture');
  Themes := TThemeManager.Create(TPath.Combine(FDirectory, 'file\theme.txt'));
  try
    Assert.WillRaise(procedure begin Themes.Apply(TStyleManager.SystemStyle.Name); end);
  finally
    Themes.Free;
  end;
end;

procedure TDesktopTests.ShellNavigatesAndCollapses;
var Form: TMainForm; ExpandedWidth: Integer;
begin
  Form := TMainForm.Create(nil);
  try
    Assert.AreEqual(0, Form.PageIndex);
    Form.ButtonCatalog.Click; Assert.AreEqual(4, Form.PageIndex);
    Assert.IsTrue(Form.Catalog.Visible); Assert.IsFalse(Form.Dashboard.Visible);
    Form.ShowPage(6); Assert.IsTrue(Form.Floor.Visible);
    ExpandedWidth := Form.PanelSidebar.Width;
    Form.ButtonToggleMenu.Click;
    Assert.IsTrue(Form.MenuCollapsed);
    Assert.IsTrue(Form.PanelSidebar.Width < ExpandedWidth);
    Assert.AreEqual('2', Form.ButtonAccess.Caption);
    Form.ButtonToggleMenu.Click;
    Assert.IsFalse(Form.MenuCollapsed);
    Assert.AreEqual(ExpandedWidth, Form.PanelSidebar.Width);
    Assert.AreEqual('2   Acesso', Form.ButtonAccess.Caption);
    Assert.AreEqual('6   Cardápios e preços', Form.ButtonMenus.Caption);
    Assert.WillRaise(procedure begin Form.ShowPage(99); end, EArgumentOutOfRangeException);
  finally Form.Free; end;
end;

procedure TDesktopTests.AccessStartsWithoutSession;
var Page: TAccessFrame; Host: TForm;
begin
  Host := TForm.CreateNew(nil);
  Page := TAccessFrame.Create(nil);
  try
    Page.Parent := Host;
    // Sem cliente configurado nenhuma ação fica disponível.
    Assert.IsFalse(Page.ButtonSignIn.Enabled);
    Assert.IsFalse(Page.ButtonSignOut.Enabled);
    Assert.AreEqual('', Page.SessionToken);
    Assert.IsTrue(Page.EditLogin.PasswordChar = #0);
    Assert.IsTrue(Page.EditPassword.PasswordChar = '*');
  finally Page.Free; Host.Free; end;
end;

procedure TDesktopTests.ScreensAreDesignedInDfm;
var Form: TMainForm;
begin
  // Os controles e eventos devem vir do .dfm, não de código em tempo de execução.
  Form := TMainForm.Create(nil);
  try
    Assert.IsTrue(Assigned(Form.ButtonCheckApi.OnClick));
    Assert.IsTrue(Assigned(Form.ComboBoxCompany.OnChange));
    Assert.AreEqual('Identificação', Form.Access.GroupBoxIdentification.Caption);
    Assert.AreEqual(4, Form.Dashboard.GridPanelKpis.ControlCount);
    Assert.AreEqual(3, Form.Organization.PageControlMain.PageCount);
    Assert.AreEqual(4, Form.Catalog.PageControlMain.PageCount);
    Assert.AreEqual(4, Form.Menus.PageControlMain.PageCount);
    Assert.AreEqual(3, Form.Floor.PageControlMain.PageCount);
    Assert.AreEqual(2, Form.Users.PageControlMain.PageCount);
    Assert.IsTrue(Assigned(Form.Catalog.ButtonProductSave.OnClick));
    Assert.AreEqual(2, Form.Catalog.ButtonProductSave.Tag);
    Assert.AreEqual(5, Form.Catalog.ListViewProduct.Columns.Count);
    Assert.IsTrue(Form.Catalog.ListViewProduct.GridLines);
  finally Form.Free; end;
end;

procedure TDesktopTests.MoneyIsParsedAsIntegerCents;
var Cents: Int64;
begin
  Assert.IsTrue(ParseCents('12,50', Cents)); Assert.AreEqual(Int64(1250), Cents);
  Assert.IsTrue(ParseCents('R$ 1.234,5', Cents)); Assert.AreEqual(Int64(123450), Cents);
  Assert.IsTrue(ParseCents('7', Cents)); Assert.AreEqual(Int64(700), Cents);
  Assert.IsFalse(ParseCents('-1,00', Cents));
  Assert.IsFalse(ParseCents('1,234', Cents));
  Assert.IsFalse(ParseCents('abc', Cents));
  Assert.AreEqual('1234,05', FormatCents(123405));
end;

procedure TDesktopTests.LocalTimesAreSentAsUtc;
var Local: TDateTime; Text: string;
begin
  Local := EncodeDateTime(2026, 3, 1, 12, 0, 0, 0);
  Text := LocalToUtcIso(DateOf(Local), TimeOf(Local));
  Assert.AreEqual(FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Local)), Text);
  Assert.AreEqual('01/03/2026 12:00', UtcIsoToLocalText(Text));
  Assert.AreEqual('salon', ChannelCode(0)); Assert.AreEqual('delivery', ChannelCode(1));
end;

procedure TDesktopTests.ApiErrorsBecomeFriendlyMessages;
begin
  Assert.Contains(FriendlyError('price_overlap'), 'sobreposta');
  Assert.Contains(FriendlyError('required_field:unit_id'), 'unit_id');
  Assert.Contains(FriendlyError('permission_denied'), 'permissão');
  Assert.Contains(FriendlyError('something_new'), 'something_new');
end;

procedure TDesktopTests.ApiClientSendsBearerAndIfMatch;
var Transport: TAdminTransportFixture; Client: TApiClient; Row: TJSONObject;
begin
  Transport := TAdminTransportFixture.Create;
  Client := TApiClient.Create(Transport, 8080);
  try
    Transport.Response.StatusCode := 200; Transport.Response.ContentType := 'application/json';
    Transport.Response.Content := '{"id":"x","version":3}';
    Row := Client.Put('token-fixture', '/v1/companies/c/units/x', '{"code":"UN"}', 2);
    try Assert.AreEqual(Int64(3), JsonInt(Row, 'version')); finally Row.Free; end;
    Assert.AreEqual('PUT', Transport.LastRequest.Method);
    Assert.AreEqual('"2"', Transport.LastRequest.IfMatch);
    Assert.AreEqual('token-fixture', Transport.LastRequest.Token);
    Transport.Response.StatusCode := 409; Transport.Response.Content := '{"error":"duplicate_record","request_id":"r"}';
    Assert.WillRaise(procedure begin Client.Post('t', '/v1/x', '{}').Free; end, EApiError);
    try
      Client.Post('t', '/v1/x', '{}').Free;
    except
      on E: EApiError do Assert.AreEqual('duplicate_record', E.Code);
    end;
  finally Client.Free; end;
end;

procedure TDesktopTests.CrudControllerRequiresSessionAndContext;
var Host: TForm; List: TListView; Controller: TCrudController; Session: TDesktopSession; Status: string;
begin
  Host := TForm.CreateNew(nil);
  Session := TDesktopSession.Create(TApiClient.Create(TAdminTransportFixture.Create, 8080));
  try
    List := TListView.Create(Host); List.Parent := Host; List.ViewStyle := vsReport;
    Controller := TCrudController.Create(Host);
    Controller.ListView := List; Controller.Columns := ['name'];
    Controller.OnPath := function: string begin Result := ''; end;
    Controller.OnStatus := procedure(AText: string) begin Status := AText; end;
    Controller.Refresh;
    Assert.Contains(Status, 'Acesso'); // sem sessão nenhum pedido é feito
    Controller.Session := Session;
    Session.SignedIn(StringOfChar('a', 64), TJSONObject.ParseJSONValue('{"permissions":["catalog.read"],"companies":[]}') as TJSONObject);
    Controller.Refresh;
    Assert.Contains(Status, 'Selecione'); // sem empresa/filial escolhida
    Assert.IsTrue(Session.HasPermission('catalog.read'));
    Assert.IsFalse(Session.HasPermission('catalog.write'));
    Assert.IsFalse(Controller.Runner.Busy);
  finally Host.Free; Session.Free; end;
end;

function Stub(out ATransport: TStubTransport): IHealthClient;
begin
  ATransport := TStubTransport.Create;
  ATransport.Response.StatusCode := 200;
  ATransport.Response.ContentType := 'application/json';
  ATransport.Response.Content := '{"status":"ok"}';
  ATransport.Response.RequestId := 'fixture-id';
  Result := TApiHealthClient.Create(8080, ATransport);
end;

procedure TDesktopTests.ValidHealthResponse;
var Transport: TStubTransport; Client: IHealthClient;
begin
  Client := Stub(Transport);
  Transport.Response.ContentType := 'application/json; charset=utf-8';
  Assert.AreEqual('fixture-id', Client.Check.RequestId);
  Assert.AreEqual('http://127.0.0.1:8080/health', Transport.Url);
end;

procedure TDesktopTests.HttpErrorsAreNotSuccess;
var Transport: TStubTransport; Client: IHealthClient;
begin
  Client := Stub(Transport); Transport.Response.StatusCode := 500;
  Assert.WillRaise(procedure begin Client.Check; end, EApiClientError);
end;

procedure TDesktopTests.InvalidJsonIsNotSuccess;
var Transport: TStubTransport; Client: IHealthClient;
begin
  Client := Stub(Transport); Transport.Response.Content := 'invalid';
  Assert.WillRaise(procedure begin Client.Check; end, EApiClientError);
end;

procedure TDesktopTests.InvalidContractIsNotSuccess;
var Transport: TStubTransport; Client: IHealthClient;
begin
  Client := Stub(Transport); Transport.Response.Content := '{"status":true}';
  Assert.WillRaise(procedure begin Client.Check; end, EApiClientError);
end;

procedure TDesktopTests.MissingRequestIdIsNotSuccess;
var Transport: TStubTransport; Client: IHealthClient;
begin
  Client := Stub(Transport); Transport.Response.RequestId := '';
  Assert.WillRaise(procedure begin Client.Check; end, EApiClientError);
end;

procedure TDesktopTests.WrongContentTypeIsNotSuccess;
var Transport: TStubTransport; Client: IHealthClient;
begin
  Client := Stub(Transport); Transport.Response.ContentType := 'text/html';
  Assert.WillRaise(procedure begin Client.Check; end, EApiClientError);
end;

procedure TDesktopTests.TransportFailureIsSurfaced;
var Transport: TStubTransport; Client: IHealthClient;
begin
  Client := Stub(Transport); Transport.Fail := True;
  Assert.WillRaise(procedure begin Client.Check; end, EApiClientError);
end;

procedure TDesktopTests.InvalidPortIsRejected;
begin
  Assert.WillRaise(procedure
    var Client: IHealthClient;
    begin Client := TApiHealthClient.Create(0, TStubTransport.Create); end, EArgumentException);
end;

initialization
  TDUnitX.RegisterTestFixture(TDesktopTests);
end.
