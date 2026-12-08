unit RhemAliceFood.Domain.Organization.Company;

// Empresa: pertence a um grupo econômico, que não pode ser trocado depois (BR-3-06).
// Pertence ao contexto da requisição: nunca liberar manualmente.

interface

type
  TCompany = class
  strict private
    FId: String;
    FEconomicGroupId: String;
    FName: String;
    FActive: Integer;
    FCreatedAt: String;
    FUpdatedAt: String;
    FVersion: Integer;

    function GetActive: Boolean;
  public
    procedure Define(const AEconomicGroupId, AName: string);
    procedure Change(const AName: string; const AActive: Boolean; const AExpectedVersion: Integer);
    procedure Validate;
    // Reconstrói a entidade a partir do que está gravado; chame Validate em seguida.
    procedure Restore(const AId, AParentId, AName: string; const AActive: Boolean;
      const ACreatedAt, AUpdatedAt: string; const AVersion: Integer);
    procedure Stamp(const ACreatedAt, AUpdatedAt: string);

    property Id: String read FId;
    property EconomicGroupId: String read FEconomicGroupId;
    property Name: String read FName;
    property Active: Boolean read GetActive;
    property Version: Integer read FVersion;
    property CreatedAt: String read FCreatedAt;
    property UpdatedAt: String read FUpdatedAt;
  end;

implementation

uses
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.EntityId,
  RhemAliceFood.Domain.Core.DisplayName;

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

procedure TCompany.Restore(const AId, AParentId, AName: string; const AActive: Boolean;
  const ACreatedAt, AUpdatedAt: string; const AVersion: Integer);
begin
  FId := AId;
  FEconomicGroupId := AParentId;
  FName := AName;
  FActive := Ord(AActive);
  FCreatedAt := ACreatedAt;
  FUpdatedAt := AUpdatedAt;
  FVersion := AVersion;
end;

end.
