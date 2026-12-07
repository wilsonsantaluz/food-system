unit RhemAliceFood.Desktop.Reports.DashboardData;

// Dados do dashboard, sem controles.

interface

type
  TDashboardTable = record
    Id, Identification, RoomName: string;
    Capacity: Integer;   // 0 = não informado
    OrderId: string;     // pedido aberto na mesa ('' = livre)
    OrderStatus: string; // open (em atendimento) ou closing (em fechamento)
    OrderNumber: Integer;
    TotalCents: Int64;
  end;

  TDashboardChannel = record
    Channel: string;
    Count: Integer;
    TotalCents: Int64;
  end;

  TDashboardData = record
    EstablishmentName: string;
    TablesAvailable: Boolean;  // False = sem permissão ou sem filial
    Tables: TArray<TDashboardTable>;
    OrdersAvailable: Boolean;  // False = sem permissão de pedidos
    SalesCents: Int64;         // pedidos pagos hoje
    PaidCount: Integer;        // pedidos pagos hoje (ticket médio)
    OrdersToday: Integer;      // pedidos de hoje, menos cancelados
    OpenCount: Integer;        // em andamento
    SalesByHour: array[0..23] of Int64;
    Channels: TArray<TDashboardChannel>;
    CashAvailable, CashOpen: Boolean;
  end;

implementation

end.
