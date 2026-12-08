unit RhemAliceFood.Application.Stock.StockRecipePorts;

// Porta de persistência e base dos casos de uso de ficha técnica.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Stock.StockRecipe;

type
  IStockRecipeRepository = interface
    ['{8600026E-DE2C-58CE-84F4-607803DE4165}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AStockRecipe: TStockRecipe): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TStockRecipe>;
    procedure Insert(const AStockRecipe: TStockRecipe);
    // False quando a versão esperada não é a atual.
    function Update(const AStockRecipe: TStockRecipe; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  TStockRecipeUseCase = class(TScopedUseCase<IStockRecipeRepository>)
  protected
    // AIsNew: toda referência informada precisa estar ativa.
    procedure CheckReferences(const AStockRecipe, APrevious: TStockRecipe; const AIsNew: Boolean);
  end;

  TStockRecipeUseCaseClass = class of TStockRecipeUseCase;

implementation

procedure TStockRecipeUseCase.CheckReferences(const AStockRecipe, APrevious: TStockRecipe; const AIsNew: Boolean);
begin
  if AStockRecipe.ProductId <> '' then
    CheckTarget(FRepository.ReferenceState('product_id', AStockRecipe.CompanyId, AStockRecipe.EstablishmentId,
      AStockRecipe.ProductId), 'product_id', AIsNew or (AStockRecipe.ProductId <> APrevious.ProductId));
end;

end.
