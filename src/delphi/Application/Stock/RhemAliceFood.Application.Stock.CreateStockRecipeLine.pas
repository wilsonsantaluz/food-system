unit RhemAliceFood.Application.Stock.CreateStockRecipeLine;

// Caso de uso: inclusão de insumo da ficha.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockRecipeLine,
  RhemAliceFood.Application.Stock.StockRecipeLinePorts;

type
  TCreateStockRecipeLine = class(TStockRecipeLineUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AInput: TStockRecipeLine;
      const ARequestId, AOrigin: string): TStockRecipeLine;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateStockRecipeLine.Execute(const AToken, AEstablishmentId: string; const AInput: TStockRecipeLine;
      const ARequestId, AOrigin: string): TStockRecipeLine;
var
  Input, Saved: TStockRecipeLine;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'stock.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateStockRecipeLine(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.EstablishmentId := AContext.Scope.EstablishmentId;
      Input.Version := 1;
      CheckReferences(Input, Default(TStockRecipeLine), True);
      FRepository.Insert(Input);
      Audit('stock-recipe-lines.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
