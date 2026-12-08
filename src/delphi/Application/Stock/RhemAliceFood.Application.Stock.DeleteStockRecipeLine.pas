unit RhemAliceFood.Application.Stock.DeleteStockRecipeLine;

// Caso de uso: exclusão definitiva de insumo da ficha.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockRecipeLine,
  RhemAliceFood.Application.Stock.StockRecipeLinePorts;

type
  TDeleteStockRecipeLine = class(TStockRecipeLineUseCase)
  public
    procedure Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

procedure TDeleteStockRecipeLine.Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
begin
  RunEstablishment(AToken, AEstablishmentId, 'stock.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Current: TStockRecipeLine;
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Current) then
        raise ERecordNotFound.Create('not_found');
      if (AExpectedVersion > 0) and (AExpectedVersion <> Current.Version) then
        raise ERecordConflict.Create('version_conflict');
      if not FRepository.Delete(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Current.Id) then
        raise ERecordNotFound.Create('not_found');
      Audit('stock-recipe-lines.delete', Current.Id, AContext);
    end);
end;

end.
