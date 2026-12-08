unit RhemAliceFood.Application.Stock.UpdateStockConversion;

// Caso de uso: alteração de conversão de unidade com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockConversion,
  RhemAliceFood.Application.Stock.StockConversionPorts;

type
  TUpdateStockConversion = class(TStockConversionUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AInput: TStockConversion;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TStockConversion;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateStockConversion.Execute(const AToken, AEstablishmentId, AId: string; const AInput: TStockConversion;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TStockConversion;
var
  Input, Previous, Saved: TStockConversion;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'stock.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateStockConversion(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      Input.EstablishmentId := Previous.EstablishmentId;
      CheckReferences(Input, Previous, False);
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('stock-conversions.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
