program RhemAliceFood.Desktop;

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Vcl.Forms,
  RhemAliceFood.UI.Theme in 'components\RhemAliceFood.UI.Theme.pas',
  RhemAliceFood.UI.Controls in 'components\RhemAliceFood.UI.Controls.pas',
  RhemAliceFood.UI.Dialog in 'components\RhemAliceFood.UI.Dialog.pas' {RhemDialogForm},
  RhemAliceFood.UI.ImagePicker in 'components\RhemAliceFood.UI.ImagePicker.pas',
  RhemAliceFood.UI.DataGrid in 'components\RhemAliceFood.UI.DataGrid.pas',
  RhemAliceFood.Desktop.Theme in 'desktop\RhemAliceFood.Desktop.Theme.pas',
  RhemAliceFood.Desktop.StyleSource in 'desktop\RhemAliceFood.Desktop.StyleSource.pas',
  RhemAliceFood.Desktop.Http in 'desktop\RhemAliceFood.Desktop.Http.pas',
  RhemAliceFood.Desktop.SessionClient in 'desktop\RhemAliceFood.Desktop.SessionClient.pas',
  RhemAliceFood.Desktop.Palette in 'desktop\RhemAliceFood.Desktop.Palette.pas',
  RhemAliceFood.Desktop.Icons in 'desktop\RhemAliceFood.Desktop.Icons.pas' {IconsModule: TDataModule},
  RhemAliceFood.Desktop.Api in 'desktop\RhemAliceFood.Desktop.Api.pas',
  RhemAliceFood.Desktop.Crud in 'desktop\RhemAliceFood.Desktop.Crud.pas',
  RhemAliceFood.Desktop.PasswordRecovery in 'desktop\RhemAliceFood.Desktop.PasswordRecovery.pas' {PasswordRecoveryForm},
  RhemAliceFood.Desktop.Login in 'desktop\RhemAliceFood.Desktop.Login.pas' {LoginForm},
  RhemAliceFood.Desktop.Dashboard in 'desktop\RhemAliceFood.Desktop.Dashboard.pas' {DashboardFrame: TFrame},
  RhemAliceFood.Desktop.Organization in 'desktop\RhemAliceFood.Desktop.Organization.pas' {OrganizationFrame: TFrame},
  RhemAliceFood.Desktop.InviteUser in 'desktop\RhemAliceFood.Desktop.InviteUser.pas' {InviteUserForm},
  RhemAliceFood.Desktop.Users in 'desktop\RhemAliceFood.Desktop.Users.pas' {UsersFrame: TFrame},
  RhemAliceFood.Desktop.Options in 'desktop\RhemAliceFood.Desktop.Options.pas' {OptionsFrame: TFrame},
  RhemAliceFood.Desktop.Catalog in 'desktop\RhemAliceFood.Desktop.Catalog.pas' {CatalogFrame: TFrame},
  RhemAliceFood.Desktop.Menus in 'desktop\RhemAliceFood.Desktop.Menus.pas' {MenusFrame: TFrame},
  RhemAliceFood.Desktop.Floor in 'desktop\RhemAliceFood.Desktop.Floor.pas' {FloorFrame: TFrame},
  RhemAliceFood.Desktop.Cash in 'desktop\RhemAliceFood.Desktop.Cash.pas' {CashFrame: TFrame},
  RhemAliceFood.Desktop.Orders in 'desktop\RhemAliceFood.Desktop.Orders.pas' {OrdersFrame: TFrame},
  RhemAliceFood.Desktop.CashOpen in 'desktop\RhemAliceFood.Desktop.CashOpen.pas' {CashOpenForm},
  RhemAliceFood.Desktop.CashMovement in 'desktop\RhemAliceFood.Desktop.CashMovement.pas' {CashMovementForm},
  RhemAliceFood.Desktop.FirstRun in 'desktop\RhemAliceFood.Desktop.FirstRun.pas' {FirstAdminForm},
  RhemAliceFood.Desktop.Station in 'desktop\RhemAliceFood.Desktop.Station.pas' {StationForm},
  RhemAliceFood.Desktop.CashClose in 'desktop\RhemAliceFood.Desktop.CashClose.pas' {CashCloseForm},
  RhemAliceFood.Desktop.ItemPicker in 'desktop\RhemAliceFood.Desktop.ItemPicker.pas' {ItemPickerForm},
  RhemAliceFood.Desktop.Payment in 'desktop\RhemAliceFood.Desktop.Payment.pas' {PaymentForm},
  RhemAliceFood.Desktop.PaymentEntry in 'desktop\RhemAliceFood.Desktop.PaymentEntry.pas' {PaymentEntryForm},
  RhemAliceFood.Desktop.CustomerPicker in 'desktop\RhemAliceFood.Desktop.CustomerPicker.pas' {CustomerPickerForm},
  RhemAliceFood.Desktop.ServiceRequests in 'desktop\RhemAliceFood.Desktop.ServiceRequests.pas' {ServiceRequestsForm},
  RhemAliceFood.Desktop.Network in 'desktop\RhemAliceFood.Desktop.Network.pas' {NetworkForm},
  RhemAliceFood.Desktop.PublicPanel in 'desktop\RhemAliceFood.Desktop.PublicPanel.pas' {PublicPanelForm},
  RhemAliceFood.Desktop.TerminalEdit in 'desktop\RhemAliceFood.Desktop.TerminalEdit.pas' {TerminalEditForm},
  RhemAliceFood.Desktop.Pairing in 'desktop\RhemAliceFood.Desktop.Pairing.pas' {PairingForm},
  RhemAliceFood.Desktop.Customers in 'desktop\RhemAliceFood.Desktop.Customers.pas' {CustomersFrame: TFrame},
  RhemAliceFood.Desktop.Pin in 'desktop\RhemAliceFood.Desktop.Pin.pas' {PinDisplayForm},
  RhemAliceFood.Desktop.OrderFees in 'desktop\RhemAliceFood.Desktop.OrderFees.pas' {OrderFeesForm},
  RhemAliceFood.Desktop.NewOrder in 'desktop\RhemAliceFood.Desktop.NewOrder.pas' {NewOrderForm},
  RhemAliceFood.Desktop.EscPos in 'desktop\RhemAliceFood.Desktop.EscPos.pas',
  RhemAliceFood.Desktop.Danfe in 'desktop\RhemAliceFood.Desktop.Danfe.pas',
  RhemAliceFood.Desktop.Printing in 'desktop\RhemAliceFood.Desktop.Printing.pas' {PrintingFrame: TFrame},
  RhemAliceFood.Desktop.Main in 'desktop\RhemAliceFood.Desktop.Main.pas' {MainForm},
  RhemAliceFood.Desktop.AccessCenter in 'desktop\RhemAliceFood.Desktop.AccessCenter.pas' {AccessCenterForm},
  RhemAliceFood.Desktop.Backup in 'desktop\RhemAliceFood.Desktop.Backup.pas' {BackupFrame: TFrame},
  RhemAliceFood.Desktop.EmailSettings in 'desktop\RhemAliceFood.Desktop.EmailSettings.pas' {EmailSettingsForm};

