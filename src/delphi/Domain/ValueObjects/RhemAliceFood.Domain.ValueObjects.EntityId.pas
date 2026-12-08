unit RhemAliceFood.Domain.ValueObjects.EntityId;

// Identificador global: UUID canônico, minúsculo, 36 caracteres, sem chaves (ADR-0004).

interface

type
  TEntityId = record
    // Gera um novo identificador canônico.
    class function New: string; static;
    // Aceita maiúsculas e chaves; rejeita texto inválido e GUID nulo ('invalid_id').
    class function Normalize(const AText: string): string; static;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Domain.Core.Exceptions;

class function TEntityId.New: string;
begin
  Result := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
end;

class function TEntityId.Normalize(const AText: string): string;
var
  Id: TGUID;
  Text: string;
begin
  Text := Trim(AText);
  if Length(Text) = 36 then
    Text := '{' + Text + '}';
  try
    Id := StringToGUID(Text);
  except
    on E: EConvertError do
      raise EDomainValidation.Create('invalid_id');
  end;
  if IsEqualGUID(Id, TGUID.Empty) then
    raise EDomainValidation.Create('invalid_id');
  Result := LowerCase(Copy(GUIDToString(Id), 2, 36));
end;

end.
