unit RhemAliceFood.Domain.SelfService.TerminalRules;

// Regras puras dos terminais de autoatendimento (tablet fixo de uma mesa, Fase 9.2):
// código de pareamento, credencial do dispositivo (cookie HttpOnly), situação do terminal e
// instantes UTC em texto ('AAAA-MM-DDThh:mm:ssZ', comparáveis como texto).

interface

uses
  System.SysUtils, RhemAliceFood.Domain.Catalog.OptionRules;

const
  PairingCodeLength = 8;
  // Sem caracteres ambíguos (0/O, 1/I/L): o funcionário digita o código no tablet.
  PairingCodeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  // Fase 9.7: código curto impresso da mesa e PIN individual do funcionário.
  TableCodeMaxLength = 20;
  PinLength = 6;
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
  // Fase 9.4: limites de um envio do tablet (o servidor revalida todas as regras de pedidos).
  TabletMaxLines = 50;
  TabletMaxQuantity = 99;

type
  TTerminalState = (tsInactive, tsUnpaired, tsPending, tsPaired);

  // Uma linha do carrinho do tablet, como chega no envio. ExpectedTotalCents é o total que o
  // consumidor viu (produto + adicionais): nunca é cobrado, só comparado com o preço vigente.
  TTabletLine = record
    ProductId, SizeId, Note: string;
    Quantity: Integer;
    ExpectedTotalCents: Int64;
    Options: TArray<TOptionSelection>;
  end;

  TTerminalRules = class
  public
    // Código de 8 caracteres a partir de bytes aleatórios em hexadecimal (rejeição sem viés).
    class function CodeFromRandom(const ARandomHex: string): string; static;
    // Fase 9.7: o mesmo gerador para o código curto da mesa (6 caracteres).
    class function CodeFromRandomLength(const ARandomHex: string; const ALength: Integer): string; static;
    // Aceita minúsculas, hífen e espaços; '' quando não é um código possível.
    class function NormalizeCode(const AInput: string): string; static;
    class function NormalizeShortCode(const AInput: string; const ALength: Integer): string; static;
    // Código de mesa digitado pelo garçom: 6 caracteres do mesmo alfabeto sem ambíguos.
    class function NormalizeTableCode(const AInput: string): string; static;
    class function FormatTableCode(const ACode: string): string; static;
    // PIN individual: exatamente 6 dígitos.
    class function ValidPin(const APin: string): Boolean; static;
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
    // Chave de idempotência do envio: 16 a 64 caracteres [A-Za-z0-9-] (o tablet usa um UUID).
    class function ValidIdempotencyKey(const AKey: string): Boolean; static;
    // Texto canônico do envio (atendimento + linhas, na ordem): mesma chave com outro conteúdo
    // é recusada comparando o SHA-256 deste texto. Textos livres vão com o comprimento na frente.
    class function SubmissionText(const AAttendanceId: string; const ALines: TArray<TTabletLine>): string; static;
    class function SubmissionHash(const AAttendanceId: string; const ALines: TArray<TTabletLine>): string; static;
    // If-None-Match (lista, '*' ou W/) contém a ETag? (cache condicional das fotos do tablet)
    class function ETagMatches(const AIfNoneMatch, AETag: string): Boolean; static;
    // Fase 9.5: chamados da mesa. Tipos waiter|bill|help; aberto = pending|acknowledged.
    class function ValidRequestKind(const AKind: string): Boolean; static;
    class function RequestOpen(const AStatus: string): Boolean; static;
    // Situação depois da ação (acknowledge|resolve|cancel) ou '' se a ação não vale nesta situação:
    // ver só o pendente; resolver o pendente ou o visto; o consumidor cancela só o pendente.
    class function RequestTransition(const AStatus, AAction: string): string; static;
  end;

implementation

uses
  System.DateUtils, System.Hash;

class function TTerminalRules.CodeFromRandom(const ARandomHex: string): string;
begin
  Result := CodeFromRandomLength(ARandomHex, PairingCodeLength);
end;

class function TTerminalRules.CodeFromRandomLength(const ARandomHex: string; const ALength: Integer): string;
const
  Limit = 248; // 8 x 31: bytes acima disso são descartados (distribuição uniforme)
var
  I, Value: Integer;
