unit RhemAliceFood.Application.Stock.CreateStockConversion;

// Caso de uso: inclusão de conversão de unidade.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockConversion,
  RhemAliceFood.Application.Stock.StockConversionPorts;

type
  TCreateStockConversion = class(TStockConversionUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AInput: TStockConversion;
      const ARequestId, AOrigin: string): TStockConversion;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateStockConversion.Execute(const AToken, AEstablishmentId: string; const AInput: TStockConversion;
      const ARequestId, AOrigin: string): TStockConversion;
var
  Input, Saved: TStockConversion;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'stock.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateStockConversion(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.EstablishmentId := AContext.Scope.EstablishmentId;
      Input.Version := 1;
      CheckReferences(Input, Default(TStockConversion), True);
      FRepository.Insert(Input);
      Audit('stock-conversions.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
