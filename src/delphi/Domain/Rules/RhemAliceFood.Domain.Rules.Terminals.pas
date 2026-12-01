unit RhemAliceFood.Domain.Rules.Terminals;

// Regras puras dos terminais de autoatendimento (tablet fixo de uma mesa, Fase 9.2):
// código de pareamento, credencial do dispositivo (cookie HttpOnly), situação do terminal e
// instantes UTC em texto ('AAAA-MM-DDThh:mm:ssZ', comparáveis como texto).

interface

uses
  System.SysUtils;

const
  PairingCodeLength = 8;
  // Sem caracteres ambíguos (0/O, 1/I/L): o funcionário digita o código no tablet.
  PairingCodeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  PairingCodeSeconds = 600;        // validade do código
  PairingMaxFailures = 10;         // falhas por IP na janela antes do bloqueio
  PairingWindowSeconds = 900;
  PairingBlockSeconds = 900;
  TerminalTouchSeconds = 60;       // last_seen_at gravado no máximo a cada minuto
  TerminalCookieName = 'rf_terminal';
  TerminalCookiePath = '/v1/tablet';
  // Cabeçalho obrigatório nas escritas do tablet (CSRF): formulário de outro site não o envia
  // e fetch de outra origem exige preflight, que a API não concede a cookies.
  TerminalCsrfHeader = 'X-RhemAlice-Terminal';

type
  TTerminalState = (tsInactive, tsUnpaired, tsPending, tsPaired);

  TTerminalRules = class
  public
    // Código de 8 caracteres a partir de bytes aleatórios em hexadecimal (rejeição sem viés).
    class function CodeFromRandom(const ARandomHex: string): string; static;
    // Aceita minúsculas, hífen e espaços; '' quando não é um código possível.
    class function NormalizeCode(const AInput: string): string; static;
    // 'ABCDEFGH' -> 'ABCD-EFGH' (exibição no Desktop).
    class function FormatCode(const ACode: string): string; static;
    // Segredo do dispositivo: 64 hexadecimais minúsculos (32 bytes aleatórios).
    class function ValidSecret(const AText: string): Boolean; static;
    // Valor do cookie ANome no cabeçalho Cookie ('' se ausente).
    class function CookieValue(const ACookieHeader, AName: string): string; static;
    class function State(const AActive, APaired, APending: Boolean): TTerminalState; static;
    class function StateName(const AState: TTerminalState): string; static;
    class function UtcText(const AValue: TDateTime): string; static;
    class function AddSeconds(const AUtc: string; const ASeconds: Integer): string; static;
    class function TouchDue(const ALastSeen, ANow: string): Boolean; static;
    // Índices da primeira ocorrência de cada chave, na ordem de entrada (Fase 9.3: um produto
    // em dois cardápios do salão aparece uma vez no tablet; categorias na ordem do cardápio).
    class function FirstOccurrences(const AKeys: TArray<string>): TArray<Integer>; static;
  end;

implementation

uses
  System.DateUtils;

class function TTerminalRules.CodeFromRandom(const ARandomHex: string): string;
const
  Limit = 248; // 8 x 31: bytes acima disso são descartados (distribuição uniforme)
var
  I, Value: Integer;
begin
  Result := '';
  I := 1;
  while (Length(Result) < PairingCodeLength) and (I < Length(ARandomHex)) do
  begin
    Value := StrToIntDef('$' + Copy(ARandomHex, I, 2), -1);
    Inc(I, 2);
    if Value < 0 then
      raise EArgumentException.Create('invalid_random');
    if Value < Limit then
      Result := Result + PairingCodeAlphabet[(Value mod Length(PairingCodeAlphabet)) + 1];
  end;
  if Length(Result) <> PairingCodeLength then
    raise EArgumentException.Create('insufficient_random');
end;

class function TTerminalRules.NormalizeCode(const AInput: string): string;
var
  C: Char;
begin
  Result := '';
  if Length(AInput) > 32 then
    Exit;
  for C in UpperCase(AInput) do
  begin
    if (C = '-') or (C = ' ') then
      Continue;
    if Pos(C, PairingCodeAlphabet) = 0 then
      Exit('');
    Result := Result + C;
  end;
  if Length(Result) <> PairingCodeLength then
    Result := '';
end;

class function TTerminalRules.FormatCode(const ACode: string): string;
begin
  Result := Copy(ACode, 1, 4) + '-' + Copy(ACode, 5, MaxInt);
end;

class function TTerminalRules.ValidSecret(const AText: string): Boolean;
var
  C: Char;
begin
  Result := Length(AText) = 64;
  for C in AText do
    Result := Result and CharInSet(C, ['0'..'9', 'a'..'f']);
end;

class function TTerminalRules.CookieValue(const ACookieHeader, AName: string): string;
var
  Part: string;
  Separator: Integer;
begin
  Result := '';
  for Part in ACookieHeader.Split([';']) do
  begin
    Separator := Pos('=', Part);
    if (Separator > 0) and (Trim(Copy(Part, 1, Separator - 1)) = AName) then
      Exit(Trim(Copy(Part, Separator + 1, MaxInt)));
  end;
end;

class function TTerminalRules.State(const AActive, APaired, APending: Boolean): TTerminalState;
begin
  if not AActive then
    Result := tsInactive
  else if APaired then
    Result := tsPaired
  else if APending then
    Result := tsPending
  else
    Result := tsUnpaired;
end;

class function TTerminalRules.StateName(const AState: TTerminalState): string;
begin
  case AState of
    tsInactive: Result := 'inactive';
    tsPaired: Result := 'paired';
    tsPending: Result := 'pending';
  else
    Result := 'unpaired';
  end;
end;

class function TTerminalRules.UtcText(const AValue: TDateTime): string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', AValue);
end;

class function TTerminalRules.AddSeconds(const AUtc: string; const ASeconds: Integer): string;
begin
  Result := UtcText(IncSecond(ISO8601ToDate(AUtc, True), ASeconds));
end;

class function TTerminalRules.TouchDue(const ALastSeen, ANow: string): Boolean;
begin
  Result := (ALastSeen = '') or
    (SecondsBetween(ISO8601ToDate(ANow, True), ISO8601ToDate(ALastSeen, True)) >= TerminalTouchSeconds);
end;

class function TTerminalRules.FirstOccurrences(const AKeys: TArray<string>): TArray<Integer>;
var
  I, J: Integer;
  Seen: Boolean;
begin
  Result := nil;
  for I := 0 to High(AKeys) do
  begin
    Seen := False;
    for J in Result do
      if AKeys[J] = AKeys[I] then
      begin
        Seen := True;
        Break;
      end;
    if not Seen then
      Result := Result + [I];
  end;
end;

end.
