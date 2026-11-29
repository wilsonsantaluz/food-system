unit RhemAliceFood.Domain;

interface

uses
  System.SysUtils;

type
  TCompany = record
    Id: TGUID;
    Name: string;

    class function New(const AName: string): TCompany; static;
  end;

implementation

class function TCompany.New(const AName: string): TCompany;
begin
  Result.Id := TGUID.NewGuid;
  Result.Name := AName;
end;

end.
