unit RhemAliceFood.Desktop.SelfService.PairingForm;

// Fase 9.9: pareamento em modal independente. Gera o código de uso único pela API, mostra a
// validade e permite copiar. O código só existe nesta resposta (no banco fica o hash); fechar a
// janela não o invalida, mas gerar outro substitui o anterior.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.SelfService.Controllers, RhemAliceFood.UI.Theme,
  RhemAliceFood.UI.Controls;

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
    FTerminalId, FTerminalName: string;
    FController: TPairingController;
    procedure ShowCode(const ACode: string; const AExpiresIn: Integer);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    class procedure Execute(const ASession: TDesktopSession; const ATerminalId, ATerminalName: string);
  end;

implementation

{$R *.dfm}

uses
  System.UITypes, System.DateUtils, Vcl.Clipbrd, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.SelfService.Gateway;

constructor TPairingForm.Create(AOwner: TComponent);
begin
  inherited;
  FController := TPairingController.Create(NewTaskRunner,
    function: ISelfServiceGateway
    begin
      Result := NewSelfServiceGateway(FSession);
    end);
  FController.OnStatus := procedure(AText: string) begin LabelError.Caption := AText; end;
  FController.OnCode := procedure(ACode: string; AExpiresIn: Integer) begin ShowCode(ACode, AExpiresIn); end;
end;

destructor TPairingForm.Destroy;
begin
  FreeAndNil(FController);
  inherited;
end;

class procedure TPairingForm.Execute(const ASession: TDesktopSession; const ATerminalId, ATerminalName: string);
var
  Form: TPairingForm;
begin
  if (ASession = nil) or (ASession.Token = '') or (ATerminalId = '') then Exit;
  Form := TPairingForm.Create(nil);
  try
    Form.FSession := ASession;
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
    FController.Generate(FTerminalId);
end;

procedure TPairingForm.ShowCode(const ACode: string; const AExpiresIn: Integer);
begin
  if ACode = '' then
  begin
    LabelCode.Caption := '—';
    Exit;
  end;
  LabelCode.Caption := ACode;
  LabelExpiry.Caption := 'Válido até ' + FormatDateTime('hh:nn', IncSecond(Now, AExpiresIn)) +
    '. Uso único: vale para um aparelho.';
end;

procedure TPairingForm.ButtonRegenerateClick(Sender: TObject);
begin
  FController.Generate(FTerminalId);
end;

procedure TPairingForm.ButtonCopyClick(Sender: TObject);
begin
  if FController.Code = '' then Exit;
  Clipboard.AsText := FController.Code;
  LabelError.Caption := 'Código copiado: ' + FController.Code;
end;

end.
