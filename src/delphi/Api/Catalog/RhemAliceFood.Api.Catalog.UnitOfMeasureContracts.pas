unit RhemAliceFood.Api.Catalog.UnitOfMeasureContracts;

// Formato de transporte de unidade de medida.

interface

uses
  System.JSON, RhemAliceFood.Domain.Catalog.UnitOfMeasure;

// ARequireActive: alteração (PUT).
function ParseUnitOfMeasure(const ABody: TJSONObject; const ARequireActive: Boolean): TUnitOfMeasure;
function UnitOfMeasureResponse(const AUnitOfMeasure: TUnitOfMeasure): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseUnitOfMeasure(const ABody: TJSONObject; const ARequireActive: Boolean): TUnitOfMeasure;
var
  Reader: TBodyReader;
begin
  Result := Default(TUnitOfMeasure);
  Reader := TBodyReader.Create(ABody, ['code', 'description']);
  Result.Active := Reader.Active(ARequireActive);
  Result.Code := Reader.Text('code', True);
  Result.Description := Reader.Text('description', True);
end;

function UnitOfMeasureResponse(const AUnitOfMeasure: TUnitOfMeasure): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AUnitOfMeasure.Id);
  Result.AddPair('company_id', AUnitOfMeasure.CompanyId);
  AddText(Result, 'code', AUnitOfMeasure.Code);
  AddText(Result, 'description', AUnitOfMeasure.Description);
  AddStamp(Result, AUnitOfMeasure.Active, AUnitOfMeasure.Version, AUnitOfMeasure.CreatedAt, AUnitOfMeasure.UpdatedAt);
end;

end.
