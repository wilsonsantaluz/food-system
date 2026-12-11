unit RhemAliceFood.Desktop.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Desktop.Core.Theme, RhemAliceFood.Desktop.Core.Http;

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
    [Test] procedure ProductStyleFontsAndMenuSurfacesMatchTokens;
    [Test] procedure ProcessMenuFontMatchesRhemaAcrossThemes;
    [Test] procedure PreferenceWriteFailureIsSurfaced;
    [Test] procedure ShellNavigatesAndCollapses;
    [Test] procedure LoginFormStartsEmpty;
    [Test] procedure DashboardShowsUnavailableUntilDemo;
    [Test] procedure ScreensAreDesignedInDfm;
    [Test] procedure MoneyIsParsedAsIntegerCents;
    [Test] procedure EscPosEncodesPortugueseAndCuts;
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
  System.SysUtils, System.Classes, System.Types, System.IOUtils, Vcl.Themes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls,
  System.JSON, System.DateUtils, Vcl.ComCtrls, Vcl.Graphics, Vcl.StyleAPI, Vcl.Styles,
  RhemAliceFood.Desktop.Core.StyleSource, RhemAliceFood.UI.Theme,
  RhemAliceFood.Desktop.Shell.Main, RhemAliceFood.Desktop.Core.Icons, RhemAliceFood.Desktop.Shell.Login, RhemAliceFood.Desktop.Reports.DashboardFrame, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Crud,
  RhemAliceFood.Desktop.Catalog.MenusController, RhemAliceFood.Desktop.Core.SessionClient, RhemAliceFood.SessionClient.Tests,
  RhemAliceFood.UI.DataGrid, RhemAliceFood.UI.Controls, RhemAliceFood.Desktop.Printing.EscPos, RhemAliceFood.Desktop.Cash.OpenForm,
  RhemAliceFood.Desktop.Orders.ItemPickerForm, RhemAliceFood.Desktop.Orders.PaymentForm, RhemAliceFood.Desktop.Orders.NewOrderForm,
  RhemAliceFood.Desktop.SelfService.ServiceRequestsForm, RhemAliceFood.Desktop.Operations.NetworkForm,
  RhemAliceFood.Desktop.Orders.PaymentEntryForm, RhemAliceFood.Desktop.Customers.PickerForm, RhemAliceFood.Desktop.Orders.FeesForm,
  RhemAliceFood.Desktop.Cash.CloseForm, RhemAliceFood.Desktop.Printing.StationForm, RhemAliceFood.Desktop.Identity.FirstRunForm,
  RhemAliceFood.Desktop.Cash.MovementForm, RhemAliceFood.Desktop.Users.AccessCenterFrame,
  RhemAliceFood.Desktop.Operations.EmailSettingsForm, RhemAliceFood.Desktop.Identity.PasswordRecoveryForm, RhemAliceFood.Desktop.Users.InviteForm;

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
  FDirectory := TPath.Combine(TPath.GetTempPath, 'RhemAliceFood.Desktop.Tests.' + GUIDToString(Id));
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

procedure TDesktopTests.ProductStyleFontsAndMenuSurfacesMatchTokens;
var FileName: string; Source: TSeStyleSource; Stream: TMemoryStream;
  Style: TCustomStyleServices; Font: TSeStyleFont; Tokens: TRhemTokens;
  Bitmap: TBitmap; DPI: Integer;

  procedure CheckObjectFonts(O: TSeStyleObject);
  var I: Integer;
  begin
    Assert.AreEqual(TRhemMetrics.FontName, O.Font.Name, O.Name);
    Assert.AreEqual(TRhemMetrics.FontSize, O.Font.Size, O.Name);
    for I := 0 to O.Count - 1 do CheckObjectFonts(O.Objects[I]);
  end;

