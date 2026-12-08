unit RhemAliceFood.Domain.ValueObjects.DisplayName;

// Nome de exibição: aparado, obrigatório, até 160 caracteres, sem caracteres de controle.
// Não é razão social nem documento fiscal (database-model.md).

interface

type
  TDisplayName = record
    const MaxLength = 160;
    // Devolve o nome aparado ou levanta EDomainValidation('invalid_name').
    class function Clean(const AText: string): string; static;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Domain.Core.Exceptions;

class function TDisplayName.Clean(const AText: string): string;
var
  C: Char;
begin
  Result := Trim(AText);
  if (Result = '') or (Length(Result) > MaxLength) then
    raise EDomainValidation.Create('invalid_name');
  for C in Result do
    if Ord(C) < 32 then
      raise EDomainValidation.Create('invalid_name');
end;

end.
