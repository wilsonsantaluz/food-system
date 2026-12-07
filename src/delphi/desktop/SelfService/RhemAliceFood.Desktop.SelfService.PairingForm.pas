unit RhemAliceFood.Desktop.SelfService.PairingForm;

// Fase 9.9: pareamento em modal independente. Gera o código de uso único pela API, mostra a
// validade e permite copiar. O código só existe nesta resposta (no banco fica o hash); fechar a
// janela não o invalida, mas gerar outro substitui o anterior.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls;

type
  TPairingForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    LabelTerminal: TLabel;
    LabelCode: TLabel;
    LabelExpiry: TLabel;
    LabelInstructions: TLabel;
    FooterCard: TRhemCard;
    LabelError: TLabel;
    ButtonRegenerate: TRhemButton;
    ButtonCopy: TRhemButton;
    ButtonClose: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure ButtonRegenerateClick(Sender: TObject);
    procedure ButtonCopyClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FPath, FTerminalId, FTerminalName, FCode: string;
    FRunner: TApiRunner;
    procedure Generate;
  public
    constructor Create(AOwner: TComponent); override;
    class procedure Execute(const ASession: TDesktopSession; const APath, ATerminalId,
      ATerminalName: string);
  end;

implementation

{$R *.dfm}

uses
  System.UITypes, System.DateUtils, Vcl.Clipbrd;

constructor TPairingForm.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
end;

class procedure TPairingForm.Execute(const ASession: TDesktopSession; const APath, ATerminalId,
  ATerminalName: string);
var
  Form: TPairingForm;
begin
  if (ASession = nil) or (ASession.Token = '') or (ATerminalId = '') then Exit;
  Form := TPairingForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.FPath := APath;
    Form.FTerminalId := ATerminalId;
    Form.FTerminalName := ATerminalName;
    Form.ShowModal;
  finally
    Form.Free;
  end;
end;

procedure TPairingForm.FormShow(Sender: TObject);
begin
  if FTerminalName <> '' then
    LabelTerminal.Caption := 'Terminal: ' + FTerminalName;
  // Modo de pré-visualização visual (sem sessão): o código é preenchido pelo chamador.
  if FSession <> nil then
    Generate;
end;

procedure TPairingForm.Generate;
var
  Token, Path: string;
  Client: TApiClient;
begin
  if FRunner.Busy then Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := FPath + '/' + FTerminalId + '/pairing-code';
  LabelError.Caption := 'Gerando código...';
  FCode := '';
  LabelCode.Caption := '—';
  if not FRunner.Run(
    function: TJSONValue
    begin
      Result := Client.Post(Token, Path, '{}');
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
      begin
        LabelError.Caption := 'Código não gerado: ' + AError;
        Exit;
      end;
      FCode := JsonText(TJSONObject(AResult), 'code_display');
      LabelCode.Caption := FCode;
      LabelExpiry.Caption := 'Válido até ' +
        FormatDateTime('hh:nn', IncSecond(Now, JsonInt(TJSONObject(AResult), 'expires_in'))) +
        '. Uso único: vale para um aparelho.';
      LabelError.Caption := '';
    end) then
    LabelError.Caption := 'Aguarde a operação em andamento.';
end;

procedure TPairingForm.ButtonRegenerateClick(Sender: TObject);
begin
  Generate;
end;

procedure TPairingForm.ButtonCopyClick(Sender: TObject);
begin
  if FCode = '' then Exit;
  Clipboard.AsText := FCode;
  LabelError.Caption := 'Código copiado: ' + FCode;
end;

end.