begin
  for FileName in TDirectory.GetFiles(TPath.Combine(ExtractFilePath(ParamStr(0)), 'styles'), '*.vsf') do
  begin
    Source := TSeStyleSource.Create(nil);
    Stream := TMemoryStream.Create;
    try
      Source.LoadFromFile(FileName);
      if not TRhemTheme.IsProductStyle(Source.Name) then Continue;
      Tokens := TRhemTheme.ProductTokens(RhemLuminance(Source.SysColors[clWindow]) < 0.5);
      CustomizeProductStyle(Source);
      for Font := Low(TSeStyleFont) to High(TSeStyleFont) do
      begin
        Assert.AreEqual(TRhemMetrics.FontName, Source.Fonts[Font].Name, Source.Name);
        Assert.AreEqual(TRhemMetrics.FontSize, Source.Fonts[Font].Size, Source.Name);
      end;
      for var I := 0 to Source.Count - 1 do CheckObjectFonts(Source.Objects[I]);
      Assert.AreEqual(Integer(Tokens.Surface), Integer(Source.SysColors[clMenu]));
      Source.SaveToStream(Stream); Stream.Position := 0;
      Style := TCustomStyle.LoadFromStream(Stream);
      Assert.IsNotNull(Style, 'Adapted VSF must reload');
      try
        Assert.AreEqual(Integer(Tokens.TextDisabled), Integer(Style.GetStyleFontColor(sfPopupMenuItemTextDisabled)));
        Bitmap := TBitmap.Create;
        try
          Bitmap.SetSize(180, 90);
          for DPI in [96, 144, 192] do
          begin
            Bitmap.Canvas.Brush.Color := clFuchsia;
            Bitmap.Canvas.FillRect(Rect(0, 0, 180, 90));
            Style.DrawElement(Bitmap.Canvas.Handle, Style.GetElementDetails(tmPopupBackground),
              Rect(0, 0, 180, 90), nil, DPI);
            Assert.AreEqual(Integer(Tokens.Surface), Integer(Bitmap.Canvas.Pixels[90, 45]), Source.Name);
            Style.DrawElement(Bitmap.Canvas.Handle, Style.GetElementDetails(tmPopupItemHot),
              Rect(5, 5, 175, 85), nil, DPI);
            Assert.AreEqual(Integer(Tokens.SurfaceHover), Integer(Bitmap.Canvas.Pixels[90, 45]), Source.Name);
          end;
        finally Bitmap.Free; end;
      finally Style.Free; end;
    finally Stream.Free; Source.Free; end;
  end;
end;

procedure TDesktopTests.ProcessMenuFontMatchesRhemaAcrossThemes;
var Name: string;
begin
  FThemes.LoadInstalledStyles(TPath.Combine(ExtractFilePath(ParamStr(0)), 'styles'));
  Assert.AreEqual(0, FThemes.Warnings.Count, FThemes.Warnings.Text);
  for Name in FThemes.AvailableStyles do
  begin
    FThemes.Apply(Name, False);
    Assert.AreEqual(TRhemMetrics.FontName, Screen.MenuFont.Name);
    Assert.AreEqual(TRhemMetrics.FontSize, Screen.MenuFont.Size);
    Assert.AreEqual(96, Screen.MenuFont.PixelsPerInch);
    Assert.AreEqual(TRhemMetrics.FontName, Screen.HintFont.Name);
    Assert.AreEqual(TRhemMetrics.FontName, Screen.MessageFont.Name);
    Assert.AreEqual(TRhemMetrics.FontName, Application.DefaultFont.Name);
  end;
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
var Form: TMainForm; ExpandedWidth: Integer; Requests: TServiceRequestsForm; Network: TNetworkForm;
  Access: TAccessCenterFrame; Report: TJSONObject; Rows: TJSONArray; QrBitmap: TBitmap;
