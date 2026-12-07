unit RhemAliceFood.Application.Reports.Ports;

interface

uses
  RhemAliceFood.Application.Reports.Types;

type
  ISalesReportRepository = interface
    ['{6C4A9B12-8D3E-4F75-A1C2-5E9B7D0F3A84}']
    function ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
    // Agrega os pedidos não cancelados cuja business_date está no período inclusivo informado.
    function Sales(const AEstablishmentId, AFrom, ATo: string): TSalesReport;
  end;

implementation

end.
