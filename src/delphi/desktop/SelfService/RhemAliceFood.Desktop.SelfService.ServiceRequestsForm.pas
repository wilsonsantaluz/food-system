unit RhemAliceFood.Desktop.SelfService.ServiceRequestsForm;

// Modal "Chamados das mesas" (Fase 9.5), aberta pelo sino do cabeçalho: chamados feitos pelos
// tablets (garçom, conta, ajuda) da filial selecionada, do mais antigo para o mais novo.
// "Vi o chamado" avisa o tablet que alguém está indo; "Resolver" encerra. A lista se atualiza a
// cada 10 s enquanto a janela está aberta. Sem regra de negócio aqui: a API valida as transições.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.SelfService.Controllers,
  RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TServiceRequestsForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    GridRequests: TRhemDataGrid;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonClose: TRhemButton;
    ButtonResolve: TRhemButton;
    ButtonAcknowledge: TRhemButton;
    ButtonRefresh: TRhemButton;
    TimerRefresh: TTimer;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonAcknowledgeClick(Sender: TObject);
    procedure ButtonResolveClick(Sender: TObject);
    procedure GridRequestsSelectionChanged(Sender: TObject);
    procedure TimerRefreshTimer(Sender: TObject);
  private
    FSession: TDesktopSession;
    FController: TServiceRequestsController;
    procedure ShowRows(const ARows: TJSONArray);
    procedure UpdateButtons;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    class procedure Execute(ASession: TDesktopSession);
    // Texto em português de um chamado (tipo e situação), usado também pelo cabeçalho.
    class function KindLabel(const AKind: string): string;
    class function StatusLabel(const AStatus: string): string;
  end;

implementation

{$R *.dfm}

uses
  RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.SelfService.Gateway;

constructor TServiceRequestsForm.Create(AOwner: TComponent);
begin
  inherited;
  FController := TServiceRequestsController.Create(NewTaskRunner,
    function: ISelfServiceGateway
    begin
      Result := NewSelfServiceGateway(FSession);
    end);
  FController.OnStatus := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnRows := procedure(ARows: TJSONArray) begin ShowRows(ARows); end;
end;

destructor TServiceRequestsForm.Destroy;
begin
  TimerRefresh.Enabled := False;
  FreeAndNil(FController);
  inherited;
end;

class procedure TServiceRequestsForm.Execute(ASession: TDesktopSession);
var
  Form: TServiceRequestsForm;
begin
  Form := TServiceRequestsForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.ShowModal;
  finally
    Form.Free;
  end;
end;

class function TServiceRequestsForm.KindLabel(const AKind: string): string;
begin
  Result := RequestKindLabel(AKind);
end;

class function TServiceRequestsForm.StatusLabel(const AStatus: string): string;
begin
  Result := RequestStatusLabel(AStatus);
end;

procedure TServiceRequestsForm.FormShow(Sender: TObject);
begin
  HeaderCard.Description := 'Chamados dos tablets da filial ' + FSession.EstablishmentName +
    ', do mais antigo para o mais novo. Enter: vi o chamado; F9: resolver; F5: atualizar.';
  FController.Load;
end;

procedure TServiceRequestsForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_ESCAPE: ModalResult := mrCancel;
    VK_F5: FController.Load;
    VK_RETURN: if ButtonAcknowledge.Enabled then ButtonAcknowledgeClick(nil);
    VK_F9: if ButtonResolve.Enabled then ButtonResolveClick(nil);
  else
    Exit;
  end;
  Key := 0;
end;

procedure TServiceRequestsForm.ShowRows(const ARows: TJSONArray);
begin
  GridRequests.SetRows(ARows);
  UpdateButtons;
end;

procedure TServiceRequestsForm.ButtonRefreshClick(Sender: TObject);
begin
  FController.Load;
end;

procedure TServiceRequestsForm.ButtonAcknowledgeClick(Sender: TObject);
begin
  if GridRequests.FocusedRow <> nil then
    FController.Acknowledge(JsonText(GridRequests.FocusedRow, 'id'));
end;

procedure TServiceRequestsForm.ButtonResolveClick(Sender: TObject);
begin
  if GridRequests.FocusedRow <> nil then
    FController.Resolve(JsonText(GridRequests.FocusedRow, 'id'));
end;

procedure TServiceRequestsForm.GridRequestsSelectionChanged(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TServiceRequestsForm.UpdateButtons;
var
  Row: TJSONObject;
begin
  Row := GridRequests.FocusedRow;
  ButtonAcknowledge.Enabled := (Row <> nil) and (JsonText(Row, 'status') = 'pending');
  ButtonResolve.Enabled := Row <> nil;
end;

procedure TServiceRequestsForm.TimerRefreshTimer(Sender: TObject);
begin
  if Visible then
    FController.Load;
end;

end.
