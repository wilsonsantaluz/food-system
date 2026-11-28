unit FoodSystem.Desktop.Theme;

interface

uses
  System.Classes, Vcl.Graphics;

type
  TUiPalette = record
    Background, Surface, Text, Muted, Border, Primary, Success, Warning: TColor;
    Sidebar, SidebarText, SidebarHover, PrimaryText: TColor;
    class function Current: TUiPalette; static;
  end;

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
  Vcl.Themes, Vcl.Styles;

class function TUiPalette.Current: TUiPalette;
var
  C: COLORREF;
begin
  C := ColorToRGB(StyleServices.GetSystemColor(clWindow));
  if (GetRValue(C) * 299 + GetGValue(C) * 587 + GetBValue(C) * 114) < 128000 then
  begin
    Result.Background := $00271811; Result.Surface := $0037291F;
    Result.Text := $00F6F4F3; Result.Muted := $00C4B2A7;
    Result.Border := $005A473B; Result.Primary := $00BFD42D;
    Result.Success := $0080DE4A; Result.Warning := $0024BFFB;
    Result.PrimaryText := Result.Background;
  end
  else
  begin
    Result.Background := $00FAF7F5; Result.Surface := clWhite;
    Result.Text := $00372317; Result.Muted := $00766152;
    Result.Border := $00EAE3DC; Result.Primary := $006E760F;
    Result.Success := $00518421; Result.Warning := $000E5492;
    Result.PrimaryText := clWhite;
  end;
  Result.Sidebar := $002D2317;
  Result.SidebarText := $00FAF7F5;
  Result.SidebarHover := $00483529;
end;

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
  Directory := GetEnvironmentVariable('FOOD_SYSTEM_DESKTOP_DATA_DIR');
  if Directory = '' then
  begin
    Directory := GetEnvironmentVariable('LOCALAPPDATA');
    if Directory = '' then
      raise EInvalidOpException.Create('LOCALAPPDATA indisponível. Configure FOOD_SYSTEM_DESKTOP_DATA_DIR.');
    Directory := TPath.Combine(Directory, 'FoodSystem\Desktop');
  end;
  if not TPath.IsPathRooted(Directory) or (ExtractFileDrive(Directory) = '') or
    (Length(Directory) <= Length(ExtractFileDrive(Directory))) or
    not CharInSet(Directory[Length(ExtractFileDrive(Directory)) + 1], ['\', '/']) then
    raise EArgumentException.Create('FOOD_SYSTEM_DESKTOP_DATA_DIR deve ser absoluto.');
  Result := TPath.Combine(Directory, 'theme.txt');
end;

procedure TThemeManager.LoadInstalledStyles(const ADirectory: string);
var
  FileName, Existing: string;
  Info: TStyleInfo;
  Found: Boolean;
begin
  if not TDirectory.Exists(ADirectory) then
    Exit; // Styles are optional; the native style is always available.
  for FileName in TDirectory.GetFiles(ADirectory, '*.vsf') do
    try
      if not TStyleManager.IsValidStyle(FileName, Info) then
        raise EInvalidOpException.Create('Arquivo de estilo inválido.');
      Found := False;
      for Existing in TStyleManager.StyleNames do
        if SameText(Existing, Info.Name) then Found := True;
      if not Found then TStyleManager.LoadFromFile(FileName);
      // Resolve the real style name from metadata, never from an assumed name.
      if SameText(ExtractFileName(FileName), 'WindowsModern.vsf') then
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
begin
  if not TStyleManager.TrySetStyle(AStyleName, False) then
    raise EArgumentException.Create('Estilo indisponível: ' + AStyleName);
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
