unit RhemAliceFood.Domain.ValueObjects.Cnpj;

// CNPJ opcional do estabelecimento (BR-3-02): 14 posições sem máscara, 12 alfanuméricas
// e dois dígitos verificadores numéricos, pelo algoritmo oficial alfanumérico.
// Valida formato e DV; não consulta situação cadastral.

interface

type
  TCnpj = record
  private
    FValue: string;
  public
    // Vazio é permitido (Value = ''). Aceita máscara convencional ou texto cru.
    class function Optional(const AText: string): TCnpj; static;
    property Value: string read FValue;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Domain.Core.Exceptions;

function CnpjDigit(const AText: string; const ALength: Integer): Char;
var
  I, Weight, Sum, Remainder: Integer;
begin
  Sum := 0;
  Weight := 2;
  for I := ALength downto 1 do
  begin
    Inc(Sum, (Ord(AText[I]) - Ord('0')) * Weight);
    Inc(Weight);
    if Weight > 9 then
      Weight := 2;
  end;
  Remainder := Sum mod 11;
  if Remainder < 2 then
    Result := '0'
  else
    Result := Char(Ord('0') + 11 - Remainder);
end;

class function TCnpj.Optional(const AText: string): TCnpj;
var
  Text, Base: string;
  I: Integer;
begin
  Text := Trim(AText);
  Result.FValue := '';
  if Text = '' then
    Exit;
  if Length(Text) = 18 then
  begin
    if (Text[3] <> '.') or (Text[7] <> '.') or (Text[11] <> '/') or (Text[16] <> '-') then
      raise EDomainValidation.Create('invalid_cnpj_format');
    Text := Copy(Text, 1, 2) + Copy(Text, 4, 3) + Copy(Text, 8, 3) +
      Copy(Text, 12, 4) + Copy(Text, 17, 2);
  end;
  if Length(Text) <> 14 then
    raise EDomainValidation.Create('invalid_cnpj_length');
  for I := 1 to 12 do
  begin
    if CharInSet(Text[I], ['a'..'z']) then
      Text[I] := Char(Ord(Text[I]) - Ord('a') + Ord('A'));
    if not CharInSet(Text[I], ['0'..'9', 'A'..'Z']) then
      raise EDomainValidation.Create('invalid_cnpj_character');
  end;
  if not CharInSet(Text[13], ['0'..'9']) or not CharInSet(Text[14], ['0'..'9']) then
    raise EDomainValidation.Create('invalid_cnpj_check_digits');
  if Text = StringOfChar(Text[1], 14) then
    raise EDomainValidation.Create('invalid_cnpj_repeated_digits');
  Base := Copy(Text, 1, 12);
  Base := Base + CnpjDigit(Base, 12);
  Base := Base + CnpjDigit(Base, 13);
  if Base <> Text then
    raise EDomainValidation.Create('invalid_cnpj_check_digits');
  Result.FValue := Text;
end;

end.
