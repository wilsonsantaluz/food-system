unit RhemAliceFood.Infrastructure.Production.Repositories;

// Cadastros da produção no Trysil, pelo repositório genérico (migração 038). A fila do KDS e os
// eventos ficam em Infrastructure.Production.Repository (SQL próprio).

interface

uses
  Trysil.Types, Trysil.Attributes, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Production.Entities,
  RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  [TTable('production_sectors')]
  [TSequence('seq_production_sectors')]
  TProductionSectorRow = class(TEstablishmentRow)
  public
    [TColumn('name')]
    Name: String;
    [TColumn('printer_name')]
    PrinterName: TTNullable<String>;
    [TColumn('printer_host')]
    PrinterHost: TTNullable<String>;
    [TColumn('printer_port')]
    PrinterPort: Integer;
    [TColumn('paper_columns')]
    PaperColumns: Integer;
    [TColumn('attention_minutes')]
    AttentionMinutes: Integer;
    [TColumn('critical_minutes')]
    CriticalMinutes: Integer;
  end;

  [TTable('sector_categories')]
  [TSequence('seq_sector_categories')]
  TSectorCategoryRow = class(TEstablishmentRow)
  public
    [TColumn('category_id')]
    CategoryId: String;
    [TColumn('production_sector_id')]
    ProductionSectorId: String;
  end;

  TProductionSectorRepository = class(TRecordRepository<TProductionSectorRow, TProductionSectorData,
    TProductionSector>, IScopedRepository<TProductionSector>)
  strict protected
    function ListSpec: TListSpec; override;
  end;

  TSectorCategoryRepository = class(TRecordRepository<TSectorCategoryRow, TSectorCategoryData, TSectorCategory>,
    IScopedRepository<TSectorCategory>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

implementation

function TProductionSectorRepository.ListSpec: TListSpec;
begin
  Result := Default(TListSpec);
  Result.ScopeColumn := 'establishment_id';
  Result.SearchColumns := ['name'];
  Result.SortColumns := ['name', 'printer_name', 'printer_host', 'printer_port', 'paper_columns',
    'attention_minutes', 'critical_minutes'];
  Result.NumericColumns := ['printer_port', 'paper_columns', 'attention_minutes', 'critical_minutes'];
  Result.DefaultOrder := 'name';
end;

function TSectorCategoryRepository.ListSpec: TListSpec;
begin
  Result := Default(TListSpec);
  Result.ScopeColumn := 'establishment_id';
  Result.SortColumns := ['category_id', 'production_sector_id'];
  Result.FilterColumns := ['category_id', 'production_sector_id'];
  Result.DefaultOrder := 'production_sector_id, category_id';
end;

function TSectorCategoryRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('category_id', 'categories'),
    TTableReference.Create('production_sector_id', 'production_sectors', True)];
end;

end.
