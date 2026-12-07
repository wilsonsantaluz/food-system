unit RhemAliceFood.Api.Organization.CompaniesController;

// /v1/companies[/{id}]; filtro e campo do pai: economic_group_id

interface

uses
  RhemAliceFood.Api.Organization.Controller, RhemAliceFood.Application.Organization.Types;

type
  TCompaniesController = class(TOrganizationController)
  protected
    function Kind: TOrganizationKind; override;
    function Resource: string; override;
    function ParentField: string; override;
  end;

implementation

function TCompaniesController.Kind: TOrganizationKind;
begin
  Result := okCompany;
end;

function TCompaniesController.Resource: string;
begin
  Result := 'companies';
end;

function TCompaniesController.ParentField: string;
begin
  Result := 'economic_group_id';
end;

end.
