unit RhemAliceFood.Desktop.Core.Theme;

interface

uses
  System.Classes;

type
  TThemeManager = class
  private
    FPreferenceFile: string;
    FDefaultStyle: string;
    FWarnings: TStringList;
  public
    constructor Create(const APreferenceFile: string);
    destructor Destroy; override;
    procedure LoadInstalledStyles(const ADirectory: string);
    function Restore: string;
    procedure Apply(const AStyleName: string; const APersist: Boolean = True);
    function AvailableStyles: TArray<string>;
    class function DefaultPreferenceFile: string; static;
    property Warnings: TStringList read FWarnings;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.UITypes, Winapi.Windows,
  Vcl.Themes, Vcl.Styles, Vcl.Forms, Vcl.Graphics, RhemAliceFood.UI.Theme,
  RhemAliceFood.Desktop.Core.StyleSource;

constructor TThemeManager.Create(const APreferenceFile: string);
begin
  inherited Create;
  FPreferenceFile := APreferenceFile;
  FDefaultStyle := TStyleManager.SystemStyle.Name;
  FWarnings := TStringList.Create;
end;

destructor TThemeManager.Destroy;
begin
  FWarnings.Free;
  inherited;
end;

class function TThemeManager.DefaultPreferenceFile: string;
var
  Directory: string;
begin
  Directory := GetEnvironmentVariable('RHEMALICE_FOOD_DESKTOP_DATA_DIR');
  if Directory = '' then
  begin
    Directory := GetEnvironmentVariable('LOCALAPPDATA');
    if Directory = '' then
      raise EInvalidOpException.Create('LOCALAPPDATA indisponível. Configure RHEMALICE_FOOD_DESKTOP_DATA_DIR.');
    Directory := TPath.Combine(Directory, 'RhemAliceFood\Desktop');
  end;
  if not TPath.IsPathRooted(Directory) or (ExtractFileDrive(Directory) = '') or
    (Length(Directory) <= Length(ExtractFileDrive(Directory))) or
    not CharInSet(Directory[Length(ExtractFileDrive(Directory)) + 1], ['\', '/']) then
    raise EArgumentException.Create('RHEMALICE_FOOD_DESKTOP_DATA_DIR deve ser absoluto.');
  Result := TPath.Combine(Directory, 'theme.txt');
end;

procedure TThemeManager.LoadInstalledStyles(const ADirectory: string);
var
  FileName, Existing: string;
  Info: TStyleInfo;
  Found, HasGlow: Boolean;
begin
  HasGlow := False;
  if not TDirectory.Exists(ADirectory) then
    Exit; // Styles are optional; the native style is always available.
  for FileName in TDirectory.GetFiles(ADirectory, '*.vsf') do
    try
      if not TStyleManager.IsValidStyle(FileName, Info) then
        raise EInvalidOpException.Create('Arquivo de estilo inválido.');
      Found := False;
      for Existing in TStyleManager.StyleNames do
        if SameText(Existing, Info.Name) then Found := True;
      if not Found then
      begin
        if TRhemTheme.IsProductStyle(Info.Name) then LoadProductStyle(FileName)
        else TStyleManager.LoadFromFile(FileName);
      end;
      // Resolve the real style name from metadata, never from an assumed name.
      // Glow is the approved default; WindowsModern is the fallback when Glow is absent.
      if SameText(ExtractFileName(FileName), 'Glow.vsf') then
      begin
        FDefaultStyle := Info.Name;
        HasGlow := True;
      end
      else if not HasGlow and SameText(ExtractFileName(FileName), 'WindowsModern.vsf') then
        FDefaultStyle := Info.Name;
    except
      on E: Exception do FWarnings.Add(ExtractFileName(FileName) + ': ' + E.Message);
    end;
end;

function TThemeManager.AvailableStyles: TArray<string>;
begin
  Result := TStyleManager.StyleNames;
end;

procedure TThemeManager.Apply(const AStyleName: string; const APersist: Boolean);

  procedure ApplyProcessFont(const AFont: TFont);
  begin
    // O hook de menus usa Screen.MenuFont; o VSF fornece suas cores/estados.
    // Base de 96 DPI: o próprio VCL escala a fonte para o monitor do menu.
    AFont.PixelsPerInch := 96;
    AFont.Name := TRhemMetrics.FontName;
    AFont.Size := TRhemMetrics.FontSize;
    AFont.Style := [];
    AFont.Quality := fqClearType;
  end;

begin
  if not TStyleManager.TrySetStyle(AStyleName, False) then
    raise EArgumentException.Create('Estilo indisponível: ' + AStyleName);
  // Os componentes RhemAlice-Food recalculam os tokens para o novo estilo.
  TRhemTheme.Invalidate;
  ApplyProcessFont(Application.DefaultFont);
  ApplyProcessFont(Screen.MenuFont);
  // Menus com o mesmo destaque do cabeçalho do TRhemDataGrid; os ícones ficam mais legíveis.
  Screen.MenuFont.Style := [fsBold];
  ApplyProcessFont(Screen.HintFont);
  ApplyProcessFont(Screen.MessageFont);
  if APersist then
  begin
    TDirectory.CreateDirectory(ExtractFileDir(FPreferenceFile));
    // Explicit IO exceptions reach the UI; applying a style does not imply it was saved.
    TFile.WriteAllText(FPreferenceFile, AStyleName, TEncoding.UTF8);
  end;
end;

function TThemeManager.Restore: string;
var
  Preferred: string;
begin
  Result := '';
  Preferred := FDefaultStyle;
  try
    if TFile.Exists(FPreferenceFile) then
      Preferred := Trim(TFile.ReadAllText(FPreferenceFile, TEncoding.UTF8));
    Apply(Preferred, False);
  except
    on E: Exception do
    begin
      Apply(TStyleManager.SystemStyle.Name, False);
      Result := 'Tema nativo aplicado: ' + E.Message;
    end;
  end;
end;

end.
