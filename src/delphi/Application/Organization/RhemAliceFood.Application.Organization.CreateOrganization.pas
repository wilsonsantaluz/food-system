unit RhemAliceFood.Application.Organization.CreateOrganization;

interface

uses
  RhemAliceFood.Application.Organization.Types,
  RhemAliceFood.Application.Organization.UseCase;

type
  TCreateOrganization = class(TOrganizationUseCase)
  public
    function Execute(const AToken: string; const AKind: TOrganizationKind;
      const AName, AParentId, ACnpj, ARequestId, AOrigin: string): TOrganizationView;
  end;

implementation

uses
  System.SysUtils,
  RhemAliceFood.Application.Organization.Ports,
  RhemAliceFood.Application.Organization.Views,
  RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Organization.EconomicGroup,
  RhemAliceFood.Domain.Organization.Company,
  RhemAliceFood.Domain.Organization.Establishment;

function TCreateOrganization.Execute(const AToken: string; const AKind: TOrganizationKind;
  const AName, AParentId, ACnpj, ARequestId, AOrigin: string): TOrganizationView;
var
  View: TOrganizationView;
begin
  Run(AToken, AKind, True, ARequestId, AOrigin,
    procedure(AAccess: TOrganizationAccess)
    var
      Group: TEconomicGroup;
      Company: TCompany;
      Establishment: TEstablishment;
    begin
      case AKind of
        okEconomicGroup:
          begin
            if Trim(AParentId) <> '' then raise EDomainValidation.Create('group_has_no_parent');
            Group := FGroups.New;
            Group.Define(AName);
            if Trim(ACnpj) <> '' then raise EDomainValidation.Create('cnpj_belongs_to_establishment');
            FGroups.Add(Group);
            View := GroupView(Group);
          end;
        okCompany:
          begin
            Company := FCompanies.New;
            Company.Define(AParentId, AName);
            if Trim(ACnpj) <> '' then raise EDomainValidation.Create('cnpj_belongs_to_establishment');
            FCompanies.Add(Company);
            View := CompanyView(Company);
          end;
        okEstablishment:
          begin
            Establishment := FEstablishments.New;
            Establishment.Define(AParentId, AName, ACnpj);
            FEstablishments.Add(Establishment);
            View := EstablishmentView(Establishment);
          end;
      end;
      AuditChange(View, 'create', AAccess);
    end);
  Result := View;
end;

end.