begin
  if (ALength < 1) or (ALength > 32) then
    raise EArgumentException.Create('invalid_length');
  Result := '';
  I := 1;
  while (Length(Result) < ALength) and (I < Length(ARandomHex)) do
  begin
    Value := StrToIntDef('$' + Copy(ARandomHex, I, 2), -1);
    Inc(I, 2);
    if Value < 0 then
      raise EArgumentException.Create('invalid_random');
    if Value < Limit then
      Result := Result + PairingCodeAlphabet[(Value mod Length(PairingCodeAlphabet)) + 1];
  end;
  if Length(Result) <> ALength then
    raise EArgumentException.Create('insufficient_random');
end;

class function TTerminalRules.NormalizeCode(const AInput: string): string;
begin
  Result := NormalizeShortCode(AInput, PairingCodeLength);
end;

class function TTerminalRules.NormalizeShortCode(const AInput: string; const ALength: Integer): string;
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
  if Length(Result) <> ALength then
    Result := '';
end;

class function TTerminalRules.NormalizeTableCode(const AInput: string): string;
begin
  // O código da mesa é o identificador do cadastro: não é gerado e não muda.
  Result := UpperCase(Trim(AInput));
  if (Result = '') or (Length(Result) > TableCodeMaxLength) then Result := '';
end;

class function TTerminalRules.FormatTableCode(const ACode: string): string;
begin
  Result := ACode;
end;

class function TTerminalRules.ValidPin(const APin: string): Boolean;
var
  C: Char;
begin
  Result := Length(APin) = PinLength;
  for C in APin do
    Result := Result and CharInSet(C, ['0'..'9']);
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

class function TTerminalRules.ValidIdempotencyKey(const AKey: string): Boolean;
var
  C: Char;
begin
  Result := (Length(AKey) >= 16) and (Length(AKey) <= 64);
  for C in AKey do
    Result := Result and CharInSet(C, ['0'..'9', 'a'..'z', 'A'..'Z', '-']);
end;

class function TTerminalRules.SubmissionText(const AAttendanceId: string; const ALines: TArray<TTabletLine>): string;
var
  Line: TTabletLine;
  Option: TOptionSelection;
  Builder: TStringBuilder;
begin
  Builder := TStringBuilder.Create;
  try
    Builder.Append('v1|').Append(LowerCase(AAttendanceId));
    for Line in ALines do
    begin
      Builder.Append('|p=').Append(LowerCase(Line.ProductId)).Append(';q=').Append(Line.Quantity)
        .Append(';e=').Append(Line.ExpectedTotalCents).Append(';n=').Append(Length(Line.Note)).Append(':')
        .Append(Line.Note).Append(';o=');
      for Option in Line.Options do
        Builder.Append(LowerCase(Option.OptionId)).Append('*').Append(Option.Quantity).Append(',');
    end;
    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

class function TTerminalRules.ETagMatches(const AIfNoneMatch, AETag: string): Boolean;
var
  Part, Tag: string;
begin
  Result := False;
  if (AETag = '') or (Length(AIfNoneMatch) > 1024) then
    Exit;
  for Part in AIfNoneMatch.Split([',']) do
  begin
    Tag := Trim(Part);
    if Tag.StartsWith('W/') then
      Tag := Copy(Tag, 3, MaxInt);
    if (Tag = '*') or (Tag = AETag) then
      Exit(True);
  end;
end;

class function TTerminalRules.SubmissionHash(const AAttendanceId: string; const ALines: TArray<TTabletLine>): string;
begin
  Result := LowerCase(THashSHA2.GetHashString(SubmissionText(AAttendanceId, ALines)));
end;

class function TTerminalRules.ValidRequestKind(const AKind: string): Boolean;
begin
  Result := (AKind = 'waiter') or (AKind = 'bill') or (AKind = 'help');
end;

class function TTerminalRules.RequestOpen(const AStatus: string): Boolean;
begin
  Result := (AStatus = 'pending') or (AStatus = 'acknowledged');
end;

class function TTerminalRules.RequestTransition(const AStatus, AAction: string): string;
begin
  Result := '';
  if (AAction = 'acknowledge') and (AStatus = 'pending') then
    Result := 'acknowledged'
  else if (AAction = 'resolve') and RequestOpen(AStatus) then
    Result := 'resolved'
  else if (AAction = 'cancel') and (AStatus = 'pending') then
    Result := 'cancelled';
end;

end.
