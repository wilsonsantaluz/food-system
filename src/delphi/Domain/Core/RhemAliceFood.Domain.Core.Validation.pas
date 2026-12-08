unit RhemAliceFood.Domain.Core.Validation;

// Regras de campo dos cadastros. Texto vazio = não informado. EDomainValidation com o código do campo.

interface

procedure InvalidField(const AField: string);
procedure CheckText(const AValue, AField: string; const ARequired: Boolean; const AMax: Integer);
// Texto sem espaços nem barras.
procedure CheckCode(const AValue, AField: string; const ARequired: Boolean; const AMax: Integer);
procedure CheckDigits(const AValue, AField: string; const ARequired: Boolean; const AMin, AMax: Integer);
procedure CheckChoice(const AValue, AField: string; const ARequired: Boolean; const AChoices: array of string);
procedure CheckReference(const AValue, AField: string; const ARequired: Boolean);
procedure CheckRange(const AValue: Int64; const AField: string; const AMin, AMax: Int64);

implementation

uses
  System.SysUtils, System.StrUtils, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats;

procedure InvalidField(const AField: string);
begin
  raise EDomainValidation.Create('invalid_field:' + AField);
end;

// True quando há valor a conferir.
function Present(const AValue, AField: string; const ARequired: Boolean): Boolean;
begin
  Result := AValue <> '';
  if ARequired and not Result then
    raise EDomainValidation.Create('required_field:' + AField);
end;

procedure CheckText(const AValue, AField: string; const ARequired: Boolean; const AMax: Integer);
var
  C: Char;
begin
  if not Present(AValue, AField, ARequired) then
    Exit;
  if Length(AValue) > AMax then
    InvalidField(AField);
  for C in AValue do
    if Ord(C) < 32 then
      InvalidField(AField);
end;

procedure CheckCode(const AValue, AField: string; const ARequired: Boolean; const AMax: Integer);
var
  C: Char;
begin
  CheckText(AValue, AField, ARequired, AMax);
  for C in AValue do
    if CharInSet(C, [' ', '/', '\']) then
      InvalidField(AField);
end;

procedure CheckDigits(const AValue, AField: string; const ARequired: Boolean; const AMin, AMax: Integer);
var
  C: Char;
begin
  if not Present(AValue, AField, ARequired) then
    Exit;
  if (Length(AValue) < AMin) or (Length(AValue) > AMax) then
    InvalidField(AField);
  for C in AValue do
    if not CharInSet(C, ['0'..'9']) then
      InvalidField(AField);
end;

procedure CheckChoice(const AValue, AField: string; const ARequired: Boolean; const AChoices: array of string);
begin
  if Present(AValue, AField, ARequired) and not MatchStr(AValue, AChoices) then
    InvalidField(AField);
end;

procedure CheckReference(const AValue, AField: string; const ARequired: Boolean);
begin
  if Present(AValue, AField, ARequired) and not IsCanonicalId(AValue) then
    InvalidField(AField);
end;

procedure CheckRange(const AValue: Int64; const AField: string; const AMin, AMax: Int64);
begin
  if (AValue < AMin) or (AValue > AMax) then
    InvalidField(AField);
end;

end.
