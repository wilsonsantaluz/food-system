unit RhemAliceFood.Application.Stock.UpdateStockRecipe;

// Caso de uso: alteração de ficha técnica com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockRecipe,
  RhemAliceFood.Application.Stock.StockRecipePorts;

type
  TUpdateStockRecipe = class(TStockRecipeUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AInput: TStockRecipe;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TStockRecipe;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateStockRecipe.Execute(const AToken, AEstablishmentId, AId: string; const AInput: TStockRecipe;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TStockRecipe;
var
  Input, Previous, Saved: TStockRecipe;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'stock.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateStockRecipe(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      Input.EstablishmentId := Previous.EstablishmentId;
      CheckReferences(Input, Previous, False);
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('stock-recipes.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
