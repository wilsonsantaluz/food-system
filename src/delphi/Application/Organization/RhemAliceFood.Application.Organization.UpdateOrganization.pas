unit RhemAliceFood.Application.Organization.UpdateOrganization;

interface

uses
  RhemAliceFood.Application.Organization.Types,
  RhemAliceFood.Application.Organization.UseCase;

type
  TUpdateOrganization = class(TOrganizationUseCase)
  public
    function Execute(const AToken: string; const AKind: TOrganizationKind; const AId, AName, ACnpj: string;
      const AActive: Boolean; const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrganizationView;
  end;

implementation

uses
  System.SysUtils,
  RhemAliceFood.Application.Organization.Ports,
  RhemAliceFood.Application.Organization.Views,
  RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.ValueObjects.EntityId,
  RhemAliceFood.Domain.Organization.EconomicGroup,
  RhemAliceFood.Domain.Organization.Company,
  RhemAliceFood.Domain.Organization.Establishment;

function TUpdateOrganization.Execute(const AToken: string; const AKind: TOrganizationKind;
  const AId, AName, ACnpj: string; const AActive: Boolean; const AExpectedVersion: Integer;
  const ARequestId, AOrigin: string): TOrganizationView;
var
  View: TOrganizationView;
begin
  Run(AToken, AKind, True, ARequestId, AOrigin,
    procedure(AAccess: TOrganizationAccess)
    var
      Id: string;
      Group: TEconomicGroup;
      Company: TCompany;
      Establishment: TEstablishment;
    begin
      Id := TEntityId.Normalize(AId);
      case AKind of
        okEconomicGroup:
          begin
            Group := FGroups.FindById(Id);
            if not Assigned(Group) then raise EOrganizationNotFound.Create('not_found');
            Group.Change(AName, AActive, AExpectedVersion);
            if Trim(ACnpj) <> '' then raise EDomainValidation.Create('cnpj_belongs_to_establishment');
            FGroups.Update(Group);
            View := GroupView(Group);
          end;
        okCompany:
          begin
            Company := FCompanies.FindById(Id);
            if not Assigned(Company) then raise EOrganizationNotFound.Create('not_found');
            Company.Change(AName, AActive, AExpectedVersion);
            if Trim(ACnpj) <> '' then raise EDomainValidation.Create('cnpj_belongs_to_establishment');
            FCompanies.Update(Company);
            View := CompanyView(Company);
          end;
        okEstablishment:
          begin
            Establishment := FEstablishments.FindById(Id);
            if not Assigned(Establishment) then raise EOrganizationNotFound.Create('not_found');
            Establishment.Change(AName, ACnpj, AActive, AExpectedVersion);
            FEstablishments.Update(Establishment);
            View := EstablishmentView(Establishment);
          end;
      end;
      AuditChange(View, 'update', AAccess);
    end);
  Result := View;
end;

end.
