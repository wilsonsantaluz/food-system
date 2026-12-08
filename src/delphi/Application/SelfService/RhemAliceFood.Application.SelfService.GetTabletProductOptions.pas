unit RhemAliceFood.Application.SelfService.GetTabletProductOptions;

// Perguntas e complementos de um produto com preço no cardápio vigente (senão 404).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TGetTabletProductOptions = class(TTableTerminalUseCase)
  public
    function Execute(const ASecret, AProductId, ARequestId, AOrigin: string): TArray<TOptionGroup>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TGetTabletProductOptions.Execute(const ASecret, AProductId, ARequestId,
  AOrigin: string): TArray<TOptionGroup>;
var
  Scope: TRecordScope;
  Item: TMenuViewItem;
  Menu: TArray<TMenuViewItem>;
  Found: Boolean;
  G, O: Integer;
begin
  if FOrders = nil then
    raise ENotSupportedException.Create('tablet_options_not_configured');
  Scope := BeginTablet(ASecret);
  try
    Found := False;
    Menu := SalonMenu(Scope, UtcNowText);
    if IsCanonicalId(LowerCase(AProductId)) then
      for Item in Menu do
        if (Item.ProductId = LowerCase(AProductId)) and Item.HasPrice then
        begin
          Found := True;
          Break;
        end;
    if not Found then
      raise ERecordNotFound.Create('not_found');
    Result := FOrders.OptionGroups(Scope.CompanyId, LowerCase(AProductId));
    // Fase 9.4: sabores de grupo 'average' levam o preço vigente do produto no salão (o preço do
    // item é a média; o envio recalcula com as mesmas regras do Desktop).
    for G := 0 to High(Result) do
      if Result[G].Pricing = 'average' then
        for O := 0 to High(Result[G].Options) do
          for Item in Menu do
            if (Item.ProductId = Result[G].Options[O].ProductId) and Item.HasPrice then
            begin
              Result[G].Options[O].HasPrice := True;
              Result[G].Options[O].PriceCents := Item.AmountCents;
              Break;
            end;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
