unit RhemAliceFood.Desktop.Cash.OpenForm;

// Modal "Abrir caixa": saldo inicial e observação. Usada pelos Pedidos quando o operador tenta
// receber com o caixa fechado (a API exige caixa aberto: cash_not_open). Layout no .dfm.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls;

type
  TCashOpenForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    FieldOpening: TRhemFormField;
    EditOpening: TEdit;
    FieldNote: TRhemFormField;
    EditNote: TEdit;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonOpen: TRhemButton;
    ButtonCancel: TRhemButton;
    procedure ButtonOpenClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    FSession: TDesktopSession;
    FRunner: TApiRunner;
  public
    constructor Create(AOwner: TComponent); override;
    // True quando o caixa foi aberto.
    class function Execute(ASession: TDesktopSession; const AReason: string = ''): Boolean;
  end;

implementation

{$R *.dfm}

constructor TCashOpenForm.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
end;

class function TCashOpenForm.Execute(ASession: TDesktopSession; const AReason: string): Boolean;
var
  Form: TCashOpenForm;
begin
  Form := TCashOpenForm.Create(nil);
  try
    Form.FSession := ASession;
    if AReason <> '' then
      Form.HeaderCard.Description := AReason;
    Result := Form.ShowModal = mrOk;
  finally
    Form.Free;
  end;
end;

procedure TCashOpenForm.FormShow(Sender: TObject);
begin
  EditOpening.SetFocus;
  EditOpening.SelectAll;
end;

procedure TCashOpenForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  // Enter confirma e Esc cancela, como no Consumer.
  if Key = VK_RETURN then
  begin
    Key := 0;
    ButtonOpenClick(nil);
  end
  else if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

procedure TCashOpenForm.ButtonOpenClick(Sender: TObject);
var
  Cents: Int64;
  Body: TJSONObject;
  Token, Path, Text: string;
  Client: TApiClient;
begin
  if FRunner.Busy then
    Exit;
  if not ParseCents(Trim(EditOpening.Text), Cents) or (Cents < 0) then
  begin
    FieldOpening.ErrorText := 'Informe o valor em dinheiro na gaveta (pode ser 0,00).';
    Exit;
  end;
  FieldOpening.ErrorText := '';
  Body := TJSONObject.Create;
  try
    Body.AddPair('opening_cents', TJSONNumber.Create(Cents));
    if Trim(EditNote.Text) <> '' then
      Body.AddPair('note', Trim(EditNote.Text));
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := '/v1/establishments/' + FSession.EstablishmentId + '/cash-sessions';
  LabelMessage.Caption := 'Abrindo o caixa...';
  ButtonOpen.Enabled := False;
  FRunner.Run(
    function: TJSONValue begin Result := Client.Post(Token, Path, Text); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      ButtonOpen.Enabled := True;
      if AError <> '' then
      begin
        LabelMessage.Caption := AError;
        Exit;
      end;
      ModalResult := mrOk;
    end);
end;

end.
