unit RhemAliceFood.Domain.Core.Entity;

// Base das entidades de cadastro no escopo da empresa: identidade (UUID), escopo, situação,
// versão (concorrência otimista) e instantes UTC definidos pela persistência.
// Toda entidade pertence ao contexto de persistência da requisição: nunca liberar manualmente.

interface

type
  TScopedEntity = class
  strict private
    FId, FCompanyId, FCreatedAt, FUpdatedAt: string;
    FActive: Boolean;
    FVersion: Integer;
  protected
    // Novo registro na empresa, com UUID gerado.
    procedure Identify(const ACompanyId: string; const AActive: Boolean);
    // Alteração: confere a versão esperada (If-Match) e aplica a situação.
    procedure Revise(const AActive: Boolean; const AExpectedVersion: Integer);
  public
    // Reconstituição do que está gravado (somente a persistência chama).
    procedure RestoreState(const AId, ACompanyId: string; const AActive: Boolean; const AVersion: Integer;
      const ACreatedAt, AUpdatedAt: string);
    procedure Stamp(const ACreatedAt, AUpdatedAt: string);
    // EVersionConflict quando a versão esperada não é a atual; 0 dispensa a conferência
    // quando AOptional (exclusão sem If-Match).
    procedure CheckVersion(const AExpected: Integer; const AOptional: Boolean = False);

    property Id: string read FId;
    property CompanyId: string read FCompanyId;
    property Active: Boolean read FActive;
    property Version: Integer read FVersion;
    property CreatedAt: string read FCreatedAt;
    property UpdatedAt: string read FUpdatedAt;
  end;

implementation

uses
  RhemAliceFood.Domain.Core.EntityId, RhemAliceFood.Domain.Core.Exceptions;

procedure TScopedEntity.Identify(const ACompanyId: string; const AActive: Boolean);
begin
  FId := TEntityId.New;
  FCompanyId := ACompanyId;
  FActive := AActive;
  FVersion := 1;
end;

procedure TScopedEntity.Revise(const AActive: Boolean; const AExpectedVersion: Integer);
begin
  CheckVersion(AExpectedVersion);
  FActive := AActive;
end;

procedure TScopedEntity.RestoreState(const AId, ACompanyId: string; const AActive: Boolean;
  const AVersion: Integer; const ACreatedAt, AUpdatedAt: string);
begin
  FId := AId;
  FCompanyId := ACompanyId;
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

end.
