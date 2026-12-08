unit RhemAliceFood.Domain.Production.ProductionSector;

// Setor de produção. Texto vazio = não informado.

interface

type
  TProductionSector = record
    Id, CompanyId, EstablishmentId, Name, PrinterName, PrinterHost: string;
    PrinterPort: Integer;
    PaperColumns: Integer;
    AttentionMinutes: Integer;
    CriticalMinutes: Integer;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateProductionSector(const AProductionSector: TProductionSector);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateProductionSector(const AProductionSector: TProductionSector);
begin
  CheckText(AProductionSector.Name, 'name', True, 60);
  CheckText(AProductionSector.PrinterName, 'printer_name', False, 120);
  CheckText(AProductionSector.PrinterHost, 'printer_host', False, 120);
  CheckRange(AProductionSector.PrinterPort, 'printer_port', 0, 65535);
  CheckRange(AProductionSector.PaperColumns, 'paper_columns', 32, 64);
  CheckRange(AProductionSector.AttentionMinutes, 'attention_minutes', 1, 1440);
  CheckRange(AProductionSector.CriticalMinutes, 'critical_minutes', 1, 1440);
end;

end.
