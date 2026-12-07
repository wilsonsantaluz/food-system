unit RhemAliceFood.Application.Identity.Credentials;

// Regras de login e senha.

interface

type
  TCredentials = class
  public
    class function NormalizeLogin(const AText: string): string; static;
    class procedure ValidatePassword(const APassword: string); static;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Identity.Types;

class function TCredentials.NormalizeLogin(const AText: string): string;
var
  I: Integer;
begin
  Result := Trim(AText);
  if (Length(Result) < 3) or (Length(Result) > 80) then
    raise ESecurityValidation.Create('login_must_have_3_to_80_ascii_characters');
  for I := 1 to Length(Result) do
  begin
    if CharInSet(Result[I], ['A'..'Z']) then
      Result[I] := Char(Ord(Result[I]) + 32);
    if not CharInSet(Result[I], ['a'..'z', '0'..'9', '.', '_', '-']) then
      raise ESecurityValidation.Create('invalid_login_character');
  end;
end;

class procedure TCredentials.ValidatePassword(const APassword: string);
begin
  if (Length(APassword) < 6) or (TEncoding.UTF8.GetByteCount(APassword) > 1024) then
    raise ESecurityValidation.Create('password_must_have_6_characters_and_at_most_1024_utf8_bytes');
end;

end.
