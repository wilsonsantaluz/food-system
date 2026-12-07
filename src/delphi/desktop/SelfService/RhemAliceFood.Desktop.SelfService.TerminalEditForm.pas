unit RhemAliceFood.Desktop.SelfService.TerminalEditForm;

// Fase 9.9: cadastro/edição de terminal em modal. O Desktop não acessa o banco: monta o JSON e
// chama a API (POST/PUT com ETag). O nome obrigatório é definido no gerenciamento e preservado
// no pareamento. Nenhuma mesa é escolhida:
// a mesa efetiva vem sempre da sessão iniciada pelo garçom no tablet.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Crud, RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls;

type
  TTerminalEditForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    DetailsCard: TRhemCard;
    FieldTerminalName: TRhemFormField;
    EditTerminalName: TEdit;
    FieldTerminalKind: TRhemFormField;
    ComboTerminalKind: TComboBox;
    CheckTerminalActive: TCheckBox;
    LabelHint: TLabel;
    FooterCard: TRhemCard;
    LabelError: TLabel;
    ButtonSave: TRhemButton;
    ButtonCancel: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure EditorChanged(Sender: TObject);
  private
    FSession: TDesktopSession;
    FPath, FId: string;
    FVersion: Integer;
    FRunner: TApiRunner;
    FOriginalState: string;
  public
    constructor Create(AOwner: TComponent); override;
    class function Execute(const ASession: TDesktopSession; const APath: string;
      const ARow: TJSONObject): Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.UITypes;

function BoolIndex(const ADisplay: Boolean): Integer; forward;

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
      Form.EditTerminalName.Text := JsonText(ARow, 'name');
      Form.ComboTerminalKind.ItemIndex := BoolIndex(JsonText(ARow, 'kind') = 'display');
      Form.ComboTerminalKind.Enabled := False;
      Form.CheckTerminalActive.Checked := JsonBool(ARow, 'active');
      Form.HeaderCard.Title := 'Dados do terminal';
      Form.HeaderCard.Description := 'Edite o nome e a situação do aparelho nesta filial.';
    end
    else
    begin
      Form.ComboTerminalKind.ItemIndex := 0;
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
  if ComboTerminalKind.ItemIndex < 0 then ComboTerminalKind.ItemIndex := 0;
  FOriginalState := CaptureEditorState([EditTerminalName, ComboTerminalKind, CheckTerminalActive]);
  EditorChanged(nil);
  LabelHint.StyleElements := [];
  LabelHint.Font.Color := TRhemTheme.Tokens.TextMuted;
  LabelError.StyleElements := [];
  LabelError.Font.Color := TRhemTheme.Tokens.Danger;
  if EditTerminalName.CanFocus then EditTerminalName.SetFocus;
end;

procedure TTerminalEditForm.EditorChanged(Sender: TObject);
begin
  if FRunner = nil then Exit;
  ButtonSave.Enabled := (CaptureEditorState([EditTerminalName, ComboTerminalKind, CheckTerminalActive]) <> FOriginalState)
    and not FRunner.Busy;
  ButtonCancel.Enabled := True;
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
  if (FRunner = nil) or FRunner.Busy then Exit;
  EditorChanged(nil);
  if not ButtonSave.Enabled then Exit;
  FieldTerminalName.ErrorText := '';
  LabelError.Caption := '';
  if Trim(EditTerminalName.Text) = '' then
  begin
    FieldTerminalName.ErrorText := 'Informe o nome do terminal.';
    if ComboTerminalKind.ItemIndex < 0 then ComboTerminalKind.ItemIndex := 0;
    if EditTerminalName.CanFocus then EditTerminalName.SetFocus;
    Exit;
  end;
  if Length(Trim(EditTerminalName.Text)) > 60 then
  begin
    FieldTerminalName.ErrorText := 'Máximo de 60 caracteres.';
    Exit;
  end;
  Body := TJSONObject.Create;
  try
    Body.AddPair('name', Trim(EditTerminalName.Text));
    if FId = '' then
    begin
      if ComboTerminalKind.ItemIndex = 1 then
        Body.AddPair('kind', 'display')
      else
        Body.AddPair('kind', 'tablet');
    end;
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
      if ModalResult <> mrNone then Exit;
      EditorChanged(nil);
      if AError <> '' then
      begin
        LabelError.Caption := 'Não foi salvo: ' + AError;
        Exit;
      end;
      ModalResult := mrOk;
    end) then
    EditorChanged(nil);
  except
    on E: Exception do
    begin
      EditorChanged(nil);
      LabelError.Caption := 'Falha ao iniciar a chamada: ' + E.Message;
    end;
  end;
end;

function BoolIndex(const ADisplay: Boolean): Integer;
begin
  if ADisplay then Result := 1 else Result := 0;
end;

end.
