unit RhemAliceFood.Domain.Orders.CardRules;

// Cobrança em maquininha: situações da intenção de pagamento e regras do pedido de autorização.
// Uma cobrança enviada não é dinheiro recebido: só "recorded" tem recebimento na comanda.
//   sending     gravada, antes de o provedor responder
//   pending     na maquininha, aguardando
//   processing  o cliente está pagando
//   unknown     não se sabe se o provedor recebeu; nunca reenviar
//   approved    dinheiro confirmado, recebimento ainda não lançado
//   recorded    recebimento lançado na comanda e no caixa
//   declined / cancelled / failed   encerradas sem dinheiro
//   refund_pending / refunded       estorno no provedor

interface

const
  CardSimulation = 'simulation';
  CardHomologation = 'homologation';
  CardProduction = 'production';

type
  TCardRules = class
  public
    class function ValidEnvironment(const AValue: string): Boolean; static;
    class function ValidKind(const AValue: string): Boolean; static;
    // Parcelas só no crédito (1..12).
    class function ValidInstallments(const AKind: string; const AInstallments: Integer): Boolean; static;
    // Reserva saldo da comanda: ainda pode virar (ou já é) dinheiro sem recebimento lançado.
    class function Reserves(const AStatus: string): Boolean; static;
    // O servidor ainda precisa consultar o provedor.
    class function Watched(const AStatus: string): Boolean; static;
  end;

implementation

uses
  System.StrUtils;

class function TCardRules.ValidEnvironment(const AValue: string): Boolean;
begin
  Result := MatchStr(AValue, [CardSimulation, CardHomologation, CardProduction]);
end;

class function TCardRules.ValidKind(const AValue: string): Boolean;
begin
  Result := MatchStr(AValue, ['CREDIT', 'DEBIT', 'PIX', 'VOUCHER']);
end;

class function TCardRules.ValidInstallments(const AKind: string; const AInstallments: Integer): Boolean;
begin
  if AKind = 'CREDIT' then
    Result := (AInstallments >= 1) and (AInstallments <= 12)
  else
    Result := AInstallments = 1;
end;

class function TCardRules.Reserves(const AStatus: string): Boolean;
begin
  Result := MatchStr(AStatus, ['sending', 'pending', 'processing', 'unknown', 'approved']);
end;

class function TCardRules.Watched(const AStatus: string): Boolean;
begin
  Result := MatchStr(AStatus, ['sending', 'pending', 'processing', 'unknown', 'refund_pending']);
end;

end.
