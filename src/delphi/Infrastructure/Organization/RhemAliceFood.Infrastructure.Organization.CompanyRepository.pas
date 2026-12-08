unit RhemAliceFood.Infrastructure.Organization.CompanyRepository;

interface

uses
  Trysil.Types, Trysil.Attributes,
  RhemAliceFood.Domain.Organization.Company,
  RhemAliceFood.Domain.Organization.CompanyRepository,
  RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  // Linha mapeada pelo Trysil. rowid é a chave técnica do ORM (gerador seq_<tabela>).
  [TTable('companies')]
  [TSequence('seq_companies')]
  TCompanyRow = class
  public
    [TPrimaryKey]
    [TColumn('rowid')]
    RowId: TTPrimaryKey;
    [TColumn('id')]
    Id: String;
    [TColumn('economic_group_id')]
    EconomicGroupId: String;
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

  TCompanyRepository = class(TRepository<TCompanyRow, TCompany>, ICompanyRepository)
  strict protected
    function ParentColumn: string; override;
    procedure Load(const ARow: TCompanyRow; const AEntity: TCompany); override;
    procedure Store(const AEntity: TCompany; const ARow: TCompanyRow); override;
    procedure Stamp(const AEntity: TCompany; const AAt: string; const ACreating: Boolean); override;
  end;

implementation

function TCompanyRepository.ParentColumn: string;
begin
  Result := 'economic_group_id';
end;

procedure TCompanyRepository.Load(const ARow: TCompanyRow; const AEntity: TCompany);
begin
  AEntity.Restore(ARow.Id,
    ARow.EconomicGroupId,
    ARow.Name,
    ARow.Active = 1,
    ARow.CreatedAt,
    ARow.UpdatedAt,
    ARow.Version);
  AEntity.Validate;
end;

procedure TCompanyRepository.Store(const AEntity: TCompany; const ARow: TCompanyRow);
begin
  ARow.Id := AEntity.Id;
  ARow.EconomicGroupId := AEntity.EconomicGroupId;
  ARow.Name := AEntity.Name;
  ARow.CreatedAt := AEntity.CreatedAt;
  ARow.UpdatedAt := AEntity.UpdatedAt;
  ARow.Version := AEntity.Version;
  ARow.Active := Ord(AEntity.Active);
end;

procedure TCompanyRepository.Stamp(const AEntity: TCompany; const AAt: string; const ACreating: Boolean);
begin
  if ACreating then
    AEntity.Stamp(AAt, AAt)
  else
    AEntity.Stamp(AEntity.CreatedAt, AAt);
end;

end.
