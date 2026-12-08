unit RhemAliceFood.Api.Production.ProductionSectorContracts;

// Formato de transporte de setor de produção.

interface

uses
  System.JSON, RhemAliceFood.Domain.Production.ProductionSector;

// ARequireActive: alteração (PUT).
function ParseProductionSector(const ABody: TJSONObject; const ARequireActive: Boolean): TProductionSector;
function ProductionSectorResponse(const AProductionSector: TProductionSector): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseProductionSector(const ABody: TJSONObject; const ARequireActive: Boolean): TProductionSector;
var
  Reader: TBodyReader;
begin
  Result := Default(TProductionSector);
  Reader := TBodyReader.Create(ABody, ['name', 'printer_name', 'printer_host', 'printer_port', 'paper_columns',
    'attention_minutes', 'critical_minutes']);
  Result.Active := Reader.Active(ARequireActive);
  Result.Name := Reader.Text('name', True);
  Result.PrinterName := Reader.Text('printer_name', False);
  Result.PrinterHost := Reader.Text('printer_host', False);
  Result.PrinterPort := Reader.Number('printer_port', False, 0);
  Result.PaperColumns := Reader.Number('paper_columns', False, 48);
  Result.AttentionMinutes := Reader.Number('attention_minutes', False, 15);
  Result.CriticalMinutes := Reader.Number('critical_minutes', False, 25);
end;

function ProductionSectorResponse(const AProductionSector: TProductionSector): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AProductionSector.Id);
  Result.AddPair('company_id', AProductionSector.CompanyId);
  Result.AddPair('establishment_id', AProductionSector.EstablishmentId);
  AddText(Result, 'name', AProductionSector.Name);
  AddText(Result, 'printer_name', AProductionSector.PrinterName);
  AddText(Result, 'printer_host', AProductionSector.PrinterHost);
  AddNumber(Result, 'printer_port', AProductionSector.PrinterPort);
  AddNumber(Result, 'paper_columns', AProductionSector.PaperColumns);
  AddNumber(Result, 'attention_minutes', AProductionSector.AttentionMinutes);
  AddNumber(Result, 'critical_minutes', AProductionSector.CriticalMinutes);
  AddStamp(Result, AProductionSector.Active, AProductionSector.Version, AProductionSector.CreatedAt, AProductionSector.UpdatedAt);
end;

end.
