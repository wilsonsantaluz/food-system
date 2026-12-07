unit RhemAliceFood.Api.Organization.EconomicGroupsController;

// /v1/economic-groups[/{id}]

interface

uses
  RhemAliceFood.Api.Organization.Controller, RhemAliceFood.Application.Organization.Types;

type
  TEconomicGroupsController = class(TOrganizationController)
  protected
    function Kind: TOrganizationKind; override;
    function Resource: string; override;
    function ParentField: string; override;
  end;

implementation

function TEconomicGroupsController.Kind: TOrganizationKind;
begin
  Result := okEconomicGroup;
end;

function TEconomicGroupsController.Resource: string;
begin
  Result := 'economic-groups';
end;

function TEconomicGroupsController.ParentField: string;
begin
  Result := '';
end;

end.
