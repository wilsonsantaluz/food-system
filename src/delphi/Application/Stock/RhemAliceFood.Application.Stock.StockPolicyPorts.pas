unit RhemAliceFood.Application.Stock.StockPolicyPorts;

// Porta de persistência e base dos casos de uso de política de estoque.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Stock.StockPolicy;

type
  IStockPolicyRepository = interface
    ['{244FBE10-E2AD-55A7-8838-7831956D9992}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AStockPolicy: TStockPolicy): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TStockPolicy>;
    procedure Insert(const AStockPolicy: TStockPolicy);
    // False quando a versão esperada não é a atual.
    function Update(const AStockPolicy: TStockPolicy; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  TStockPolicyUseCase = class(TScopedUseCase<IStockPolicyRepository>)
  protected
    // AIsNew: toda referência informada precisa estar ativa.
    procedure CheckReferences(const AStockPolicy, APrevious: TStockPolicy; const AIsNew: Boolean);
  end;

  TStockPolicyUseCaseClass = class of TStockPolicyUseCase;

implementation

procedure TStockPolicyUseCase.CheckReferences(const AStockPolicy, APrevious: TStockPolicy; const AIsNew: Boolean);
begin
  if AStockPolicy.ProductId <> '' then
    CheckTarget(FRepository.ReferenceState('product_id', AStockPolicy.CompanyId, AStockPolicy.EstablishmentId,
      AStockPolicy.ProductId), 'product_id', AIsNew or (AStockPolicy.ProductId <> APrevious.ProductId));
  if AStockPolicy.BaseUnitId <> '' then
    CheckTarget(FRepository.ReferenceState('base_unit_id', AStockPolicy.CompanyId, AStockPolicy.EstablishmentId,
      AStockPolicy.BaseUnitId), 'base_unit_id', AIsNew or (AStockPolicy.BaseUnitId <> APrevious.BaseUnitId));
end;

end.
