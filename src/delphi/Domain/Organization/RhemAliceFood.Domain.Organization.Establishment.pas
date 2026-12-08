unit RhemAliceFood.Domain.Organization.Establishment;

// Estabelecimento (filial): pertence a uma empresa; CNPJ opcional, único na instalação
// (BR-3-01/02). Entidade mapeada pelo Trysil; pertence ao contexto da requisição.

interface

uses
  Trysil.Types, Trysil.Attributes;

type
  [TTable('establishments')]
  [TSequence('seq_establishments')]
  TEstablishment = class
  strict private
    // Chave técnica do ORM (coluna rowid + gerador seq_<tabela>). A chave de negócio é Id (UUID).
    [TPrimaryKey]
    [TColumn('rowid')]
    FRowId: TTPrimaryKey;

    [TColumn('id')]
    FId: String;

    [TColumn('company_id')]
    FCompanyId: String;

    [TColumn('name')]
    FName: String;

    // NULL quando ausente: o índice único de CNPJ ignora nulos.
    [TColumn('cnpj')]
    FCnpj: TTNullable<String>;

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
    function GetCnpj: String;
    procedure SetCnpj(const AText: string);
  public
    procedure Define(const ACompanyId, AName, ACnpj: string);
    procedure Change(const AName, ACnpj: string; const AActive: Boolean; const AExpectedVersion: Integer);
    procedure Validate;
    procedure Stamp(const ACreatedAt, AUpdatedAt: string);

    property Id: String read FId;
    property CompanyId: String read FCompanyId;
    property Name: String read FName;
    // '' quando não informado.
    property Cnpj: String read GetCnpj;
    property Active: Boolean read GetActive;
    property Version: TTVersion read FVersion;
    property CreatedAt: String read FCreatedAt;
    property UpdatedAt: String read FUpdatedAt;
  end;

implementation

uses
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.ValueObjects.EntityId,
  RhemAliceFood.Domain.ValueObjects.DisplayName, RhemAliceFood.Domain.ValueObjects.Cnpj;

function TEstablishment.GetActive: Boolean;
begin
  Result := FActive = 1;
end;

function TEstablishment.GetCnpj: String;
begin
  Result := FCnpj.GetValueOrDefault('');
end;

procedure TEstablishment.SetCnpj(const AText: string);
var
  Value: string;
begin
  Value := TCnpj.Optional(AText).Value;
  if Value = '' then
    FCnpj := Default(TTNullable<String>)
  else
    FCnpj := TTNullable<String>.Create(Value);
end;

procedure TEstablishment.Define(const ACompanyId, AName, ACnpj: string);
begin
  FId := TEntityId.New;
  FCompanyId := TEntityId.Normalize(ACompanyId);
  FName := TDisplayName.Clean(AName);
  SetCnpj(ACnpj);
  FActive := 1;
end;

procedure TEstablishment.Change(const AName, ACnpj: string; const AActive: Boolean;
  const AExpectedVersion: Integer);
begin
  if AExpectedVersion <> FVersion then
    raise EVersionConflict.Create('version_conflict');
  if FVersion = High(Integer) then
    raise EVersionConflict.Create('version_limit');
  FName := TDisplayName.Clean(AName);
  SetCnpj(ACnpj);
  FActive := Ord(AActive);
end;

procedure TEstablishment.Validate;
begin
  FId := TEntityId.Normalize(FId);
  FCompanyId := TEntityId.Normalize(FCompanyId);
  FName := TDisplayName.Clean(FName);
  SetCnpj(GetCnpj);
  if FVersion < 1 then
    raise EDomainValidation.Create('invalid_version');
end;

procedure TEstablishment.Stamp(const ACreatedAt, AUpdatedAt: string);
begin
  FCreatedAt := ACreatedAt;
  FUpdatedAt := AUpdatedAt;
end;

end.
