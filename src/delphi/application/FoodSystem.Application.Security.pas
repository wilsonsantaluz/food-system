unit FoodSystem.Application.Security;

interface

type
  IPasswordHasher = interface
    ['{0958A467-A799-4947-B144-21932A0417C4}']
    function HashPassword(const APassword: string): string;
    function VerifyPassword(const AHash, APassword: string): Boolean;
  end;

  ITokenGenerator = interface
    ['{C8DC1B04-8960-46B3-9537-7D3870C7E9D6}']
    function NewToken: string;
  end;

implementation
end.
