unit FoodSystem.Desktop.Dashboard;

// Tela "Visão geral" (demonstrativa). Todo o conteúdo está no .dfm.
// Os valores exibidos são fictícios e não vêm da API.

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TDashboardFrame = class(TFrame)
    PanelHeader: TPanel;
    LabelTitle: TLabel;
    LabelDescription: TLabel;
    ScrollBoxContent: TScrollBox;
    GridPanelKpis: TGridPanel;
    PanelKpiSales: TPanel;
    LabelKpiSalesTitle: TLabel;
    LabelKpiSalesValue: TLabel;
    LabelKpiSalesDetail: TLabel;
    PanelKpiTables: TPanel;
    LabelKpiTablesTitle: TLabel;
    LabelKpiTablesValue: TLabel;
    LabelKpiTablesDetail: TLabel;
    PanelKpiOrders: TPanel;
    LabelKpiOrdersTitle: TLabel;
    LabelKpiOrdersValue: TLabel;
    LabelKpiOrdersDetail: TLabel;
    PanelKpiTicket: TPanel;
    LabelKpiTicketTitle: TLabel;
    LabelKpiTicketValue: TLabel;
    LabelKpiTicketDetail: TLabel;
    GroupBoxNext: TGroupBox;
    LabelNext: TLabel;
  end;

implementation

{$R *.dfm}

end.
