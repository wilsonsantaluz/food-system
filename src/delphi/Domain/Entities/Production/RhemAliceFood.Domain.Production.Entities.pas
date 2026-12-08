unit RhemAliceFood.Domain.Production.Entities;

// Cadastros da produção por filial: setores (impressora e tempos de alerta do KDS) e o destino
// de cada categoria do cardápio. Texto vazio = não informado.

interface

uses
  RhemAliceFood.Domain.Core.Entity;

type
  TProductionSectorData = record
    Name, PrinterName, PrinterHost: string;
    PrinterPort, PaperColumns, AttentionMinutes, CriticalMinutes: Integer;
  end;

  // Não informado: 48 colunas, atenção aos 15 e crítico aos 25 minutos.
  TProductionSector = class(TRecordEntity<TProductionSectorData>)
  strict protected
    procedure Prepare(var AData: TProductionSectorData); override;
    procedure Validate(const AData: TProductionSectorData); override;
  end;

  TSectorCategoryData = record
    CategoryId, ProductionSectorId: string;
  end;

  TSectorCategory = class(TRecordEntity<TSectorCategoryData>)
  strict protected
    procedure Validate(const AData: TSectorCategoryData); override;
  end;

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure TProductionSector.Prepare(var AData: TProductionSectorData);
begin
  if AData.PaperColumns = 0 then
    AData.PaperColumns := 48;
  if AData.AttentionMinutes = 0 then
    AData.AttentionMinutes := 15;
  if AData.CriticalMinutes = 0 then
    AData.CriticalMinutes := 25;
end;

procedure TProductionSector.Validate(const AData: TProductionSectorData);
begin
  CheckText(AData.Name, 'name', True, 60);
  CheckText(AData.PrinterName, 'printer_name', False, 120);
  CheckText(AData.PrinterHost, 'printer_host', False, 120);
  CheckRange(AData.PrinterPort, 'printer_port', 0, 65535);
  CheckRange(AData.PaperColumns, 'paper_columns', 32, 64);
  CheckRange(AData.AttentionMinutes, 'attention_minutes', 1, 1440);
  CheckRange(AData.CriticalMinutes, 'critical_minutes', 1, 1440);
end;

procedure TSectorCategory.Validate(const AData: TSectorCategoryData);
begin
  CheckReference(AData.CategoryId, 'category_id', True);
  CheckReference(AData.ProductionSectorId, 'production_sector_id', True);
end;

end.
