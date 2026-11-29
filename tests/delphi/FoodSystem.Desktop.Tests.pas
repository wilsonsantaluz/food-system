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
    [Test] procedure ListingFiltersExamples;
    [Test] procedure FormFieldsArePresentationOnly;
    [Test] procedure AccessStartsWithoutSession;
    [Test] procedure ScreensAreDesignedInDfm;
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
  FoodSystem.Desktop.Main, FoodSystem.Desktop.Listing, FoodSystem.Desktop.RecordForm,
  FoodSystem.Desktop.Access;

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
    Form.ButtonListing.Click; Assert.AreEqual(1, Form.PageIndex);
    Assert.IsTrue(Form.Listing.Visible); Assert.IsFalse(Form.Dashboard.Visible);
    Form.ShowPage(2); Assert.AreEqual(2, Form.PageIndex);
    ExpandedWidth := Form.PanelSidebar.Width;
    Form.ButtonToggleMenu.Click;
    Assert.IsTrue(Form.MenuCollapsed);
    Assert.IsTrue(Form.PanelSidebar.Width < ExpandedWidth);
    Assert.AreEqual('4', Form.ButtonAccess.Caption);
    Form.ButtonToggleMenu.Click;
    Assert.IsFalse(Form.MenuCollapsed);
    Assert.AreEqual(ExpandedWidth, Form.PanelSidebar.Width);
    Assert.AreEqual('4   Acesso', Form.ButtonAccess.Caption);
    Assert.WillRaise(procedure begin Form.ShowPage(99); end, EArgumentOutOfRangeException);
  finally Form.Free; end;
end;

procedure TDesktopTests.ListingFiltersExamples;
var Page: TListingFrame; Host: TForm;
begin
  Host := TForm.CreateNew(nil);
  Page := TListingFrame.Create(nil);
  try
    Page.Parent := Host;
    Page.SetItems([TListingItem.New('1', 'Alpha', 'Fictício'), TListingItem.New('2', 'Beta', 'Fictício')]);
    Assert.AreEqual(2, Page.ListViewItems.Items.Count);
    Page.EditFilter.Text := 'ALPHA'; Assert.AreEqual(1, Page.ListViewItems.Items.Count);
    Page.EditFilter.Text := 'not found'; Assert.AreEqual(0, Page.ListViewItems.Items.Count);
    Assert.IsTrue(Page.LabelEmpty.Visible);
    Page.EditFilter.Clear; Assert.AreEqual(2, Page.ListViewItems.Items.Count);
    Assert.IsFalse(Page.LabelEmpty.Visible);
  finally Page.Free; Host.Free; end;
end;

procedure TDesktopTests.FormFieldsArePresentationOnly;
var Page: TRecordFormFrame; Host: TForm;
begin
  Host := TForm.CreateNew(nil);
  Page := TRecordFormFrame.Create(nil);
  try
    Page.Parent := Host;
    Page.EditDescription.Text := 'Fixture'; Page.EditNote.Text := 'Fixture 2';
    Assert.IsFalse(Page.ButtonSave.Enabled);
    Page.ButtonClearPreview.Click;
    Assert.AreEqual('', Page.EditDescription.Text); Assert.AreEqual('', Page.EditNote.Text);
  finally Page.Free; Host.Free; end;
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
    Assert.IsTrue(Assigned(Form.ComboBoxStyle.OnChange));
    Assert.AreEqual('Identificação', Form.Access.GroupBoxIdentification.Caption);
    Assert.IsTrue(Assigned(Form.Access.ButtonSignIn.OnClick));
    Assert.AreEqual(4, Form.Dashboard.GridPanelKpis.ControlCount);
    Assert.AreEqual(3, Form.Listing.ListViewItems.Columns.Count);
  finally Form.Free; end;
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
