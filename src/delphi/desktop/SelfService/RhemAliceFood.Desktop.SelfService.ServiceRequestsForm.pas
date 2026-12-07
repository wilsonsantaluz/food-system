unit RhemAliceFood.Desktop.SelfService.ServiceRequestsForm;

// Modal "Chamados das mesas" (Fase 9.5), aberta pelo sino do cabeçalho: chamados feitos pelos
// tablets (garçom, conta, ajuda) da filial selecionada, do mais antigo para o mais novo.
// "Vi o chamado" avisa o tablet que alguém está indo; "Resolver" encerra. A lista se atualiza a
// cada 10 s enquanto a janela está aberta. Sem regra de negócio aqui: a API valida as transições.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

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
    FRunner: TApiRunner;
    function BasePath: string;
    procedure Load;
    procedure Act(const AAction, ADone: string);
    procedure UpdateButtons;
  public
    constructor Create(AOwner: TComponent); override;
    class procedure Execute(ASession: TDesktopSession);
    // Texto em português de um chamado (tipo e situação), usado também pelo cabeçalho.
    class function KindLabel(const AKind: string): string;
    class function StatusLabel(const AStatus: string): string;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils;

constructor TServiceRequestsForm.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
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
  if AKind = 'waiter' then Result := 'Chamar atendente'
  else if AKind = 'bill' then Result := 'Pedir a conta'
  else if AKind = 'help' then Result := 'Ajuda'
  else Result := AKind;
end;

class function TServiceRequestsForm.StatusLabel(const AStatus: string): string;
begin
  if AStatus = 'pending' then Result := 'Aguardando'
  else if AStatus = 'acknowledged' then Result := 'Visto'
  else if AStatus = 'resolved' then Result := 'Resolvido'
  else if AStatus = 'cancelled' then Result := 'Cancelado pela mesa'
  else Result := AStatus;
end;

function TServiceRequestsForm.BasePath: string;
begin
  Result := '/v1/establishments/' + FSession.EstablishmentId + '/service-requests';
end;

procedure TServiceRequestsForm.FormShow(Sender: TObject);
begin
  HeaderCard.Description := 'Chamados dos tablets da filial ' + FSession.EstablishmentName +
    ', do mais antigo para o mais novo. Enter: vi o chamado; F9: resolver; F5: atualizar.';
  Load;
end;

procedure TServiceRequestsForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_ESCAPE: ModalResult := mrCancel;
    VK_F5: Load;
    VK_RETURN: if ButtonAcknowledge.Enabled then ButtonAcknowledgeClick(nil);
    VK_F9: if ButtonResolve.Enabled then ButtonResolveClick(nil);
  else
    Exit;
  end;
  Key := 0;
end;

procedure TServiceRequestsForm.Load;
var
  Token, Path: string;
  Client: TApiClient;
begin
  if (FSession = nil) or FRunner.Busy then
    Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := BasePath;
  FRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Rows: TJSONArray;
      Item: TJSONValue;
      Row: TJSONObject;
    begin
      if AError <> '' then
      begin
        LabelMessage.Caption := AError;
        Exit;
      end;
      Rows := TJSONArray.Create;
      try
        for Item in (AResult as TJSONObject).GetValue('data') as TJSONArray do
        begin
          Row := TJSONObject(Item.Clone);
          Row.AddPair('table_label', 'Mesa ' + JsonText(Row, 'table_identification') + ' · ' +
            JsonText(Row, 'room_name'));
          Row.AddPair('kind_label', KindLabel(JsonText(Row, 'kind')));
          Row.AddPair('status_label', StatusLabel(JsonText(Row, 'status')));
          Row.AddPair('time_label', FormatDateTime('hh:nn', ISO8601ToDate(JsonText(Row, 'created_at'), False)));
          Rows.AddElement(Row);
        end;
        GridRequests.SetRows(Rows);
        LabelMessage.Caption := Format('%d chamado(s) aberto(s).', [Rows.Count]);
      finally
        Rows.Free;
      end;
      UpdateButtons;
    end);
end;

procedure TServiceRequestsForm.Act(const AAction, ADone: string);
var
  Row: TJSONObject;
  Token, Path: string;
  Client: TApiClient;
begin
  Row := GridRequests.FocusedRow;
  if (Row = nil) or FRunner.Busy then
    Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := BasePath + '/' + JsonText(Row, 'id') + '/' + AAction;
  FRunner.Run(
    // acknowledge/resolve respondem 200 (ação sobre registro existente), não 201.
    function: TJSONValue begin Result := Client.PostAction(Token, Path, '{}', 0); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      // 409: outro funcionário já viu/resolveu; a lista recarregada mostra a situação atual.
      if AError <> '' then
        LabelMessage.Caption := AError
      else
        LabelMessage.Caption := ADone;
      Load;
    end);
end;

procedure TServiceRequestsForm.ButtonRefreshClick(Sender: TObject);
begin
  Load;
end;

procedure TServiceRequestsForm.ButtonAcknowledgeClick(Sender: TObject);
begin
  Act('acknowledge', 'Chamado marcado como visto: o tablet avisa que alguém está indo.');
end;

procedure TServiceRequestsForm.ButtonResolveClick(Sender: TObject);
begin
  Act('resolve', 'Chamado resolvido.');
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
    Load;
end;

end.
