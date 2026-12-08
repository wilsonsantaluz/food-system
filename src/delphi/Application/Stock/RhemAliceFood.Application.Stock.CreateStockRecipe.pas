unit RhemAliceFood.Application.Stock.CreateStockRecipe;

// Caso de uso: inclusão de ficha técnica.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockRecipe,
  RhemAliceFood.Application.Stock.StockRecipePorts;

type
  TCreateStockRecipe = class(TStockRecipeUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AInput: TStockRecipe;
      const ARequestId, AOrigin: string): TStockRecipe;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateStockRecipe.Execute(const AToken, AEstablishmentId: string; const AInput: TStockRecipe;
      const ARequestId, AOrigin: string): TStockRecipe;
var
  Input, Saved: TStockRecipe;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'stock.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateStockRecipe(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.EstablishmentId := AContext.Scope.EstablishmentId;
      Input.Version := 1;
      CheckReferences(Input, Default(TStockRecipe), True);
      FRepository.Insert(Input);
      Audit('stock-recipes.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
