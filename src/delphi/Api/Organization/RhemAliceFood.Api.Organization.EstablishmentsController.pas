unit RhemAliceFood.Api.Organization.EstablishmentsController;

// /v1/establishments[/{id}]; filtro e campo do pai: company_id; CNPJ opcional

interface

uses
  RhemAliceFood.Api.Organization.Controller, RhemAliceFood.Application.Organization.Types;

type
  TEstablishmentsController = class(TOrganizationController)
  protected
    function Kind: TOrganizationKind; override;
    function Resource: string; override;
    function ParentField: string; override;
  end;

implementation

function TEstablishmentsController.Kind: TOrganizationKind;
begin
  Result := okEstablishment;
end;

function TEstablishmentsController.Resource: string;
begin
  Result := 'establishments';
end;

function TEstablishmentsController.ParentField: string;
begin
  Result := 'company_id';
end;

end.
