program FoodSystem.Desktop;

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  Vcl.Forms,
  FoodSystem.Desktop.Theme in 'desktop\FoodSystem.Desktop.Theme.pas',
  FoodSystem.Desktop.Http in 'desktop\FoodSystem.Desktop.Http.pas',
  FoodSystem.Desktop.SessionClient in 'desktop\FoodSystem.Desktop.SessionClient.pas',
  FoodSystem.Desktop.Palette in 'desktop\FoodSystem.Desktop.Palette.pas',
  FoodSystem.Desktop.Icons in 'desktop\FoodSystem.Desktop.Icons.pas' {IconsModule: TDataModule},
  FoodSystem.Desktop.Api in 'desktop\FoodSystem.Desktop.Api.pas',
  FoodSystem.Desktop.Crud in 'desktop\FoodSystem.Desktop.Crud.pas',
  FoodSystem.Desktop.Login in 'desktop\FoodSystem.Desktop.Login.pas' {LoginForm},
  FoodSystem.Desktop.Dashboard in 'desktop\FoodSystem.Desktop.Dashboard.pas' {DashboardFrame: TFrame},
  FoodSystem.Desktop.Organization in 'desktop\FoodSystem.Desktop.Organization.pas' {OrganizationFrame: TFrame},
  FoodSystem.Desktop.Users in 'desktop\FoodSystem.Desktop.Users.pas' {UsersFrame: TFrame},
  FoodSystem.Desktop.Catalog in 'desktop\FoodSystem.Desktop.Catalog.pas' {CatalogFrame: TFrame},
  FoodSystem.Desktop.Menus in 'desktop\FoodSystem.Desktop.Menus.pas' {MenusFrame: TFrame},
  FoodSystem.Desktop.Floor in 'desktop\FoodSystem.Desktop.Floor.pas' {FloorFrame: TFrame},
  FoodSystem.Desktop.Main in 'desktop\FoodSystem.Desktop.Main.pas' {MainForm};

{$R 'FoodSystem.Desktop.res'}

var
  Themes: TThemeManager;
  HealthClient: IHealthClient;
  StylesDirectory: string;
begin
  try
    Application.Initialize;
    Application.MainFormOnTaskbar := True;
    Application.Title := 'Food System - Administrativo';
    HealthClient := TApiHealthClient.Create(TApiHealthClient.PortFromEnvironment, TNetHttpTransport.Create);
    Application.CreateForm(TIconsModule, IconsModule);
    Application.CreateForm(TMainForm, MainForm);
    Themes := TThemeManager.Create(TThemeManager.DefaultPreferenceFile);
    try
      StylesDirectory := GetEnvironmentVariable('FOOD_SYSTEM_STYLES_DIR');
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
      MessageBox(0, PChar(E.ClassName + ': ' + E.Message), 'Food System - erro', MB_OK or MB_ICONERROR);
      ExitCode := 1;
    end;
  end;
end.
