unit RhemAliceFood.Desktop.TerminalEdit;

// Fase 9.9: cadastro/edição de terminal em modal. O Desktop não acessa o banco: monta o JSON e
// chama a API (POST/PUT com ETag). Nome é um apelido opcional; em branco o servidor sugere
// "Tablet XXXX" e atualiza com os metadados do aparelho no pareamento. Nenhuma mesa é escolhida:
// a mesa efetiva vem sempre da sessão iniciada pelo garçom no tablet.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Api, RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls;

type
  TTerminalEditForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    FieldTerminalName: TRhemFormField;
    EditTerminalName: TEdit;
    CheckTerminalActive: TCheckBox;
    LabelHint: TLabel;
    FooterCard: TRhemCard;
    LabelError: TLabel;
    ButtonSave: TRhemButton;
    ButtonCancel: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    FSession: TDesktopSession;
    FPath, FId: string;
    FVersion: Integer;
    FRunner: TApiRunner;
  public
    constructor Create(AOwner: TComponent); override;
    class function Execute(const ASession: TDesktopSession; const APath: string;
      const ARow: TJSONObject): Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.UITypes;

constructor TTerminalEditForm.Create(AOwner: TComponent);
begin
  inherited;
  // Sem isto o runner de API fica nulo e o primeiro Salvar falha com AV silenciosa.
  FRunner := TApiRunner.Create(Self);
end;

class function TTerminalEditForm.Execute(const ASession: TDesktopSession; const APath: string;
  const ARow: TJSONObject): Boolean;
var
  Form: TTerminalEditForm;
begin
  Result := False;
  if (ASession = nil) or (ASession.Token = '') then Exit;
  Form := TTerminalEditForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.FPath := APath;
    if ARow <> nil then
    begin
      Form.FId := JsonText(ARow, 'id');
      Form.FVersion := JsonInt(ARow, 'version');
      Form.EditTerminalName.Text := JsonText(ARow, 'nickname');
      Form.CheckTerminalActive.Checked := JsonBool(ARow, 'active');
      Form.HeaderCard.Title := 'Dados do terminal';
      Form.HeaderCard.Description := 'Apelido opcional. A mesa é definida pelo atendimento iniciado no tablet.';
    end
    else
    begin
      Form.CheckTerminalActive.Checked := True;
      Form.HeaderCard.Title := 'Novo terminal';
      Form.HeaderCard.Description := 'Cadastre o aparelho e gere o código de pareamento.';
    end;
    Form.ShowModal;
    Result := Form.ModalResult = mrOk;
  finally
    Form.Free;
  end;
end;

procedure TTerminalEditForm.FormShow(Sender: TObject);
begin
  if EditTerminalName.CanFocus then EditTerminalName.SetFocus;
end;

procedure TTerminalEditForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    ModalResult := mrCancel;
    Key := 0;
  end;
end;

procedure TTerminalEditForm.ButtonSaveClick(Sender: TObject);
var
  Body: TJSONObject;
  Json, Token, Id: string;
  Version: Integer;
  Client: TApiClient;
begin
  FieldTerminalName.ErrorText := '';
  LabelError.Caption := '';
  if Length(Trim(EditTerminalName.Text)) > 60 then
  begin
    FieldTerminalName.ErrorText := 'Máximo de 60 caracteres.';
    Exit;
  end;
  Body := TJSONObject.Create;
  try
    Body.AddPair('name', Trim(EditTerminalName.Text));
    Body.AddPair('active', TJSONBool.Create(CheckTerminalActive.Checked));
    Json := Body.ToJSON;
  finally
    Body.Free;
  end;
  Token := FSession.Token;
  Client := FSession.Client;
  Id := FId;
  Version := FVersion;
  ButtonSave.Enabled := False;
  try
  if not FRunner.Run(
    function: TJSONValue
    begin
      if Id = '' then Result := Client.Post(Token, FPath, Json)
      else Result := Client.Put(Token, FPath + '/' + Id, Json, Version);
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      ButtonSave.Enabled := True;
      if AError <> '' then
      begin
        LabelError.Caption := 'Não foi salvo: ' + AError;
        Exit;
      end;
      ModalResult := mrOk;
    end) then
    ButtonSave.Enabled := True;
  except
    on E: Exception do
    begin
      ButtonSave.Enabled := True;
      LabelError.Caption := 'Falha ao iniciar a chamada: ' + E.Message;
    end;
  end;
end;

end.
