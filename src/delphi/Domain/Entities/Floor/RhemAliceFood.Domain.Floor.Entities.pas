unit RhemAliceFood.Domain.Floor.Entities;

// Salão da filial: ambientes, mesas e cartões-comanda. Texto vazio = não informado.

interface

uses
  RhemAliceFood.Domain.Core.Entity;

type
  TRoomData = record
    Name: string;
    Position: Integer;
  end;

  TRoom = class(TRecordEntity<TRoomData>)
  strict protected
    procedure Validate(const AData: TRoomData); override;
  end;

  TDiningTableData = record
    RoomId, Identification: string;
    Capacity: TOptionalInt;
    Position: Integer;
  end;

  TDiningTable = class(TRecordEntity<TDiningTableData>)
  strict protected
    procedure Validate(const AData: TDiningTableData); override;
  end;

  // Cartão-comanda: cartão físico (por conta do cliente) com um código impresso, ex.: REST-001.
  // CodeKey é a forma comparável do código (ver TTabCardRules.Key), calculada ao gravar.
  TTabCardData = record
    Code, CodeKey: string;
  end;

  TTabCard = class(TRecordEntity<TTabCardData>)
  strict protected
    procedure Validate(const AData: TTabCardData); override;
  end;

  TTabCardState = (tcUnknown, tcInactive, tcFree, tcInUse);

  // Resposta da conferência de um código digitado. Em tcInUse, a comanda aberta do cartão.
  TTabCardCheck = record
    State: TTabCardState;
    Code, CardId, OrderId, TableName: string;
    OrderNumber: Integer;
    Suggestions: TArray<string>;
  end;

  // Consultas do cartão que não são CRUD (SQL no repositório; nada é gravado aqui).
  ITabCardLookup = interface
    function FindByKey(const AEstablishmentId, AKey: string; out ACardId, ACode: string;
      out AActive: Boolean): Boolean;
    // Comanda aberta (aberta ou fechando) que usa o cartão.
    function OpenOrder(const ACardId: string; out AOrderId, ATableName: string;
      out AOrderNumber: Integer): Boolean;
    function ActiveCodes(const AEstablishmentId: string): TArray<string>;
  end;

  TTabCardRules = class
  public
    const MaxCodeLength = 20;
    const MaxBatch = 500;
    const MaxSuggestions = 3;
    // Forma de exibição: sem espaços nas pontas, em maiúsculas.
    class function Normalize(const AText: string): string; static;
    // Forma comparável: só letras A-Z e dígitos, e os zeros à esquerda do número final somem.
    // "rest 001", "REST-1" e "Rest001" têm a mesma chave; assim o cliente não erra por detalhe.
    class function Key(const AText: string): string; static;
    // Códigos de uma faixa: prefixo + número com AWidth dígitos (EDomainValidation se inválida).
    class function Expand(const APrefix: string; const AFrom, ATo, AWidth: Integer): TArray<string>; static;
    // Códigos cadastrados que diferem da chave digitada por um só engano (caractere a mais ou a menos, letra
    // trocada ou duas trocadas de lugar; dígito trocado por outro não conta). Exige chave com 3+ caracteres.
    class function Suggest(const AKey: string; const ACodes: TArray<string>): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Domain.Core.Validation, RhemAliceFood.Domain.Core.Exceptions;

// True quando A e B são iguais ou diferem por uma inserção, remoção, troca de letra ou inversão de vizinhas.
function WithinOneEdit(const A, B: string): Boolean;
var
  I, LA, LB: Integer;
