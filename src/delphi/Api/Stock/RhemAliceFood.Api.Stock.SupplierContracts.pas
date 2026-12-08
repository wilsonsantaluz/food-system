unit RhemAliceFood.Api.Stock.SupplierContracts;

// Formato de transporte de fornecedor.

interface

uses
  System.JSON, RhemAliceFood.Domain.Stock.Supplier;

// ARequireActive: alteração (PUT).
function ParseSupplier(const ABody: TJSONObject; const ARequireActive: Boolean): TSupplier;
function SupplierResponse(const ASupplier: TSupplier): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseSupplier(const ABody: TJSONObject; const ARequireActive: Boolean): TSupplier;
var
  Reader: TBodyReader;
begin
  Result := Default(TSupplier);
  Reader := TBodyReader.Create(ABody, ['name', 'document', 'email', 'phone', 'contact_name', 'notes']);
  Result.Active := Reader.Active(ARequireActive);
  Result.Name := Reader.Text('name', True);
  Result.Document := Reader.Text('document', False);
  Result.Email := Reader.Text('email', False);
  Result.Phone := Reader.Text('phone', False);
  Result.ContactName := Reader.Text('contact_name', False);
  Result.Notes := Reader.Text('notes', False);
end;

function SupplierResponse(const ASupplier: TSupplier): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ASupplier.Id);
  Result.AddPair('company_id', ASupplier.CompanyId);
  AddText(Result, 'name', ASupplier.Name);
  AddText(Result, 'document', ASupplier.Document);
  AddText(Result, 'email', ASupplier.Email);
  AddText(Result, 'phone', ASupplier.Phone);
  AddText(Result, 'contact_name', ASupplier.ContactName);
  AddText(Result, 'notes', ASupplier.Notes);
  AddStamp(Result, ASupplier.Active, ASupplier.Version, ASupplier.CreatedAt, ASupplier.UpdatedAt);
end;

end.
