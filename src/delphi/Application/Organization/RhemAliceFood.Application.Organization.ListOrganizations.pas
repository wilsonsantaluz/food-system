unit RhemAliceFood.Application.Organization.ListOrganizations;

interface

uses
  RhemAliceFood.Application.Organization.Types,
  RhemAliceFood.Application.Organization.UseCase;

type
  TListOrganizations = class(TOrganizationUseCase)
  public
    function Execute(const AToken: string; const AKind: TOrganizationKind;
      const AFilter: TOrganizationFilter; const ARequestId, AOrigin: string): TOrganizationPage;
  end;

implementation

uses
  RhemAliceFood.Application.Organization.Ports,
  RhemAliceFood.Application.Organization.Views,
  RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.ValueObjects.EntityId,
  RhemAliceFood.Domain.Interfaces.Common,
  RhemAliceFood.Domain.Organization.EconomicGroup,
  RhemAliceFood.Domain.Organization.Company,
  RhemAliceFood.Domain.Organization.Establishment;

function TListOrganizations.Execute(const AToken: string; const AKind: TOrganizationKind;
  const AFilter: TOrganizationFilter; const ARequestId, AOrigin: string): TOrganizationPage;
var
  Page: TOrganizationPage;
begin
  Run(AToken, AKind, False, ARequestId, AOrigin,
    procedure(AAccess: TOrganizationAccess)
    var
      Query: TListQuery;
      Groups: TListResult<TEconomicGroup>;
      Companies: TListResult<TCompany>;
      Establishments: TListResult<TEstablishment>;
      I: Integer;
    begin
      if (AFilter.Page < 1) or (AFilter.PageSize < 1) or (AFilter.PageSize > 100) or
        (AFilter.Active < -1) or (AFilter.Active > 1) or (Length(AFilter.Query) > 120) then
        raise EDomainValidation.Create('invalid_filter');
      Query.Page := AFilter.Page;
      Query.PageSize := AFilter.PageSize;
      Query.Active := AFilter.Active;
      Query.Search := AFilter.Query;
      Query.ParentId := '';
      if AFilter.ParentId <> '' then
        Query.ParentId := TEntityId.Normalize(AFilter.ParentId);
      if (AKind = okEconomicGroup) and (Query.ParentId <> '') then
        raise EDomainValidation.Create('group_has_no_parent');

      Page.Page := AFilter.Page;
      Page.PageSize := AFilter.PageSize;
      case AKind of
        okEconomicGroup:
          begin
            Groups := FGroups.List(Query);
            Page.Total := Groups.Total;
            SetLength(Page.Items, Length(Groups.Items));
            for I := 0 to High(Groups.Items) do Page.Items[I] := GroupView(Groups.Items[I]);
          end;
        okCompany:
          begin
            Companies := FCompanies.List(Query);
            Page.Total := Companies.Total;
            SetLength(Page.Items, Length(Companies.Items));
            for I := 0 to High(Companies.Items) do Page.Items[I] := CompanyView(Companies.Items[I]);
          end;
        okEstablishment:
          begin
            Establishments := FEstablishments.List(Query);
            Page.Total := Establishments.Total;
            SetLength(Page.Items, Length(Establishments.Items));
            for I := 0 to High(Establishments.Items) do
              Page.Items[I] := EstablishmentView(Establishments.Items[I]);
          end;
      end;
    end);
  Result := Page;
end;

end.
