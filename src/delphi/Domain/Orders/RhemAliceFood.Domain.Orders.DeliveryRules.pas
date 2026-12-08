unit RhemAliceFood.Domain.Orders.DeliveryRules;

// Regras puras de entrega e retirada (Fase 4). Canais do pedido: salon (mesa), counter (balcão),
// pickup (retirada) e delivery (entrega). Só retirada e entrega têm etapas:
//   entrega:  started → preparing → ready → dispatched → delivered
//   retirada: started → preparing → ready → picked_up
// A etapa só avança (pode pular etapas) e não volta. A etapa final não depende do pagamento: o
// entregador pode voltar com o dinheiro depois. "Finalizar ao pagar" leva à etapa final quando o
// pagamento quita o pedido.

interface

uses
  System.SysUtils;

type
  EDeliveryRule = class(Exception);

  TOrderStage = (stStarted, stPreparing, stReady, stDispatched, stDelivered, stPickedUp);

  TDeliveryRules = class
  public
    class function StageText(const AStage: TOrderStage): string; static;
    class function ParseStage(const AText: string): TOrderStage; static;
    class function ValidChannel(const AChannel: string): Boolean; static;
    // Retirada e entrega têm etapas; salão e balcão não.
    class function HasStages(const AChannel: string): Boolean; static;
    class function FinalStage(const AChannel: string): TOrderStage; static;
    // Confere a mudança de etapa: a nova precisa existir no canal e vir depois da atual.
    class procedure CheckAdvance(const AChannel: string; const ACurrent, ANext: TOrderStage); static;
    // Taxa de entrega: só no canal delivery, de 0 a R$ 9.999,99.
    class function DeliveryFee(const AChannel: string; const AFeeCents: Int64): Int64; static;
  end;

implementation

const
  StageNames: array[TOrderStage] of string = ('started', 'preparing', 'ready', 'dispatched', 'delivered',
    'picked_up');
  // Ordem de cada etapa no fluxo (entregue e retirado são finais, cada um do seu canal).
  StageOrder: array[TOrderStage] of Integer = (0, 1, 2, 3, 4, 4);

class function TDeliveryRules.StageText(const AStage: TOrderStage): string;
begin
  Result := StageNames[AStage];
end;

class function TDeliveryRules.ParseStage(const AText: string): TOrderStage;
begin
  for Result := Low(TOrderStage) to High(TOrderStage) do
    if StageNames[Result] = AText then
      Exit;
  raise EDeliveryRule.Create('invalid_field:stage');
end;

class function TDeliveryRules.ValidChannel(const AChannel: string): Boolean;
begin
  Result := (AChannel = 'salon') or (AChannel = 'counter') or (AChannel = 'pickup') or (AChannel = 'delivery');
end;

class function TDeliveryRules.HasStages(const AChannel: string): Boolean;
begin
  Result := (AChannel = 'pickup') or (AChannel = 'delivery');
end;

class function TDeliveryRules.FinalStage(const AChannel: string): TOrderStage;
begin
  if AChannel = 'delivery' then
    Result := stDelivered
  else if AChannel = 'pickup' then
    Result := stPickedUp
  else
    raise EDeliveryRule.Create('stage_not_applicable');
end;

class procedure TDeliveryRules.CheckAdvance(const AChannel: string; const ACurrent, ANext: TOrderStage);
begin
  if not HasStages(AChannel) then
    raise EDeliveryRule.Create('stage_not_applicable');
  // Em rota e entregue só na entrega; retirado só na retirada.
  if ((AChannel = 'pickup') and (ANext in [stDispatched, stDelivered])) or
    ((AChannel = 'delivery') and (ANext = stPickedUp)) then
    raise EDeliveryRule.Create('invalid_field:stage');
  if StageOrder[ANext] <= StageOrder[ACurrent] then
    raise EDeliveryRule.Create('invalid_stage_transition');
end;

class function TDeliveryRules.DeliveryFee(const AChannel: string; const AFeeCents: Int64): Int64;
begin
  if (AFeeCents < 0) or (AFeeCents > 999999) then
    raise EDeliveryRule.Create('invalid_field:delivery_fee_cents');
  if AChannel = 'delivery' then
    Result := AFeeCents
  else
    Result := 0;
end;

end.
