unit RhemAliceFood.Application.Users.Types;

interface

type
  TUserView = record
    Id, Login, DisplayName, Email: string;
    Active, HasPin: Boolean;
    Version: Integer;
  end;

  TUserPage = record
    Items: TArray<TUserView>;
    Page, PageSize: Integer;
    Total: Int64;
  end;

  TNamedRef = record
    Id, Name: string;
  end;

  TCompanyContext = record
    Id, Name: string;
    Establishments: TArray<TNamedRef>;
  end;

  TUserContexts = record
    UserId, Login, DisplayName: string;
    Installation: Boolean;
    Permissions: TArray<string>;
    Companies: TArray<TCompanyContext>;
  end;

implementation

end.
