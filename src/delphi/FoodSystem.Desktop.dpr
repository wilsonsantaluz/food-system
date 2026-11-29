program FoodSystem.Desktop;

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  Vcl.Forms,
  FoodSystem.Desktop.Theme in 'desktop\FoodSystem.Desktop.Theme.pas',
  FoodSystem.Desktop.Components in 'desktop\FoodSystem.Desktop.Components.pas',
  FoodSystem.Desktop.Pages in 'desktop\FoodSystem.Desktop.Pages.pas',
  FoodSystem.Desktop.Http in 'desktop\FoodSystem.Desktop.Http.pas',
  FoodSystem.Desktop.SessionClient in 'desktop\FoodSystem.Desktop.SessionClient.pas',
  FoodSystem.Desktop.Access in 'desktop\FoodSystem.Desktop.Access.pas',
  FoodSystem.Desktop.Main in 'desktop\FoodSystem.Desktop.Main.pas';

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
    MainForm.Configure(Themes, HealthClient, TIdentityClient.Create(TNetAdminTransport.Create(TApiHealthClient.PortFromEnvironment)));
    Application.Run;
  except
    on E: Exception do
    begin
      MessageBox(0, PChar(E.ClassName + ': ' + E.Message), 'Food System - erro', MB_OK or MB_ICONERROR);
      ExitCode := 1;
    end;
  end;
end.
