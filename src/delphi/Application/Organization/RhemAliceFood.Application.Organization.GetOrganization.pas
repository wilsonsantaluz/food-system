unit RhemAliceFood.Application.Organization.GetOrganization;

interface

uses
  RhemAliceFood.Application.Organization.Types,
  RhemAliceFood.Application.Organization.UseCase;

type
  TGetOrganization = class(TOrganizationUseCase)
  public
    function Execute(const AToken: string; const AKind: TOrganizationKind;
      const AId, ARequestId, AOrigin: string): TOrganizationView;
  end;

implementation

uses
  RhemAliceFood.Application.Organization.Ports,
  RhemAliceFood.Domain.ValueObjects.EntityId;

function TGetOrganization.Execute(const AToken: string; const AKind: TOrganizationKind;
  const AId, ARequestId, AOrigin: string): TOrganizationView;
var
  View: TOrganizationView;
begin
  Run(AToken, AKind, False, ARequestId, AOrigin,
    procedure(AAccess: TOrganizationAccess)
    begin
      if not FindView(AKind, TEntityId.Normalize(AId), View) then
        raise EOrganizationNotFound.Create('not_found');
    end);
  Result := View;
end;

end.
