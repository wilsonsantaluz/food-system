unit RhemAliceFood.Infrastructure.Organization.EstablishmentRepository;

interface

uses
  Trysil.Types, Trysil.Attributes,
  RhemAliceFood.Domain.Organization.Establishment,
  RhemAliceFood.Domain.Organization.EstablishmentRepository,
  RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  // Linha mapeada pelo Trysil. rowid é a chave técnica do ORM (gerador seq_<tabela>).
  [TTable('establishments')]
  [TSequence('seq_establishments')]
  TEstablishmentRow = class
  public
    [TPrimaryKey]
    [TColumn('rowid')]
    RowId: TTPrimaryKey;
    [TColumn('id')]
    Id: String;
    [TColumn('company_id')]
    CompanyId: String;
    [TColumn('name')]
    Name: String;
    // NULL quando ausente: o índice único de CNPJ ignora nulos.
    [TColumn('cnpj')]
    Cnpj: TTNullable<String>;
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

  TEstablishmentRepository = class(TRepository<TEstablishmentRow, TEstablishment>, IEstablishmentRepository)
  strict protected
    function ParentColumn: string; override;
    procedure Load(const ARow: TEstablishmentRow; const AEntity: TEstablishment); override;
    procedure Store(const AEntity: TEstablishment; const ARow: TEstablishmentRow); override;
    procedure Stamp(const AEntity: TEstablishment; const AAt: string; const ACreating: Boolean); override;
  end;

implementation

function TEstablishmentRepository.ParentColumn: string;
begin
  Result := 'company_id';
end;

procedure TEstablishmentRepository.Load(const ARow: TEstablishmentRow; const AEntity: TEstablishment);
begin
  AEntity.Restore(ARow.Id,
    ARow.CompanyId,
    ARow.Name,
    ARow.Cnpj.GetValueOrDefault(''),
    ARow.Active = 1,
    ARow.CreatedAt,
    ARow.UpdatedAt,
    ARow.Version);
  AEntity.Validate;
end;

procedure TEstablishmentRepository.Store(const AEntity: TEstablishment; const ARow: TEstablishmentRow);
begin
  ARow.Id := AEntity.Id;
  ARow.CompanyId := AEntity.CompanyId;
  ARow.Name := AEntity.Name;
  ARow.CreatedAt := AEntity.CreatedAt;
  ARow.UpdatedAt := AEntity.UpdatedAt;
  ARow.Version := AEntity.Version;
  ARow.Active := Ord(AEntity.Active);
  if AEntity.Cnpj = '' then
    ARow.Cnpj := Default(TTNullable<String>)
  else
    ARow.Cnpj := TTNullable<String>.Create(AEntity.Cnpj);
end;

procedure TEstablishmentRepository.Stamp(const AEntity: TEstablishment; const AAt: string; const ACreating: Boolean);
begin
  if ACreating then
    AEntity.Stamp(AAt, AAt)
  else
    AEntity.Stamp(AEntity.CreatedAt, AAt);
end;

end.
