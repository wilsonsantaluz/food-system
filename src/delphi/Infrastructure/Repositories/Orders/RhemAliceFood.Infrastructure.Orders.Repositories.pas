unit RhemAliceFood.Infrastructure.Orders.Repositories;

// Cadastros de vendas no Trysil, pelo repositório genérico (migração 039). A comanda fica em
// Infrastructure.Orders.Repository (SQL próprio).

interface

uses
  Trysil.Types, Trysil.Attributes, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Orders.Entities,
  RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  [TTable('delivery_zones')]
  [TSequence('seq_delivery_zones')]
  TDeliveryZoneRow = class(TEstablishmentRow)
  public
    [TColumn('description')]
    Description: String;
    [TColumn('fee_cents')]
    FeeCents: Int64;
    [TColumn('estimated_minutes')]
    EstimatedMinutes: Integer;
  end;

  TDeliveryZoneRepository = class(TRecordRepository<TDeliveryZoneRow, TDeliveryZoneData, TDeliveryZone>,
    IScopedRepository<TDeliveryZone>)
  strict protected
    function ListSpec: TListSpec; override;
  end;

implementation

function TDeliveryZoneRepository.ListSpec: TListSpec;
begin
  Result := Default(TListSpec);
  Result.ScopeColumn := 'establishment_id';
  Result.SearchColumns := ['description'];
  Result.SortColumns := ['description', 'fee_cents', 'estimated_minutes'];
  Result.NumericColumns := ['fee_cents', 'estimated_minutes'];
  Result.DefaultOrder := 'description';
end;

end.
