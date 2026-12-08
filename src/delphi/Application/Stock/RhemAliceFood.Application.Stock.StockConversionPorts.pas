unit RhemAliceFood.Application.Stock.StockConversionPorts;

// Porta de persistência e base dos casos de uso de conversão de unidade.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Stock.StockConversion;

type
  IStockConversionRepository = interface
    ['{FDC165AB-CCE5-566C-8C78-D667A58FC505}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AStockConversion: TStockConversion): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TStockConversion>;
    procedure Insert(const AStockConversion: TStockConversion);
    // False quando a versão esperada não é a atual.
    function Update(const AStockConversion: TStockConversion; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  TStockConversionUseCase = class(TScopedUseCase<IStockConversionRepository>)
  protected
    // AIsNew: toda referência informada precisa estar ativa.
    procedure CheckReferences(const AStockConversion, APrevious: TStockConversion; const AIsNew: Boolean);
  end;

  TStockConversionUseCaseClass = class of TStockConversionUseCase;

implementation

procedure TStockConversionUseCase.CheckReferences(const AStockConversion, APrevious: TStockConversion; const AIsNew: Boolean);
begin
  if AStockConversion.ProductId <> '' then
    CheckTarget(FRepository.ReferenceState('product_id', AStockConversion.CompanyId, AStockConversion.EstablishmentId,
      AStockConversion.ProductId), 'product_id', AIsNew or (AStockConversion.ProductId <> APrevious.ProductId));
  if AStockConversion.UnitId <> '' then
    CheckTarget(FRepository.ReferenceState('unit_id', AStockConversion.CompanyId, AStockConversion.EstablishmentId,
      AStockConversion.UnitId), 'unit_id', AIsNew or (AStockConversion.UnitId <> APrevious.UnitId));
end;

end.
