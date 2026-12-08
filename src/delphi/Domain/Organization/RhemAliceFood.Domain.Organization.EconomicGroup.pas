unit RhemAliceFood.Domain.Organization.EconomicGroup;

// Grupo econômico: raiz da hierarquia grupo → empresa → estabelecimento (BR-3-01).
// Entidade mapeada pelo Trysil (como uma entidade do Entity Framework); regras ficam aqui.
// Pertence ao contexto da requisição (TAppDbContext): nunca liberar manualmente.

interface

uses
  Trysil.Types, Trysil.Attributes;

type
  [TTable('economic_groups')]
  [TSequence('seq_economic_groups')]
  TEconomicGroup = class
  strict private
    // Chave técnica do ORM (coluna rowid + gerador seq_<tabela>). A chave de negócio é Id (UUID).
    [TPrimaryKey]
    [TColumn('rowid')]
    FRowId: TTPrimaryKey;

    [TColumn('id')]
    FId: String;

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
    // Novo grupo ativo, com UUID gerado.
    procedure Define(const AName: string);
    // Alteração com a versão esperada pelo cliente (If-Match).
    procedure Change(const AName: string; const AActive: Boolean; const AExpectedVersion: Integer);
    // Reconstituição: rejeita dado inválido gravado fora da aplicação.
    procedure Validate;
    // Instantes UTC definidos pela persistência.
    procedure Stamp(const ACreatedAt, AUpdatedAt: string);

    property Id: String read FId;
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

function TEconomicGroup.GetActive: Boolean;
begin
  Result := FActive = 1;
end;

procedure TEconomicGroup.Define(const AName: string);
begin
  FId := TEntityId.New;
  FName := TDisplayName.Clean(AName);
  FActive := 1;
end;

procedure TEconomicGroup.Change(const AName: string; const AActive: Boolean;
  const AExpectedVersion: Integer);
begin
  if AExpectedVersion <> FVersion then
    raise EVersionConflict.Create('version_conflict');
  if FVersion = High(Integer) then
    raise EVersionConflict.Create('version_limit');
  FName := TDisplayName.Clean(AName);
  FActive := Ord(AActive);
end;

procedure TEconomicGroup.Validate;
begin
  FId := TEntityId.Normalize(FId);
  FName := TDisplayName.Clean(FName);
  if FVersion < 1 then
    raise EDomainValidation.Create('invalid_version');
end;

procedure TEconomicGroup.Stamp(const ACreatedAt, AUpdatedAt: string);
begin
  FCreatedAt := ACreatedAt;
  FUpdatedAt := AUpdatedAt;
end;

end.