begin
  Form := TMainForm.Create(nil);
  try
    Assert.AreEqual(0, Form.PageIndex);
    // O clique no menu do Catálogo mostra o aviso do console web (diálogo); a página em si abre por ShowPage.
    Form.ShowPage(2); Assert.AreEqual(2, Form.PageIndex);
    Assert.IsTrue(Form.Catalog.Visible); Assert.IsFalse(Form.Dashboard.Visible);
    Assert.AreEqual('Catálogo  /  Catálogo', Form.LabelPageTitle.Caption); // trilha: grupo / página
    Form.ShowPage(1); Assert.IsTrue(Form.Floor.Visible);
    // Central de acesso é página do menu (frame), não modal.
    Form.ShowPage(12); Assert.AreEqual('Principal  /  Central de acesso', Form.LabelPageTitle.Caption);
    // Caixa (página 6): trilha, botões ligados no .dfm e tela fechada antes do login.
    Form.ShowPage(6); Assert.IsTrue(Form.Cash.Visible);
    Assert.AreEqual('Operação  /  Caixa', Form.LabelPageTitle.Caption);
    Assert.IsTrue(Assigned(Form.Cash.ButtonOpen.OnClick) and Assigned(Form.Cash.ButtonClose.OnClick) and
      Assigned(Form.Cash.ButtonNewMovement.OnClick));
    Assert.IsTrue(Form.Cash.OpenCard.Visible); Assert.IsFalse(Form.Cash.SessionBody.Visible);
    // Pedidos (página 7): abas de pedidos e ações ligadas no .dfm; sem pedido, o corpo some.
    Form.ShowPage(7); Assert.IsTrue(Form.Orders.Visible);
    Assert.AreEqual('Operação  /  Pedidos', Form.LabelPageTitle.Caption);
    Assert.IsTrue(Assigned(Form.Orders.TabsOrders.OnChange) and Assigned(Form.Orders.ButtonPay.OnClick) and
      Assigned(Form.Orders.ButtonAddItem.OnClick) and Assigned(Form.Orders.ButtonStage.OnClick));
    Assert.IsFalse(Form.Orders.OrderBody.Visible);
    // Fase 9.4: itens do tablet na mesma comanda (coluna Origem) e atualização periódica pelo .dfm.
    Assert.AreEqual('origin_label', TRhemGridColumn(Form.Orders.GridItems.Header.Columns[6]).FieldName);
    Assert.AreEqual(15000, Integer(Form.Orders.TimerRefresh.Interval));
    Assert.IsTrue(Assigned(Form.Orders.TimerRefresh.OnTimer));
    // Fase 9.5: o sino é a central de chamados das mesas (consulta só com sessão e permissão).
    Assert.AreEqual(5000, Integer(Form.TimerRequests.Interval));
    Assert.IsFalse(Form.TimerRequests.Enabled);
    // Alerta do sino: pisca, aviso fixo com eventos do .dfm e coluna Chamado nos terminais.
    Assert.IsFalse(Form.TimerBlink.Enabled);
    Assert.IsTrue(Assigned(Form.TimerBlink.OnTimer));
    Assert.IsFalse(Form.CardRequestAlert.Visible);
    Assert.IsTrue(Assigned(Form.ButtonAlertOpen.OnClick));
    Assert.IsTrue(Assigned(Form.ButtonAlertDismiss.OnClick));
    Assert.AreEqual('service_call', TRhemGridColumn(Form.Floor.GridTerminal.Header.Columns[6]).FieldName);
    Assert.IsFalse(Form.LabelNotificationCount.Visible);
    Assert.AreEqual('Pedir a conta', TServiceRequestsForm.KindLabel('bill'));
    Assert.AreEqual('Visto', TServiceRequestsForm.StatusLabel('acknowledged'));
    Requests := TServiceRequestsForm.Create(nil);
    try
      Assert.AreEqual('kind_label', TRhemGridColumn(Requests.GridRequests.Header.Columns[2]).FieldName);
      Assert.IsTrue(Assigned(Requests.ButtonAcknowledge.OnClick) and Assigned(Requests.ButtonResolve.OnClick) and
        Assigned(Requests.TimerRefresh.OnTimer));
    finally
      Requests.Free;
    end;
    // Fase 9.6: "Rede e tablets" na aba Terminais; diagnóstico traduzido e QR Code do endereço.
    Assert.IsTrue(Assigned(Form.Floor.ButtonTerminalNetwork.OnClick));
    Network := TNetworkForm.Create(nil);
    try
      Assert.AreEqual('status_label', TRhemGridColumn(Network.GridStatus.Header.Columns[1]).FieldName);
      Assert.IsTrue(Assigned(Network.ButtonTest.OnClick) and Assigned(Network.ComboAddress.OnChange) and
        Assigned(Network.TabQr.OnChange) and Assigned(Network.GridStatus.OnGetCellTone));
    finally
      Network.Free;
    end;
    Report := TJSONObject.ParseJSONValue('{"server":{"host_name":"caixa","process":"service"},' +
      '"service":{"name":"RhemAliceFoodServer","installed":true,"state":"running"},' +
      '"http":{"bind":"0.0.0.0","port":8090},"https":{"enabled":true,"port":8443,"certificate":{"found":true,' +
      '"days_left":10,"subject":"caixa","issuer":"RhemAlice-Food CA local","thumbprint":"AB",' +
      '"not_after":"2027-01-01T00:00:00Z"}},"web":{"published":false,"root":"web","updated_at":null},' +
      '"firewall":{"checked":true,"http_open":true,"https_open":false},"addresses":["192.168.0.10"],' +
      '"ca_certificate":{"available":true,"url":"http://192.168.0.10:8090/rhemalice-food-ca.crt"}}') as TJSONObject;
    try
      Rows := TNetworkForm.StatusRows(Report);
      try
        Assert.AreEqual(8, Rows.Count);
        Assert.AreEqual('Em execução', JsonText(Rows.Items[0] as TJSONObject, 'status_label'));
        Assert.AreEqual('Vence em 10 dias', JsonText(Rows.Items[3] as TJSONObject, 'status_label'));
        Assert.AreEqual('warning', JsonText(Rows.Items[3] as TJSONObject, 'tone'));
        Assert.AreEqual('danger', JsonText(Rows.Items[4] as TJSONObject, 'tone')); // React não publicado
        Assert.AreEqual('Bloqueado', JsonText(Rows.Items[5] as TJSONObject, 'status_label'));
      finally
        Rows.Free;
      end;
    finally
      Report.Free;
    end;
    // Central de acesso (frame do menu): cartões com os endereços reais e ações ligadas.
    Access := TAccessCenterFrame.Create(nil);
    try
      Access.Preview;
      // Um cartão por destino distinto (BuildCards): início, PDV, pedidos, cozinha, painel, tablet e setup.
      Assert.AreEqual(7, Access.ScrollCards.ControlCount);
      Assert.AreEqual('Página inicial', TRhemCard(Access.ScrollCards.Controls[0]).Title);
      Assert.IsTrue(TRhemCard(Access.ScrollCards.Controls[1]).Hint.Contains('/pdv'));
      Assert.IsTrue(Assigned(Access.ButtonNetwork.OnClick) and Assigned(Access.ButtonRefresh.OnClick));
    finally
      Access.Free;
    end;
    Assert.IsTrue(TNetworkForm.IssueText('https_disabled').Contains('HTTPS'));
    Assert.AreEqual('codigo_novo', TNetworkForm.IssueText('codigo_novo'));
    QrBitmap := TBitmap.Create;
    try
      TNetworkForm.PaintQr('https://192.168.0.10:8443/tablet', QrBitmap, 4);
      Assert.IsTrue(QrBitmap.Width >= 25 * 4);
      Assert.AreEqual(QrBitmap.Width, QrBitmap.Height);
      Assert.AreEqual(Integer(clWhite), Integer(QrBitmap.Canvas.Pixels[0, 0])); // margem branca
      Assert.AreEqual(Integer(clBlack), Integer(QrBitmap.Canvas.Pixels[2 * 4, 2 * 4])); // padrão de posição
    finally
      QrBitmap.Free;
    end;
    Form.ShowPage(1);
    ExpandedWidth := Form.PanelSidebar.Width;
    Form.NavCollapseClick(nil);
    Assert.IsTrue(Form.MenuCollapsed);
    Assert.IsTrue(Form.PanelSidebar.Width < ExpandedWidth);
    Assert.IsFalse(Form.LabelNavCatalog.Visible);
    Assert.AreEqual('Catálogo', Form.NavCatalog.Hint); // nome continua na dica
    Form.NavCollapseClick(nil);
    Assert.IsFalse(Form.MenuCollapsed);
    Assert.AreEqual(ExpandedWidth, Form.PanelSidebar.Width);
    Assert.IsTrue(Form.LabelNavCatalog.Visible);
    Assert.WillRaise(procedure begin Form.ShowPage(99); end, EArgumentOutOfRangeException);
  finally Form.Free; end;
