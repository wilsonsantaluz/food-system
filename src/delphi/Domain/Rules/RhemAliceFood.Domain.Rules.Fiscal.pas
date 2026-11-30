unit RhemAliceFood.Domain.Rules.Fiscal;

// Regras puras da NFC-e (Fase 8). Sem ACBr, sem banco.
//
// Situação do documento: pending (sem resposta: falha antes ou durante o envio), contingency
// (emitida offline, tpEmis 9, aguardando transmissão), authorized (cStat 100/150), rejected
// (rejeição: corrigir e retransmitir com o mesmo número), denied (denegada: o número fica
// usado) e cancelled (evento 110111 homologado).
//
// Rateio: desconto (vDesc) e acréscimos (vOutro: taxa de serviço e de entrega) são distribuídos
// pelos itens na proporção do valor de cada um; os centavos que sobram vão para o maior item,
// para a soma bater exatamente com o total da nota.

interface

uses
  System.SysUtils;

type
  EFiscalRule = class(Exception);

  TFiscalOutcome = (foAuthorized, foRejected, foDenied, foDuplicate, foUnavailable, foCancelled);

  TFiscalRules = class
  public
    // Classifica o cStat devolvido pela SEFAZ na autorização ou na consulta.
    class function Classify(const ACode: Integer): TFiscalOutcome; static;
    class function OutcomeStatus(const AOutcome: TFiscalOutcome): string; static;
    // Distribui AAmount pelos pesos (valores dos itens); soma exata, nada negativo.
    class function Allocate(const AAmount: Int64; const AWeights: TArray<Int64>): TArray<Int64>; static;
    // Justificativa de cancelamento, inutilização e contingência: 15 a 255 caracteres.
    class procedure CheckJustification(const AText: string); static;
    // Chave de acesso que a SEFAZ cita na mensagem de duplicidade ("[chNFe:...]"), ou ''.
    class function KeyInMessage(const AMessage: string): string; static;
    // Situações que podem ser retransmitidas (pendente, contingência, rejeitada).
    class function CanRetransmit(const AStatus: string): Boolean; static;
  end;

implementation

class function TFiscalRules.Classify(const ACode: Integer): TFiscalOutcome;
begin
  case ACode of
    100, 150: Result := foAuthorized;
    101, 135, 151, 155: Result := foCancelled;
    110, 205, 301, 302, 303: Result := foDenied;
    204, 539: Result := foDuplicate;
    // Serviço paralisado ou sem resposta: tratado como falha de comunicação (vai para contingência).
    0, 108, 109: Result := foUnavailable;
  else
    Result := foRejected;
  end;
end;

class function TFiscalRules.OutcomeStatus(const AOutcome: TFiscalOutcome): string;
const
  Names: array[TFiscalOutcome] of string = ('authorized', 'rejected', 'denied', 'pending', 'pending', 'cancelled');
begin
  Result := Names[AOutcome];
end;

class function TFiscalRules.Allocate(const AAmount: Int64; const AWeights: TArray<Int64>): TArray<Int64>;
var
  Total, Used: Int64;
  I, Largest: Integer;
begin
  SetLength(Result, Length(AWeights));
  if (AAmount <= 0) or (Length(AWeights) = 0) then
  begin
    for I := 0 to High(Result) do Result[I] := 0;
    Exit;
  end;
  Total := 0;
  Largest := 0;
  for I := 0 to High(AWeights) do
  begin
    if AWeights[I] < 0 then raise EFiscalRule.Create('invalid_weight');
    Inc(Total, AWeights[I]);
    if AWeights[I] > AWeights[Largest] then Largest := I;
  end;
  if Total = 0 then raise EFiscalRule.Create('invalid_weight');
  Used := 0;
  for I := 0 to High(AWeights) do
  begin
    // AAmount * peso / total sem estourar: parte inteira exata e o resto em ponto flutuante.
    Result[I] := (AAmount div Total) * AWeights[I] + Trunc(Extended(AAmount mod Total) * AWeights[I] / Total);
    Inc(Used, Result[I]);
  end;
  Inc(Result[Largest], AAmount - Used);
end;

class procedure TFiscalRules.CheckJustification(const AText: string);
begin
  if (Length(Trim(AText)) < 15) or (Length(Trim(AText)) > 255) then
    raise EFiscalRule.Create('invalid_field:reason');
end;

class function TFiscalRules.KeyInMessage(const AMessage: string): string;
var
  I: Integer;
  Digits: string;
begin
  // Ex.: "Rejeição: Duplicidade de NF-e, com diferença na Chave de Acesso [chNFe:3526...][nRec:...]"
  Result := '';
  Digits := '';
  for I := 1 to Length(AMessage) do
    if CharInSet(AMessage[I], ['0'..'9']) then
    begin
      Digits := Digits + AMessage[I];
      if Length(Digits) = 44 then Exit(Digits);
    end
    else
      Digits := '';
end;

class function TFiscalRules.CanRetransmit(const AStatus: string): Boolean;
begin
  Result := (AStatus = 'pending') or (AStatus = 'contingency') or (AStatus = 'rejected');
end;

end.
