unit RhemAliceFood.Domain.Organization.Company;

// Empresa: pertence a um grupo econômico, que não pode ser trocado depois (BR-3-06).
// Entidade mapeada pelo Trysil; pertence ao contexto da requisição: nunca liberar manualmente.

interface

uses
  Trysil.Types, Trysil.Attributes;

type
  [TTable('companies')]
  [TSequence('seq_companies')]
  TCompany = class
  strict private
    // Chave técnica do ORM (coluna rowid + gerador seq_<tabela>). A chave de negócio é Id (UUID).
    [TPrimaryKey]
    [TColumn('rowid')]
    FRowId: TTPrimaryKey;

    [TColumn('id')]
    FId: String;

    [TColumn('economic_group_id')]
    FEconomicGroupId: String;

    [TColumn('name')]
    FName: String;

    [TColumn('active')]
    FActive: Integer;

    [TColumn('created_at')]
    FCreatedAt: String;

    [TColumn('updated_at')]
    FUpdatedAt: String;

    [TVersionColumn]
    [TColumn('version')]
    FVersion: TTVersion;

    function GetActive: Boolean;
  public
    procedure Define(const AEconomicGroupId, AName: string);
    procedure Change(const AName: string; const AActive: Boolean; const AExpectedVersion: Integer);
    procedure Validate;
    procedure Stamp(const ACreatedAt, AUpdatedAt: string);

    property Id: String read FId;
    property EconomicGroupId: String read FEconomicGroupId;
    property Name: String read FName;
    property Active: Boolean read GetActive;
    property Version: TTVersion read FVersion;
    property CreatedAt: String read FCreatedAt;
    property UpdatedAt: String read FUpdatedAt;
  end;

implementation

uses
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.ValueObjects.EntityId,
  RhemAliceFood.Domain.ValueObjects.DisplayName;

function TCompany.GetActive: Boolean;
begin
  Result := FActive = 1;
end;

procedure TCompany.Define(const AEconomicGroupId, AName: string);
begin
  FId := TEntityId.New;
  FEconomicGroupId := TEntityId.Normalize(AEconomicGroupId);
  FName := TDisplayName.Clean(AName);
  FActive := 1;
end;

procedure TCompany.Change(const AName: string; const AActive: Boolean; const AExpectedVersion: Integer);
begin
  if AExpectedVersion <> FVersion then
    raise EVersionConflict.Create('version_conflict');
  if FVersion = High(Integer) then
    raise EVersionConflict.Create('version_limit');
  FName := TDisplayName.Clean(AName);
  FActive := Ord(AActive);
end;

procedure TCompany.Validate;
begin
  FId := TEntityId.Normalize(FId);
  FEconomicGroupId := TEntityId.Normalize(FEconomicGroupId);
  FName := TDisplayName.Clean(FName);
  if FVersion < 1 then
    raise EDomainValidation.Create('invalid_version');
end;

procedure TCompany.Stamp(const ACreatedAt, AUpdatedAt: string);
begin
  FCreatedAt := ACreatedAt;
  FUpdatedAt := AUpdatedAt;
end;

end.
