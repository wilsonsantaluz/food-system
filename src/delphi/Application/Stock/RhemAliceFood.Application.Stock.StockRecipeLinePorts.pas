unit RhemAliceFood.Application.Stock.StockRecipeLinePorts;

// Porta de persistência e base dos casos de uso de insumo da ficha.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Stock.StockRecipeLine;

type
  IStockRecipeLineRepository = interface
    ['{E7EFA5A6-8B9A-50A6-9A4D-F2461078A3D3}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AStockRecipeLine: TStockRecipeLine): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TStockRecipeLine>;
    procedure Insert(const AStockRecipeLine: TStockRecipeLine);
    // False quando a versão esperada não é a atual.
    function Update(const AStockRecipeLine: TStockRecipeLine; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  TStockRecipeLineUseCase = class(TScopedUseCase<IStockRecipeLineRepository>)
  protected
    // AIsNew: toda referência informada precisa estar ativa.
    procedure CheckReferences(const AStockRecipeLine, APrevious: TStockRecipeLine; const AIsNew: Boolean);
  end;

  TStockRecipeLineUseCaseClass = class of TStockRecipeLineUseCase;

implementation

procedure TStockRecipeLineUseCase.CheckReferences(const AStockRecipeLine, APrevious: TStockRecipeLine; const AIsNew: Boolean);
begin
  if AStockRecipeLine.RecipeId <> '' then
    CheckTarget(FRepository.ReferenceState('recipe_id', AStockRecipeLine.CompanyId, AStockRecipeLine.EstablishmentId,
      AStockRecipeLine.RecipeId), 'recipe_id', AIsNew or (AStockRecipeLine.RecipeId <> APrevious.RecipeId));
  if AStockRecipeLine.ComponentProductId <> '' then
    CheckTarget(FRepository.ReferenceState('component_product_id', AStockRecipeLine.CompanyId, AStockRecipeLine.EstablishmentId,
      AStockRecipeLine.ComponentProductId), 'component_product_id', AIsNew or (AStockRecipeLine.ComponentProductId <> APrevious.ComponentProductId));
end;

end.
