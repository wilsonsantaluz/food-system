unit RhemAliceFood.Application.Organization.Views;

// Projeção das entidades de organização para a visão única da API.

interface

uses
  RhemAliceFood.Application.Organization.Types,
  RhemAliceFood.Domain.Organization.EconomicGroup,
  RhemAliceFood.Domain.Organization.Company,
  RhemAliceFood.Domain.Organization.Establishment;

function GroupView(const AGroup: TEconomicGroup): TOrganizationView;
function CompanyView(const ACompany: TCompany): TOrganizationView;
function EstablishmentView(const AEstablishment: TEstablishment): TOrganizationView;

implementation

function GroupView(const AGroup: TEconomicGroup): TOrganizationView;
begin
  Result := Default(TOrganizationView);
  Result.Kind := okEconomicGroup;
  Result.Id := AGroup.Id;
  Result.Name := AGroup.Name;
  Result.Active := AGroup.Active;
  Result.Version := AGroup.Version;
  Result.CreatedAt := AGroup.CreatedAt;
  Result.UpdatedAt := AGroup.UpdatedAt;
end;

function CompanyView(const ACompany: TCompany): TOrganizationView;
begin
  Result := Default(TOrganizationView);
  Result.Kind := okCompany;
  Result.Id := ACompany.Id;
  Result.ParentId := ACompany.EconomicGroupId;
  Result.Name := ACompany.Name;
  Result.Active := ACompany.Active;
  Result.Version := ACompany.Version;
  Result.CreatedAt := ACompany.CreatedAt;
  Result.UpdatedAt := ACompany.UpdatedAt;
end;

function EstablishmentView(const AEstablishment: TEstablishment): TOrganizationView;
begin
  Result := Default(TOrganizationView);
  Result.Kind := okEstablishment;
  Result.Id := AEstablishment.Id;
  Result.ParentId := AEstablishment.CompanyId;
  Result.Name := AEstablishment.Name;
  Result.Cnpj := AEstablishment.Cnpj;
  Result.Active := AEstablishment.Active;
  Result.Version := AEstablishment.Version;
  Result.CreatedAt := AEstablishment.CreatedAt;
  Result.UpdatedAt := AEstablishment.UpdatedAt;
end;

end.
