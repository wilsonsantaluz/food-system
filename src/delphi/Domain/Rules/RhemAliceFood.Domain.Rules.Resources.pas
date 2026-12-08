unit RhemAliceFood.Domain.Rules.Resources;

// Formatos comuns aos cadastros: identificador canônico e instante UTC.

interface

uses
  System.SysUtils;

type
  EResourceValidation = class(Exception);

  TResourceValidator = class
  public
    class function NormalizeInstant(const AText: string): string; static;
  end;

function IsCanonicalId(const AText: string): Boolean;

implementation

uses
  System.DateUtils;

function IsCanonicalId(const AText: string): Boolean;
var I: Integer;
begin
  Result := (Length(AText) = 36) and (AText <> '00000000-0000-0000-0000-000000000000');
  if not Result then Exit;
  for I := 1 to 36 do
    if I in [9, 14, 19, 24] then Result := Result and (AText[I] = '-')
    else Result := Result and CharInSet(AText[I], ['0'..'9', 'a'..'f']);
end;

class function TResourceValidator.NormalizeInstant(const AText: string): string;
var Value: TDateTime; I: Integer;
begin
  // Aceita ISO-8601 com Z ou deslocamento; grava sempre UTC com segundos.
  if (Length(AText) < 20) or (Length(AText) > 30) or (AText[5] <> '-') or (AText[11] <> 'T') then
    raise EResourceValidation.Create('invalid_instant');
  for I := 1 to Length(AText) do
    if not CharInSet(AText[I], ['0'..'9', '-', ':', 'T', 'Z', '+', '.']) then
      raise EResourceValidation.Create('invalid_instant');
  if not TryISO8601ToDate(AText, Value, True) then
    raise EResourceValidation.Create('invalid_instant');
  if (YearOf(Value) < 2000) or (YearOf(Value) > 2999) then
    raise EResourceValidation.Create('invalid_instant');
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', Value);
end;

end.
