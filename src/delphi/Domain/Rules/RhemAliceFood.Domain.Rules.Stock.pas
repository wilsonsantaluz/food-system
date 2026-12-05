unit RhemAliceFood.Domain.Rules.Stock;

// Regras puras de estoque (Frente B): conversão de unidade, custo por unidade base, total de
// linha e custo médio ponderado. Toda aritmética é inteira — quantidades em milésimos da
// unidade base e custos em centavos — para não introduzir erro de ponto flutuante no razão.
// O serviço de estoque usa estas funções; os testes exercitam exatamente as mesmas.

interface

uses
  System.SysUtils;

type
  EStockRule = class(Exception);

  TStockRules = class
  public
    // 10 caixas com fator 12000 (12 un por caixa) => 120000 milésimos = 120 unidades.
    class function BaseQuantityMilli(const AQuantityMilli, AFactorMilli: Int64): Int64; static;
    // Custo por unidade base, arredondado ao centavo mais próximo.
    class function BaseCostCents(const AUnitCostCents, AFactorMilli: Int64): Int64; static;
    // Total da linha (quantidade na unidade informada x custo unitário), em centavos.
    class function LineTotalCents(const AQuantityMilli, AUnitCostCents: Int64): Int64; static;
    // Custo médio ponderado após uma entrada. Saldo anterior zero ou negativo assume o custo
    // da reposição; saídas preservam o custo vigente (não passam por aqui).
    class function WeightedCostCents(const AQuantityMilli, ACostCents, AAddedMilli,
      AAddedCostCents: Int64): Int64; static;
  end;

implementation

class function TStockRules.BaseQuantityMilli(const AQuantityMilli, AFactorMilli: Int64): Int64;
begin
  if AFactorMilli <= 0 then raise EStockRule.Create('invalid_conversion_factor');
  if AQuantityMilli < 0 then raise EStockRule.Create('invalid_quantity');
  Result := (AQuantityMilli * AFactorMilli) div 1000;
end;

class function TStockRules.BaseCostCents(const AUnitCostCents, AFactorMilli: Int64): Int64;
begin
  if AFactorMilli <= 0 then raise EStockRule.Create('invalid_conversion_factor');
  if AUnitCostCents < 0 then raise EStockRule.Create('invalid_cost');
  Result := (AUnitCostCents * 1000 + AFactorMilli div 2) div AFactorMilli;
end;

class function TStockRules.LineTotalCents(const AQuantityMilli, AUnitCostCents: Int64): Int64;
begin
  if AQuantityMilli < 0 then raise EStockRule.Create('invalid_quantity');
  if AUnitCostCents < 0 then raise EStockRule.Create('invalid_cost');
  Result := (AQuantityMilli * AUnitCostCents + 500) div 1000;
end;

class function TStockRules.WeightedCostCents(const AQuantityMilli, ACostCents, AAddedMilli,
  AAddedCostCents: Int64): Int64;
var
  NewQuantity: Int64;
begin
  if AAddedMilli < 0 then raise EStockRule.Create('invalid_quantity');
  if (AQuantityMilli > 0) and (ACostCents < 0) then raise EStockRule.Create('invalid_cost');
  if AAddedCostCents < 0 then raise EStockRule.Create('invalid_cost');
  NewQuantity := AQuantityMilli + AAddedMilli;
  if (AQuantityMilli > 0) and (NewQuantity > 0) then
    Result := (AQuantityMilli * ACostCents + AAddedMilli * AAddedCostCents) div NewQuantity
  else
    Result := AAddedCostCents;
end;

end.
