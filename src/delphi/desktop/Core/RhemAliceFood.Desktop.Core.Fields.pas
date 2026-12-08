unit RhemAliceFood.Desktop.Core.Fields;

// Erros de preenchimento levantados pelos controllers: a view mapeia a chave para o campo.

interface

uses
  System.SysUtils;

type
  TFieldHint = record
    Key, Text: string;
  end;

  EFieldError = class(Exception)
  private
    FHints: TArray<TFieldHint>;
  public
    constructor Create(const AMessage: string; const AHints: TArray<TFieldHint>);
    // Dica do campo ou '' quando ele está certo.
    function HintFor(const AKey: string): string;
    property Hints: TArray<TFieldHint> read FHints;
  end;

  // Acumula as dicas e levanta um único erro no fim.
  TFieldCheck = record
  private
    FHints: TArray<TFieldHint>;
  public
    procedure Fail(const AKey, AText: string);
    procedure Require(const AValue, AKey, AText: string);
    // AMessage vazio repete a primeira dica.
    procedure Done(const AMessage: string = '');
  end;

// Ordem de exibição: vazio vale 0; de 0 a 9999.
function PositionValue(const AText: string): Integer;

implementation

constructor EFieldError.Create(const AMessage: string; const AHints: TArray<TFieldHint>);
begin
  inherited Create(AMessage);
  FHints := AHints;
end;

function EFieldError.HintFor(const AKey: string): string;
var
  Hint: TFieldHint;
begin
  Result := '';
  for Hint in FHints do
    if Hint.Key = AKey then
      Exit(Hint.Text);
end;

procedure TFieldCheck.Fail(const AKey, AText: string);
var
  Hint: TFieldHint;
begin
  Hint.Key := AKey;
  Hint.Text := AText;
  FHints := FHints + [Hint];
end;

procedure TFieldCheck.Require(const AValue, AKey, AText: string);
begin
  if Trim(AValue) = '' then
    Fail(AKey, AText);
end;

procedure TFieldCheck.Done(const AMessage: string);
begin
  if Length(FHints) = 0 then
    Exit;
  if AMessage <> '' then
    raise EFieldError.Create(AMessage, FHints);
  raise EFieldError.Create(FHints[0].Text, FHints);
end;

function PositionValue(const AText: string): Integer;
begin
  if Trim(AText) = '' then
    Exit(0);
  if not TryStrToInt(AText, Result) or (Result < 0) or (Result > 9999) then
    raise EFieldError.Create('A ordem deve ser um número entre 0 e 9999.', []);
end;

end.
