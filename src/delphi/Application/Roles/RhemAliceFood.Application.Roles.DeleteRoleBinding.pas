unit RhemAliceFood.Application.Roles.DeleteRoleBinding;

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Roles.Types,
  RhemAliceFood.Application.Roles.UseCase;

type
  TDeleteRoleBinding = class(TRoleUseCase)
  public
    procedure Execute(const AToken, AId, ARequestId, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Application.Roles.Ports;

procedure TDeleteRoleBinding.Execute(const AToken, AId, ARequestId, AOrigin: string);
begin
  Run(AToken, 'users.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Binding: TBindingView;
    begin
      if not FRepository.FindBinding(RecordId(AId), Binding) then
        raise ERecordNotFound.Create('not_found');
      // Nunca remover o último vínculo ao perfil do administrador inicial.
      if (Binding.RoleId = FRepository.InitialRoleId) and (FRepository.CountInitialRoleBindings <= 1) then
        raise ESecurityValidation.Create('last_administrator_binding');
      FRepository.DeleteBinding(Binding.Id);
      FRepository.Audit('users.binding_delete', Binding.Id, AContext);
    end);
end;

end.