{$R 'RhemAliceFood.Desktop.res'}

type
  TExceptionLogger = class
    procedure Handle(Sender: TObject; E: Exception);
  end;

procedure TExceptionLogger.Handle(Sender: TObject; E: Exception);
begin
  try
    TFile.AppendAllText(TPath.Combine(TPath.GetTempPath, 'rhemalice-desktop-error.log'),
      FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + E.ClassName + ': ' + E.Message + sLineBreak);
  except
  end;
end;

var
  Logger: TExceptionLogger;
  Themes: TThemeManager;
  HealthClient: IHealthClient;
  StylesDirectory: string;
begin
  try
    Application.Initialize;
    Application.MainFormOnTaskbar := True;
    Application.Title := 'RhemAlice-Food - Administrativo';
    Logger := TExceptionLogger.Create;
    Application.OnException := Logger.Handle;
    HealthClient := TApiHealthClient.Create(TApiHealthClient.PortFromEnvironment, TNetHttpTransport.Create);
    Application.CreateForm(TIconsModule, IconsModule);
    Application.CreateForm(TMainForm, MainForm);
    Themes := TThemeManager.Create(TThemeManager.DefaultPreferenceFile);
    try
      StylesDirectory := GetEnvironmentVariable('RHEMALICE_FOOD_STYLES_DIR');
      if StylesDirectory = '' then StylesDirectory := TPath.Combine(ExtractFilePath(ParamStr(0)), 'styles');
      Themes.LoadInstalledStyles(StylesDirectory);
    except
      Themes.Free;
      raise;
    end;
    MainForm.Configure(Themes, HealthClient,
      TIdentityClient.Create(TNetAdminTransport.Create(TApiHealthClient.PortFromEnvironment)),
      TApiClient.Create(TNetAdminTransport.Create(TApiHealthClient.PortFromEnvironment), TApiHealthClient.PortFromEnvironment));
    // Login antes de exibir o administrativo; após autenticar abre o dashboard.
    if MainForm.SignInInteractive then
      Application.Run;
  except
    on E: Exception do
    begin
      MessageBox(0, PChar(E.ClassName + ': ' + E.Message), 'RhemAlice-Food - erro', MB_OK or MB_ICONERROR);
      ExitCode := 1;
    end;
  end;
end.
