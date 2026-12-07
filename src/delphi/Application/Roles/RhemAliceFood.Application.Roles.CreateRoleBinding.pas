unit RhemAliceFood.Application.Roles.CreateRoleBinding;

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Roles.Types,
  RhemAliceFood.Application.Roles.UseCase;

type
  TCreateRoleBinding = class(TRoleUseCase)
  public
    function Execute(const AToken, AUserId, ARoleId, AEstablishmentId, ARequestId, AOrigin: string): TBindingView;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Application.Roles.Ports;

function TCreateRoleBinding.Execute(const AToken, AUserId, ARoleId, AEstablishmentId, ARequestId,
  AOrigin: string): TBindingView;
var
  Created: TBindingView;
begin
  Run(AToken, 'users.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Role: TRoleView;
      Binding: TBindingView;
      UserId, CompanyId: string;
    begin
      UserId := RecordId(AUserId);
      if not FRepository.UserExists(UserId) then
        raise ESecurityValidation.Create('invalid_user');
      if not FRepository.FindRole(LowerCase(ARoleId), Role) then
        raise ESecurityValidation.Create('invalid_role');
      if not Role.Active then
        raise ESecurityValidation.Create('inactive_role');
      Binding := Default(TBindingView);
      Binding.Id := NewId;
      Binding.UserId := UserId;
      Binding.RoleId := Role.Id;
      Binding.ScopeKind := Role.ScopeKind;
      Binding.CompanyId := Role.CompanyId;
      // O escopo do vínculo deriva do perfil; filial precisa pertencer à empresa do perfil.
      if Role.ScopeKind = 'establishment' then
      begin
        if not FRepository.EstablishmentCompany(LowerCase(AEstablishmentId), CompanyId) or
          (CompanyId <> Role.CompanyId) then
          raise ESecurityValidation.Create('invalid_establishment');
        Binding.EstablishmentId := LowerCase(AEstablishmentId);
      end
      else if AEstablishmentId <> '' then
        raise ESecurityValidation.Create('establishment_not_allowed_for_role');
      FRepository.InsertBinding(Binding);
      FRepository.Audit('users.binding_create', Binding.Id, AContext);
      if not FRepository.FindBinding(Binding.Id, Created) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Created;
end;

end.
