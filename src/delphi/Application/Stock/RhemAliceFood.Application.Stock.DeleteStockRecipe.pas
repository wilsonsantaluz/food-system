unit RhemAliceFood.Application.Stock.DeleteStockRecipe;

// Caso de uso: exclusão definitiva de ficha técnica.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockRecipe,
  RhemAliceFood.Application.Stock.StockRecipePorts;

type
  TDeleteStockRecipe = class(TStockRecipeUseCase)
  public
    procedure Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

procedure TDeleteStockRecipe.Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
begin
  RunEstablishment(AToken, AEstablishmentId, 'stock.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Current: TStockRecipe;
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Current) then
        raise ERecordNotFound.Create('not_found');
      if (AExpectedVersion > 0) and (AExpectedVersion <> Current.Version) then
        raise ERecordConflict.Create('version_conflict');
      if not FRepository.Delete(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Current.Id) then
        raise ERecordNotFound.Create('not_found');
      Audit('stock-recipes.delete', Current.Id, AContext);
    end);
end;

end.
