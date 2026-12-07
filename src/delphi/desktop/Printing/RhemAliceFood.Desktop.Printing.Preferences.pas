unit RhemAliceFood.Desktop.Printing.Preferences;

// Preferências de impressão desta estação (printing.txt): linha 1 = impressora do caixa,
// linha 2 = impressão automática. Usadas pela tela Impressão, pelo caixa e pela estação.

interface

type
  TPrintingPreferences = record
    CashPrinter: string;
    AutoPrint: Boolean;
  end;

// Arquivo ausente ou ilegível: sem impressora e sem impressão automática.
function LoadPrintingPreferences: TPrintingPreferences;
procedure SavePrintingPreferences(const APreferences: TPrintingPreferences);
// Impressora do caixa desta estação ('' = nenhuma, só prévia).
function StationCashPrinter: string;
// Troca só a impressora, mantendo a impressão automática.
procedure SaveStationCashPrinter(const APrinter: string);

implementation

uses
  System.SysUtils, System.IOUtils, RhemAliceFood.Desktop.Core.Theme;

function PreferenceFile: string;
begin
  Result := TPath.Combine(ExtractFilePath(TThemeManager.DefaultPreferenceFile), 'printing.txt');
end;

function LoadPrintingPreferences: TPrintingPreferences;
var
  Lines: TArray<string>;
begin
  Result := Default(TPrintingPreferences);
  try
    if TFile.Exists(PreferenceFile) then
    begin
      Lines := TFile.ReadAllLines(PreferenceFile, TEncoding.UTF8);
      if Length(Lines) > 0 then
        Result.CashPrinter := Trim(Lines[0]);
      Result.AutoPrint := (Length(Lines) > 1) and (Lines[1] = '1');
    end;
  except
    Result := Default(TPrintingPreferences);
  end;
end;

procedure SavePrintingPreferences(const APreferences: TPrintingPreferences);
var
  Auto: string;
begin
  if APreferences.AutoPrint then
    Auto := '1'
  else
    Auto := '0';
  TDirectory.CreateDirectory(ExtractFilePath(PreferenceFile));
  TFile.WriteAllLines(PreferenceFile, [APreferences.CashPrinter, Auto], TEncoding.UTF8);
end;

function StationCashPrinter: string;
begin
  Result := LoadPrintingPreferences.CashPrinter;
end;

procedure SaveStationCashPrinter(const APrinter: string);
var
  Preferences: TPrintingPreferences;
begin
  Preferences := LoadPrintingPreferences;
  Preferences.CashPrinter := APrinter;
  SavePrintingPreferences(Preferences);
end;

end.