begin
  LA := Length(A);
  LB := Length(B);
  if Abs(LA - LB) > 1 then
    Exit(False);
  I := 1;
  while (I <= LA) and (I <= LB) and (A[I] = B[I]) do
    Inc(I);
  if (I > LA) and (I > LB) then
    Exit(True);
  if LA = LB then
  begin
    // Número de cartão é arbitrário: trocar um dígito por outro leva a outro cartão, não a um engano.
    if (Copy(A, I + 1, MaxInt) = Copy(B, I + 1, MaxInt)) and
      not (CharInSet(A[I], ['0'..'9']) and CharInSet(B[I], ['0'..'9'])) then
      Exit(True);
    Exit((I < LA) and (A[I] = B[I + 1]) and (A[I + 1] = B[I]) and
      (Copy(A, I + 2, MaxInt) = Copy(B, I + 2, MaxInt)));
  end;
  if LA > LB then
    Result := Copy(A, I + 1, MaxInt) = Copy(B, I, MaxInt)
  else
    Result := Copy(A, I, MaxInt) = Copy(B, I + 1, MaxInt);
end;

class function TTabCardRules.Normalize(const AText: string): string;
begin
  Result := UpperCase(Trim(AText));
end;

class function TTabCardRules.Key(const AText: string): string;
var
  C: Char;
  Start: Integer;
begin
  Result := '';
  for C in Normalize(AText) do
    if CharInSet(C, ['A'..'Z', '0'..'9']) then
      Result := Result + C;
  Start := Length(Result);
  while (Start > 0) and CharInSet(Result[Start], ['0'..'9']) do
    Dec(Start);
  while (Start + 1 < Length(Result)) and (Result[Start + 1] = '0') do
    Delete(Result, Start + 1, 1);
end;

class function TTabCardRules.Expand(const APrefix: string; const AFrom, ATo, AWidth: Integer): TArray<string>;
const
  MaxNumber = 99999999;
var
  Prefix, Digits, Code: string;
  I: Integer;
begin
  Prefix := Normalize(APrefix);
  CheckCode(Prefix, 'prefix', False, MaxCodeLength - 1);
  if (AFrom < 0) or (AFrom > MaxNumber) then
    raise EDomainValidation.Create('invalid_field:from');
  if (ATo < AFrom) or (ATo > MaxNumber) or (ATo - AFrom + 1 > MaxBatch) then
    raise EDomainValidation.Create('invalid_field:to');
  if (AWidth < 0) or (AWidth > 8) then
    raise EDomainValidation.Create('invalid_field:width');
  SetLength(Result, ATo - AFrom + 1);
  for I := AFrom to ATo do
  begin
    Digits := IntToStr(I);
    if Length(Digits) < AWidth then
      Digits := StringOfChar('0', AWidth - Length(Digits)) + Digits;
    Code := Prefix + Digits;
    if Length(Code) > MaxCodeLength then
      raise EDomainValidation.Create('invalid_field:prefix');
    Result[I - AFrom] := Code;
  end;
end;

class function TTabCardRules.Suggest(const AKey: string; const ACodes: TArray<string>): TArray<string>;
var
  Code, Other: string;
begin
  Result := nil;
  if Length(AKey) < 3 then
    Exit;
  for Code in ACodes do
  begin
    Other := Key(Code);
    if (Other <> AKey) and WithinOneEdit(AKey, Other) then
    begin
      Result := Result + [Code];
      if Length(Result) >= MaxSuggestions then
        Exit;
    end;
  end;
end;

procedure TTabCard.Validate(const AData: TTabCardData);
begin
  CheckCode(AData.Code, 'code', True, TTabCardRules.MaxCodeLength);
  // Precisa ter ao menos uma letra ou dígito, senão não há como conferir o que o cliente digita.
  if TTabCardRules.Key(AData.Code) = '' then
    raise EDomainValidation.Create('invalid_field:code');
end;

procedure TRoom.Validate(const AData: TRoomData);
begin
  CheckText(AData.Name, 'name', True, 80);
  CheckRange(AData.Position, 'position', 0, 9999);
end;

procedure TDiningTable.Validate(const AData: TDiningTableData);
begin
  CheckReference(AData.RoomId, 'room_id', True);
  CheckCode(AData.Identification, 'identification', True, 20);
  if AData.Capacity <> 0 then
    CheckRange(AData.Capacity, 'capacity', 1, 999);
  CheckRange(AData.Position, 'position', 0, 9999);
end;

end.
