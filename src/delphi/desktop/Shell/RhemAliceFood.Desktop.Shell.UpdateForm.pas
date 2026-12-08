unit RhemAliceFood.Desktop.Shell.UpdateForm;

// Arquétipo: modal

interface

uses
  System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  RhemAliceFood.UI.Controls, RhemAliceFood.Desktop.Shell.UpdateController;

type
  TUpdateForm = class(TForm)
    PageBody: TRhemCard;
    UpdateCard: TRhemCard;
    LabelVersion: TLabel;
    MemoNotes: TMemo;
    LabelHint: TLabel;
    Actions: TRhemCard;
    ButtonUpdate: TRhemButton;
    ButtonLater: TRhemButton;
  public
    // Verdadeiro quando o usuário escolheu atualizar agora.
    class function Execute(const AInfo: TUpdateInfo; const ACanInstall: Boolean): Boolean; static;
    procedure Present(const AInfo: TUpdateInfo; const ACanInstall: Boolean);
  end;

implementation

{$R *.dfm}

procedure TUpdateForm.Present(const AInfo: TUpdateInfo; const ACanInstall: Boolean);
var
  Date: string;
begin
  // published_at vem em ISO-8601; mostra dd/mm/aaaa.
  Date := Copy(AInfo.PublishedAt, 1, 10);
  if Length(Date) = 10 then
    Date := ' de ' + Copy(Date, 9, 2) + '/' + Copy(Date, 6, 2) + '/' + Copy(Date, 1, 4);
  LabelVersion.Caption := 'Versão ' + AInfo.LatestVersion + Date + ' (instalada: ' + AInfo.CurrentVersion + ')';
  MemoNotes.Lines.Text := AdjustLineBreaks(AInfo.Notes);
  if MemoNotes.Lines.Text.Trim = '' then
    MemoNotes.Lines.Text := 'Melhorias e correções.';
  ButtonUpdate.Visible := ACanInstall;
  if ACanInstall then
    LabelHint.Caption := 'O sistema para durante a atualização: faça fora do atendimento.'
  else
    LabelHint.Caption := 'Peça ao administrador para atualizar no computador do servidor.';
end;

class function TUpdateForm.Execute(const AInfo: TUpdateInfo; const ACanInstall: Boolean): Boolean;
var
  Form: TUpdateForm;
begin
  Form := TUpdateForm.Create(nil);
  try
    Form.Present(AInfo, ACanInstall);
    Result := Form.ShowModal = mrOk;
  finally
    Form.Free;
  end;
end;

end.
