unit RhemAliceFood.Application.Roles.ListRoles;

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Roles.Types,
  RhemAliceFood.Application.Roles.UseCase;

type
  TListRoles = class(TRoleUseCase)
  public
    function Execute(const AToken, ACompanyId, ARequestId, AOrigin: string): TArray<TRoleView>;
  end;

implementation

uses
  RhemAliceFood.Application.Roles.Ports;

function TListRoles.Execute(const AToken, ACompanyId, ARequestId, AOrigin: string): TArray<TRoleView>;
var
  Items: TArray<TRoleView>;
begin
  Run(AToken, 'roles.read', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if ACompanyId <> '' then
        RecordId(ACompanyId);
      Items := FRepository.ListRoles(LowerCase(ACompanyId));
    end);
  Result := Items;
end;

end.