end;

procedure TDesktopTests.LoginFormStartsEmpty;
var Form: TLoginForm;
begin
  Form := TLoginForm.Create(nil);
  try
    Assert.AreEqual('', Form.EditLogin.Text);
    Assert.IsTrue(Form.EditPassword.PasswordChar = '*');
    Assert.IsTrue(Form.ButtonSignIn.Kind = bkPrimary); // Enter nos campos entra (EditKeyPress)
    Assert.AreEqual('', Form.Token);
    Assert.Contains(Form.LabelVersion.Caption, AppVersion);
  finally Form.Free; end;
end;

procedure TDesktopTests.DashboardShowsUnavailableUntilDemo;
var Form: TMainForm; Data: TDashboardData;
begin
  Form := TMainForm.Create(nil);
  try
    Data := Default(TDashboardData);
    Data.EstablishmentName := 'Unidade fixture'; Data.TablesAvailable := True;
    SetLength(Data.Tables, 2);
    Data.Tables[0].Identification := 'M01'; Data.Tables[1].Identification := 'M02';
    Form.Dashboard.ShowData(Data);
    // Sem permissão de pedidos: nada de valores inventados; mesas reais, livres.
    Assert.AreEqual(#8212, Form.Dashboard.MetricSales.Title);
    Assert.AreEqual(2, Form.Dashboard.FlowPanelTables.ControlCount); // um bloco por mesa
    Data.OrdersAvailable := True; Data.SalesCents := 1250; Data.OrdersToday := 3; Data.PaidCount := 1;
    Data.Tables[0].OrderId := 'pedido-1';
    Form.Dashboard.ShowData(Data);
    Assert.AreEqual('3', Form.Dashboard.MetricOrders.Title);
    Assert.AreEqual('1 / 2', Form.Dashboard.MetricTables.Title);
  finally Form.Free; end;
end;

procedure TDesktopTests.ScreensAreDesignedInDfm;
var Form: TMainForm;
begin
  // Os controles, ícones e eventos devem vir do .dfm, não de código em tempo de execução.
  Form := TMainForm.Create(nil);
  try
    Assert.IsTrue(Assigned(Form.PanelTheme.OnClick));
    Assert.IsTrue(Assigned(Form.ComboBoxCompany.OnChange));
    Assert.IsTrue(Assigned(Form.NavCatalog.OnClick));
    Assert.AreEqual(63, IconsModule.ImageCollectionLight.Count);
    Assert.IsTrue(Form.VirtualImageNavCatalog.ImageCollection <> nil);
    Assert.AreEqual(4, Form.Dashboard.MetricsRow.ControlCount);
    Assert.AreEqual(4, Form.Organization.CardPanelMain.CardCount); // grupos, empresas, filiais, fiscal
    Assert.AreEqual(5, Form.Catalog.CardPanelMain.CardCount);
    Assert.IsTrue(Assigned(Form.Catalog.PickerProduct.OnImageSelected));
    Assert.AreEqual(5, Form.Menus.CardPanelMain.CardCount);
    Assert.AreEqual(4, Form.Floor.CardPanelMain.CardCount); // ambientes, mesas, mapa, terminais
    Assert.AreEqual(4, Form.Floor.TabsMain.TabCount);
    // Fase 9.2: terminais de autoatendimento no Salão e Mesas, com TRhemDataGrid e ações no .dfm.
    Assert.IsTrue(Form.Floor.GridTerminal.SearchBox = Form.Floor.SearchTerminal);
    Assert.IsTrue(Form.Floor.GridTerminal.RowActions = Form.Floor.PopupTerminalActions);
    Assert.IsTrue(Assigned(Form.Floor.ButtonTerminalCode.OnClick));
    Assert.IsTrue(Assigned(Form.Floor.ButtonTerminalRevoke.OnClick));
    Assert.AreEqual(3, Form.Floor.ButtonTerminalSave.Tag);
    Assert.IsTrue(Form.Floor.GridRoom.SearchBox = Form.Floor.SearchRoom);
    Assert.IsTrue(Assigned(Form.Floor.ButtonRoomSave.OnClick));
    Assert.IsTrue(Assigned(Form.Floor.ButtonHeaderNew.OnClick));
    Assert.AreEqual(2, Form.Users.CardPanelMain.CardCount);
    // Fase 6: fila, setores e categorias; F5 imprime o trabalho selecionado.
    Assert.AreEqual(4, Form.Printing.CardPanelMain.CardCount); // fila, setores, categorias, NFC-e
    Assert.IsTrue(Assigned(Form.Printing.ButtonNfceRetransmit.OnClick));
    Assert.IsTrue(Assigned(Form.Organization.PickerCompanyLogo.OnImageSelected));
    Assert.IsTrue(Form.Printing.GridSector.SearchBox = Form.Printing.SearchSector);
    Assert.IsTrue(Assigned(Form.Printing.ButtonPrint.OnClick));
    Assert.IsTrue(Assigned(Form.Printing.TimerQueue.OnTimer));
    Assert.IsFalse(Form.Printing.TimerQueue.Enabled and not Form.Printing.CheckAutoPrint.Checked);
    Assert.AreEqual(0, Form.Catalog.ButtonProductSave.Tag);
    // Modais dos Pedidos: o .dfm carrega e os eventos estão ligados.
    with TCashOpenForm.Create(nil) do try Assert.IsTrue(Assigned(ButtonOpen.OnClick)); finally Free; end;
    with TItemPickerForm.Create(nil) do try Assert.IsTrue(GridProducts.SearchBox = SearchProducts); finally Free; end;
    with TPaymentForm.Create(nil) do try Assert.IsTrue(Assigned(ButtonCash.OnClick) and Assigned(ButtonFinish.OnClick)); finally Free; end;
    with TPaymentEntryForm.Create(nil) do try Assert.IsTrue(Assigned(ButtonSave.OnClick)); finally Free; end;
    with TCustomerPickerForm.Create(nil) do try Assert.IsTrue(Assigned(ButtonSelect.OnClick)); finally Free; end;
    with TOrderFeesForm.Create(nil) do try Assert.IsTrue(Assigned(ButtonSave.OnClick)); finally Free; end;
    with TCashCloseForm.Create(nil) do try Assert.IsTrue(Assigned(ButtonClose.OnClick)); finally Free; end;
    with TStationForm.Create(nil) do try Assert.IsTrue(Assigned(ButtonSave.OnClick)); finally Free; end;
    // Administração de e-mail, recuperação e convite: DFM carrega e ações estão ligadas.
    with TEmailSettingsForm.Create(nil) do try
      Assert.IsTrue(Assigned(ButtonSave.OnClick) and Assigned(ButtonTest.OnClick));
      Assert.AreEqual(3, ComboSecurity.Items.Count);
    finally Free; end;
    with TPasswordRecoveryForm.Create(nil) do try
      Assert.IsTrue(Assigned(ButtonRequest.OnClick) and Assigned(ButtonReset.OnClick));
    finally Free; end;
    with TInviteUserForm.Create(nil) do try
      Assert.IsTrue(Assigned(ButtonInvite.OnClick));
    finally Free; end;
    with TCashMovementForm.Create(nil) do try Assert.AreEqual(2, ComboKind.Items.Count); finally Free; end;
    with TFirstAdminForm.Create(nil) do try Assert.IsTrue(Assigned(ButtonCreate.OnClick)); finally Free; end;
    with TNewOrderForm.Create(nil) do try Assert.AreEqual(4, ComboChannel.Items.Count); finally Free; end;
    Assert.AreEqual(3, Form.StatusBarMain.Panels.Count);
    Assert.Contains(Form.StatusBarMain.Panels[2].Text, AppVersion);
  finally Form.Free; end;
end;

procedure TDesktopTests.EscPosEncodesPortugueseAndCuts;
var Data: TBytes;
begin
  // ESC @, ESC t 2 (página 850), texto com acento em CP850 (ç = $87, ã = $C6), LF e corte GS V 66 0.
  Data := TEscPos.Encode('Açaí'#13#10'Pão');
  Assert.AreEqual(Integer($1B), Integer(Data[0])); Assert.AreEqual(Integer($40), Integer(Data[1]));
  Assert.AreEqual(Integer($74), Integer(Data[3])); Assert.AreEqual(2, Integer(Data[4]));
  Assert.AreEqual(Integer($87), Integer(Data[6]));
  Assert.AreEqual(10, Integer(Data[9]));
  Assert.AreEqual(Integer($C6), Integer(Data[11]));
  Assert.AreEqual(Integer($1D), Integer(Data[Length(Data) - 4]));
  Assert.AreEqual(0, Integer(Data[Length(Data) - 1]));
  Assert.AreEqual(Length(Data) - 4, Length(TEscPos.Encode('Açaí'#13#10'Pão', False)));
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
  Text := LocalToUtcIso(Local);
  Assert.AreEqual(FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Local)), Text);
  Assert.AreEqual('01/03/2026 12:00', FormatDateTime('dd/mm/yyyy hh:nn', UtcIsoToLocal(Text, 0)));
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
var Host: TForm; Grid: TRhemDataGrid; Controller: TGridCrudController; Session: TDesktopSession; Status: string;
begin
  Host := TForm.CreateNew(nil);
  Session := TDesktopSession.Create(TApiClient.Create(TAdminTransportFixture.Create, 8080));
  try
    Grid := TRhemDataGrid.Create(Host); Grid.Parent := Host;
    Controller := TGridCrudController.Create(Host);
    Controller.Grid := Grid;
    Controller.OnPath := function: string begin Result := ''; end;
    Controller.OnStatus := procedure(AText: string) begin Status := AText; end;
    Controller.Refresh;
    Assert.Contains(Status, 'Entre'); // sem sessão nenhum pedido é feito
    Controller.Session := Session;
    Session.SignedIn(StringOfChar('a', 64), TJSONObject.ParseJSONValue('{"permissions":["catalog.read"],"companies":[]}') as TJSONObject);
    Controller.Refresh;
    Assert.Contains(Status, 'Selecione'); // sem empresa/filial escolhida
    Assert.IsTrue(Session.HasPermission('catalog.read'));
    Assert.IsFalse(Session.HasPermission('catalog.write'));
    Assert.IsFalse(Controller.Busy);
    Assert.AreEqual(Ord(dmClient), Ord(Grid.DataMode)); // até 100 registros: tudo local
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
