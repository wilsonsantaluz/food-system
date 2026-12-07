unit RhemAliceFood.Application.Users.GetMyContexts;

// Qualquer usuário autenticado consulta os próprios contextos.

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Users.Ports,
  RhemAliceFood.Application.Users.Types,
  RhemAliceFood.Application.Users.UseCase;

type
  TGetMyContexts = class(TUserUseCase)
  public
    function Execute(const AToken, ARequestId, AOrigin: string): TUserContexts;
  end;

implementation

function TGetMyContexts.Execute(const AToken, ARequestId, AOrigin: string): TUserContexts;
var
  Identity: TSessionIdentity;
  Contexts: TUserContexts;
begin
  Identity := Authenticate(AToken, AOrigin, ARequestId);
  InTransaction(
    procedure
    begin
      Contexts := FRepository.Contexts(Identity.UserId);
    end);
  Result := Contexts;
  Result.UserId := Identity.UserId;
  Result.Login := Identity.Login;
  Result.DisplayName := Identity.DisplayName;
end;

end.
