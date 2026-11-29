unit RhemAliceFood.Domain.Organization;

interface

uses
  System.SysUtils;

type
  EOrganizationValidation = class(Exception);
  EOrganizationConflict = class(Exception);

  TCnpj = record
  private
    FValue: string;
  public
    class function Optional(const AText: string): TCnpj; static;
    property Value: string read FValue;
  end;

  TOrganizationKind = (okEconomicGroup, okCompany, okEstablishment);

  TOrganizationEntity = record
  private
    FKind: TOrganizationKind;
    FId, FParentId, FName: string;
    FCnpj: TCnpj;
    FActive: Boolean;
    FVersion: Integer;
  public
    class function NormalizeId(const AText: string): string; static;
    class function New(const AKind: TOrganizationKind; const AParentId,
      AName, ACnpj: string): TOrganizationEntity; static;
    class function Restore(const AKind: TOrganizationKind; const AId, AParentId,
      AName, ACnpj: string; const AActive: Boolean; const AVersion: Integer): TOrganizationEntity; static;
    function Change(const AName, ACnpj: string; const AActive: Boolean;
      const AExpectedVersion: Integer): TOrganizationEntity;
    property Kind: TOrganizationKind read FKind;
    property Id: string read FId;
    property ParentId: string read FParentId;
    property Name: string read FName;
    property Cnpj: TCnpj read FCnpj;
    property Active: Boolean read FActive;
    property Version: Integer read FVersion;
  end;

implementation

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
    if Weight > 9 then Weight := 2;
  end;
  Remainder := Sum mod 11;
  if Remainder < 2 then Result := '0'
  else Result := Char(Ord('0') + 11 - Remainder);
end;

class function TCnpj.Optional(const AText: string): TCnpj;
var
  Text, Base: string;
  I: Integer;
begin
  Text := Trim(AText);
  Result.FValue := '';
  if Text = '' then Exit;
  if Length(Text) = 18 then
  begin
    if (Text[3] <> '.') or (Text[7] <> '.') or (Text[11] <> '/') or (Text[16] <> '-') then
      raise EOrganizationValidation.Create('invalid_cnpj_format');
    Text := Copy(Text, 1, 2) + Copy(Text, 4, 3) + Copy(Text, 8, 3) +
      Copy(Text, 12, 4) + Copy(Text, 17, 2);
  end;
  if Length(Text) <> 14 then raise EOrganizationValidation.Create('invalid_cnpj_length');
  for I := 1 to 12 do
  begin
    if CharInSet(Text[I], ['a'..'z']) then
      Text[I] := Char(Ord(Text[I]) - Ord('a') + Ord('A'));
    if not CharInSet(Text[I], ['0'..'9', 'A'..'Z']) then
      raise EOrganizationValidation.Create('invalid_cnpj_character');
  end;
  if not CharInSet(Text[13], ['0'..'9']) or not CharInSet(Text[14], ['0'..'9']) then
    raise EOrganizationValidation.Create('invalid_cnpj_check_digits');
  if Text = StringOfChar(Text[1], 14) then
    raise EOrganizationValidation.Create('invalid_cnpj_repeated_digits');
  Base := Copy(Text, 1, 12);
  Base := Base + CnpjDigit(Base, 12);
  Base := Base + CnpjDigit(Base, 13);
  if Base <> Text then raise EOrganizationValidation.Create('invalid_cnpj_check_digits');
  Result.FValue := Text;
end;

class function TOrganizationEntity.NormalizeId(const AText: string): string;
var
  Id: TGUID;
  Text: string;
begin
  Text := Trim(AText);
  if Length(Text) = 36 then Text := '{' + Text + '}';
  try
    Id := StringToGUID(Text);
  except
    on E: EConvertError do raise EOrganizationValidation.Create('invalid_id');
  end;
  if IsEqualGUID(Id, TGUID.Empty) then
    raise EOrganizationValidation.Create('invalid_id');
  Result := LowerCase(Copy(GUIDToString(Id), 2, 36));
end;

class function TOrganizationEntity.New(const AKind: TOrganizationKind;
  const AParentId, AName, ACnpj: string): TOrganizationEntity;
begin
  Result := Restore(AKind, GUIDToString(TGUID.NewGuid), AParentId, AName, ACnpj, True, 1);
end;

class function TOrganizationEntity.Restore(const AKind: TOrganizationKind;
  const AId, AParentId, AName, ACnpj: string; const AActive: Boolean;
  const AVersion: Integer): TOrganizationEntity;
var I: Integer;
begin
  Result.FKind := AKind;
  Result.FId := NormalizeId(AId);
  Result.FParentId := '';
  if AKind = okEconomicGroup then
  begin
    if Trim(AParentId) <> '' then raise EOrganizationValidation.Create('group_has_no_parent');
  end
  else
    Result.FParentId := NormalizeId(AParentId);
  Result.FName := Trim(AName);
  if (Result.FName = '') or (Length(Result.FName) > 160) then
    raise EOrganizationValidation.Create('invalid_name');
  for I := 1 to Length(Result.FName) do
    if Ord(Result.FName[I]) < 32 then raise EOrganizationValidation.Create('invalid_name');
  if (AKind <> okEstablishment) and (Trim(ACnpj) <> '') then
    raise EOrganizationValidation.Create('cnpj_belongs_to_establishment');
  Result.FCnpj := TCnpj.Optional(ACnpj);
  if AVersion < 1 then raise EOrganizationValidation.Create('invalid_version');
  Result.FActive := AActive;
  Result.FVersion := AVersion;
end;

function TOrganizationEntity.Change(const AName, ACnpj: string;
  const AActive: Boolean; const AExpectedVersion: Integer): TOrganizationEntity;
begin
  if AExpectedVersion <> FVersion then raise EOrganizationConflict.Create('version_conflict');
  if FVersion = High(Integer) then raise EOrganizationConflict.Create('version_limit');
  Result := Restore(FKind, FId, FParentId, AName, ACnpj, AActive, FVersion + 1);
end;

end.
