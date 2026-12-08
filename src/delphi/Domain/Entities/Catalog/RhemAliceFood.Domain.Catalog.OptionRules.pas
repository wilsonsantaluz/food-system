unit RhemAliceFood.Domain.Catalog.OptionRules;

interface

uses System.SysUtils;

type
  EOptionRule = class(Exception);
  TOptionSelection = record
    OptionId: string;
    Quantity: Integer;
  end;
  TOptionDefinition = record
    Id, GroupId, ProductId, Description: string;
    AdditionalCents: Int64;
    Included: Boolean;
    // Fase 9.4: preço vigente do sabor (grupos 'average'), preenchido só pela fachada do tablet
    // para o cálculo visual; o servidor recalcula no envio.
    PriceCents: Int64;
    HasPrice: Boolean;
  end;
  TOptionGroup = record
    Id, Question, Pricing: string;
    MinAnswers, MaxAnswers, MinQuantity, MaxQuantity: Integer;
    Options: TArray<TOptionDefinition>;
  end;
  TOptionRules = class
  public
    class procedure Validate(const AGroups: TArray<TOptionGroup>;
      const ASelections: TArray<TOptionSelection>); static;
    // C4: media ponderada pela quantidade, arredondamento so no valor final.
    class function Average(const APrices: TArray<Int64>; const AQuantities: TArray<Integer>): Int64; static;
  end;

implementation

class procedure TOptionRules.Validate(const AGroups: TArray<TOptionGroup>;
  const ASelections: TArray<TOptionSelection>);
var
  Group: TOptionGroup;
  Option: TOptionDefinition;
  Selection: TOptionSelection;
  I, J, Answers: Integer;
  Quantity: Int64;
  Found: Boolean;
begin
  if Length(ASelections) > 100 then
    raise EOptionRule.Create('invalid_field:options');
  for I := 0 to High(ASelections) do
  begin
    Selection := ASelections[I];
    if (Selection.Quantity < 1) or (Selection.Quantity > 9999) then
      raise EOptionRule.Create('invalid_field:options.quantity');
    for J := 0 to I - 1 do
      if ASelections[J].OptionId = Selection.OptionId then
        raise EOptionRule.Create('duplicate_option');
    Found := False;
    for Group in AGroups do
      for Option in Group.Options do
        if Option.Id = Selection.OptionId then Found := True;
    if not Found then raise EOptionRule.Create('invalid_reference:option_id');
  end;
  for Group in AGroups do
  begin
    Answers := 0;
    Quantity := 0;
    for Selection in ASelections do
      for Option in Group.Options do
        if Option.Id = Selection.OptionId then
        begin
          Inc(Answers);
          Inc(Quantity, Selection.Quantity);
        end;
    if (Answers < Group.MinAnswers) or (Answers > Group.MaxAnswers) or
      (Quantity < Group.MinQuantity) or (Quantity > Group.MaxQuantity) then
      raise EOptionRule.Create('option_group_limits:' + Group.Id);
  end;
end;

class function TOptionRules.Average(const APrices: TArray<Int64>;
  const AQuantities: TArray<Integer>): Int64;
var I: Integer; Total, Quantity, Part: Int64;
begin
  if (Length(APrices) = 0) or (Length(APrices) <> Length(AQuantities)) then
    raise EOptionRule.Create('invalid_flavors');
  Total := 0; Quantity := 0;
  for I := 0 to High(APrices) do
  begin
    if (APrices[I] < 0) or (AQuantities[I] < 1) or (AQuantities[I] > 9999) or
      (APrices[I] > High(Int64) div AQuantities[I]) then
      raise EOptionRule.Create('invalid_flavors');
    Part := APrices[I] * AQuantities[I];
    if (Total > High(Int64) - Part) or (Quantity > High(Int64) - AQuantities[I]) then
      raise EOptionRule.Create('invalid_flavors');
    Inc(Total, Part); Inc(Quantity, AQuantities[I]);
  end;
  Result := Total div Quantity;
  if Total mod Quantity >= (Quantity + 1) div 2 then Inc(Result);
end;

end.
