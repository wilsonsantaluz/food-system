unit RhemAliceFood.Infrastructure.Organization.EconomicGroupRepository;

interface

uses
  Trysil.Types, Trysil.Attributes,
  RhemAliceFood.Domain.Organization.EconomicGroup,
  RhemAliceFood.Domain.Organization.EconomicGroupRepository,
  RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  // Linha mapeada pelo Trysil. rowid é a chave técnica do ORM (gerador seq_<tabela>).
  [TTable('economic_groups')]
  [TSequence('seq_economic_groups')]
  TEconomicGroupRow = class
  public
    [TPrimaryKey]
    [TColumn('rowid')]
    RowId: TTPrimaryKey;
    [TColumn('id')]
    Id: String;
    [TColumn('name')]
    Name: String;
    [TColumn('active')]
    Active: Integer;
    [TColumn('created_at')]
    CreatedAt: String;
    [TColumn('updated_at')]
    UpdatedAt: String;
    [TVersionColumn]
    [TColumn('version')]
    Version: TTVersion;
  end;

  TEconomicGroupRepository = class(TRepository<TEconomicGroupRow, TEconomicGroup>, IEconomicGroupRepository)
  strict protected
    procedure Load(const ARow: TEconomicGroupRow; const AEntity: TEconomicGroup); override;
    procedure Store(const AEntity: TEconomicGroup; const ARow: TEconomicGroupRow); override;
    procedure Stamp(const AEntity: TEconomicGroup; const AAt: string; const ACreating: Boolean); override;
  end;

implementation

procedure TEconomicGroupRepository.Load(const ARow: TEconomicGroupRow; const AEntity: TEconomicGroup);
begin
  AEntity.Restore(ARow.Id,
    ARow.Name,
    ARow.Active = 1,
    ARow.CreatedAt,
    ARow.UpdatedAt,
    ARow.Version);
  AEntity.Validate;
end;

procedure TEconomicGroupRepository.Store(const AEntity: TEconomicGroup; const ARow: TEconomicGroupRow);
begin
  ARow.Id := AEntity.Id;
  ARow.Name := AEntity.Name;
  ARow.CreatedAt := AEntity.CreatedAt;
  ARow.UpdatedAt := AEntity.UpdatedAt;
  ARow.Version := AEntity.Version;
  ARow.Active := Ord(AEntity.Active);
end;

procedure TEconomicGroupRepository.Stamp(const AEntity: TEconomicGroup; const AAt: string; const ACreating: Boolean);
begin
  if ACreating then
    AEntity.Stamp(AAt, AAt)
  else
    AEntity.Stamp(AEntity.CreatedAt, AAt);
end;

end.
