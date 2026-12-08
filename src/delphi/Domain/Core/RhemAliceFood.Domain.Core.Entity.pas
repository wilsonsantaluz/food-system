unit RhemAliceFood.Domain.Core.Entity;

// Base das entidades de cadastro no escopo da empresa (e, quando houver, da filial): identidade
// (UUID), escopo, situação, versão (concorrência otimista) e instantes UTC definidos pela
// persistência. Toda entidade pertence ao contexto de persistência da requisição: nunca liberar
// manualmente.

interface

type
  // Número opcional: zero = não informado (gravado e devolvido como nulo).
  TOptionalInt = type Integer;
  TOptionalInt64 = type Int64;
  // Situação que vale True quando não informada (ex.: item disponível por padrão).
  TFlagOn = type Boolean;

  TScopedEntity = class
  strict private
    FId, FCompanyId, FEstablishmentId, FCreatedAt, FUpdatedAt: string;
    FActive: Boolean;
    FVersion: Integer;
  protected
    // Novo registro no escopo, com UUID gerado. AEstablishmentId '' = cadastro da empresa.
    procedure Identify(const ACompanyId: string; const AActive: Boolean; const AEstablishmentId: string = '');
    // Alteração: confere a versão esperada (If-Match) e aplica a situação.
    procedure Revise(const AActive: Boolean; const AExpectedVersion: Integer);
  public
    // Reconstituição do que está gravado (somente a persistência chama).
    procedure RestoreState(const AId, ACompanyId: string; const AActive: Boolean; const AVersion: Integer;
      const ACreatedAt, AUpdatedAt: string; const AEstablishmentId: string = '');
    procedure Stamp(const ACreatedAt, AUpdatedAt: string);
    // EVersionConflict quando a versão esperada não é a atual; 0 dispensa a conferência
    // quando AOptional (exclusão sem If-Match).
    procedure CheckVersion(const AExpected: Integer; const AOptional: Boolean = False);

    property Id: string read FId;
    property CompanyId: string read FCompanyId;
    property EstablishmentId: string read FEstablishmentId;
    property Active: Boolean read FActive;
    property Version: Integer read FVersion;
    property CreatedAt: string read FCreatedAt;
    property UpdatedAt: string read FUpdatedAt;
  end;

  // Cadastro cujo conteúdo é um record de dados (TData) validado pelo domínio. A subclasse só
  // declara a validação (e regras próprias, quando houver).
  TRecordEntity<TData: record> = class(TScopedEntity)
  strict private
    FData: TData;
  strict protected
    // Normaliza o que chegou (ex.: instantes) antes da validação.
    procedure Prepare(var AData: TData); virtual;
    // EDomainValidation com o código do campo quando inválido.
    procedure Validate(const AData: TData); virtual;
  public
    procedure Define(const ACompanyId, AEstablishmentId: string; const AData: TData; const AActive: Boolean);
    procedure Change(const AData: TData; const AActive: Boolean; const AExpectedVersion: Integer);
    procedure Restore(const AData: TData);
    // Valor textual de um campo pelo nome em snake_case (referências a outros cadastros).
    function FieldText(const AName: string): string;
    property Data: TData read FData;
  end;

// Nome em snake_case de um campo (CreditLimitCents -> credit_limit_cents).
function SnakeCase(const AName: string): string;

implementation

uses
  System.SysUtils, System.Rtti, RhemAliceFood.Domain.Core.EntityId, RhemAliceFood.Domain.Core.Exceptions;

function SnakeCase(const AName: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(AName) do
  begin
    if (I > 1) and CharInSet(AName[I], ['A'..'Z']) then
      Result := Result + '_';
    Result := Result + LowerCase(AName[I]);
  end;
end;

procedure TScopedEntity.Identify(const ACompanyId: string; const AActive: Boolean; const AEstablishmentId: string);
begin
  FId := TEntityId.New;
  FCompanyId := ACompanyId;
  FEstablishmentId := AEstablishmentId;
  FActive := AActive;
  FVersion := 1;
end;

procedure TScopedEntity.Revise(const AActive: Boolean; const AExpectedVersion: Integer);
begin
  CheckVersion(AExpectedVersion);
  FActive := AActive;
end;

procedure TScopedEntity.RestoreState(const AId, ACompanyId: string; const AActive: Boolean;
  const AVersion: Integer; const ACreatedAt, AUpdatedAt, AEstablishmentId: string);
begin
  FId := AId;
  FCompanyId := ACompanyId;
  FEstablishmentId := AEstablishmentId;
  FActive := AActive;
  FVersion := AVersion;
  FCreatedAt := ACreatedAt;
  FUpdatedAt := AUpdatedAt;
end;

procedure TScopedEntity.Stamp(const ACreatedAt, AUpdatedAt: string);
begin
  FCreatedAt := ACreatedAt;
  FUpdatedAt := AUpdatedAt;
end;

procedure TScopedEntity.CheckVersion(const AExpected: Integer; const AOptional: Boolean);
begin
  if AOptional and (AExpected <= 0) then
    Exit;
  if AExpected <> FVersion then
    raise EVersionConflict.Create('version_conflict');
end;

{ TRecordEntity<TData> }

procedure TRecordEntity<TData>.Prepare(var AData: TData);
begin
end;

procedure TRecordEntity<TData>.Validate(const AData: TData);
begin
end;

procedure TRecordEntity<TData>.Define(const ACompanyId, AEstablishmentId: string; const AData: TData;
  const AActive: Boolean);
var
  Data: TData;
begin
  Data := AData;
  Prepare(Data);
  Validate(Data);
  Identify(ACompanyId, AActive, AEstablishmentId);
  FData := Data;
end;

procedure TRecordEntity<TData>.Change(const AData: TData; const AActive: Boolean; const AExpectedVersion: Integer);
var
  Data: TData;
begin
  CheckVersion(AExpectedVersion);
  Data := AData;
  Prepare(Data);
  Validate(Data);
  Revise(AActive, AExpectedVersion);
  FData := Data;
end;

procedure TRecordEntity<TData>.Restore(const AData: TData);
begin
  FData := AData;
end;

function TRecordEntity<TData>.FieldText(const AName: string): string;
var
  Context: TRttiContext;
  Field: TRttiField;
begin
  for Field in Context.GetType(TypeInfo(TData)).GetFields do
    if SnakeCase(Field.Name) = AName then
      Exit(Field.GetValue(@FData).ToString);
  raise EArgumentException.Create('unknown_field:' + AName);
end;

end.
