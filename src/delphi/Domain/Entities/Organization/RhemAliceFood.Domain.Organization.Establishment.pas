unit RhemAliceFood.Domain.Organization.Establishment;

// Estabelecimento (filial): pertence a uma empresa; CNPJ opcional, único na instalação
// (BR-3-01/02). Pertence ao contexto da requisição.

interface

type
  TEstablishment = class
  strict private
    FId: String;
    FCompanyId: String;
    FName: String;
    FCnpj: String;
    FActive: Integer;
    FCreatedAt: String;
    FUpdatedAt: String;
    FVersion: Integer;

    function GetActive: Boolean;
    function GetCnpj: String;
    procedure SetCnpj(const AText: string);
  public
    procedure Define(const ACompanyId, AName, ACnpj: string);
    procedure Change(const AName, ACnpj: string; const AActive: Boolean; const AExpectedVersion: Integer);
    procedure Validate;
    // Reconstrói a entidade a partir do que está gravado; chame Validate em seguida.
    procedure Restore(const AId, AParentId, AName, ACnpj: string; const AActive: Boolean;
      const ACreatedAt, AUpdatedAt: string; const AVersion: Integer);
    procedure Stamp(const ACreatedAt, AUpdatedAt: string);

    property Id: String read FId;
    property CompanyId: String read FCompanyId;
    property Name: String read FName;
    // '' quando não informado.
    property Cnpj: String read GetCnpj;
    property Active: Boolean read GetActive;
    property Version: Integer read FVersion;
    property CreatedAt: String read FCreatedAt;
    property UpdatedAt: String read FUpdatedAt;
  end;

implementation

uses
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.EntityId,
  RhemAliceFood.Domain.Core.DisplayName, RhemAliceFood.Domain.Core.Cnpj;

function TEstablishment.GetActive: Boolean;
begin
  Result := FActive = 1;
end;

function TEstablishment.GetCnpj: String;
begin
  Result := FCnpj;
end;

procedure TEstablishment.SetCnpj(const AText: string);
begin
  FCnpj := TCnpj.Optional(AText).Value;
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

procedure TEstablishment.Restore(const AId, AParentId, AName, ACnpj: string; const AActive: Boolean;
  const ACreatedAt, AUpdatedAt: string; const AVersion: Integer);
begin
  FId := AId;
  FCompanyId := AParentId;
  FName := AName;
  FCnpj := ACnpj;
  FActive := Ord(AActive);
  FCreatedAt := ACreatedAt;
  FUpdatedAt := AUpdatedAt;
  FVersion := AVersion;
end;

end.
