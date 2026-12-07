unit RhemAliceFood.Desktop.Shell.Context;

// Contextos do usuário (empresas e estabelecimentos) e módulos que o perfil enxerga.

interface

uses
  System.SysUtils, System.JSON;

type
  TContextItem = record
    Id, Name: string;
  end;

  TMenuAccess = record
    Floor, Cash, Orders, Printing, Catalog, Menus, Customers, Organization, Users: Boolean;
  end;

function Companies(const AContexts: TJSONObject): TArray<TContextItem>;
function Establishments(const AContexts: TJSONObject; const ACompanyId: string): TArray<TContextItem>;
// Somente módulos permitidos ficam visíveis.
function MenuAccess(const AHas: TFunc<string, Boolean>): TMenuAccess;

implementation

uses
  System.Generics.Collections, RhemAliceFood.Desktop.Core.Api;

function Items(const AArray: TJSONValue): TArray<TContextItem>;
var
  Value: TJSONValue;
  Item: TContextItem;
begin
  Result := [];
  if not (AArray is TJSONArray) then
    Exit;
  for Value in TJSONArray(AArray) do
  begin
    Item.Id := JsonText(Value as TJSONObject, 'id');
    Item.Name := JsonText(Value as TJSONObject, 'name');
    Result := Result + [Item];
  end;
end;

function Companies(const AContexts: TJSONObject): TArray<TContextItem>;
begin
  if AContexts = nil then
    Exit(nil);
  Result := Items(AContexts.GetValue('companies'));
end;

function Establishments(const AContexts: TJSONObject; const ACompanyId: string): TArray<TContextItem>;
var
  Value: TJSONValue;
begin
  Result := [];
  if (AContexts = nil) or not (AContexts.GetValue('companies') is TJSONArray) then
    Exit;
  for Value in TJSONArray(AContexts.GetValue('companies')) do
    if JsonText(Value as TJSONObject, 'id') = ACompanyId then
      Exit(Items((Value as TJSONObject).GetValue('establishments')));
end;

function MenuAccess(const AHas: TFunc<string, Boolean>): TMenuAccess;
begin
  Result.Floor := AHas('floor.read');
  Result.Cash := AHas('cash.operate');
  Result.Orders := AHas('orders.read');
  Result.Printing := AHas('print_jobs.read') or AHas('production_sectors.read');
  Result.Catalog := AHas('catalog.read');
  Result.Menus := AHas('menus.read') or AHas('prices.read');
  Result.Customers := AHas('customers.read');
  Result.Organization := AHas('companies.read') or AHas('groups.read') or AHas('establishments.read');
  Result.Users := AHas('users.read') or AHas('roles.read');
end;

end.
