unit RhemAliceFood.Desktop.Fiscal.Danfe;

// DANFE NFC-e pelo gerador padrão do ACBr (Fortes Report, TACBrNFeDANFCeFortes), sem
// configurações avançadas: layout padrão da bobina, logotipo da empresa quando houver. O XML vem
// da API (nota autorizada ou em contingência); a impressão vai para a impressora do Windows
// informada ou, sem impressora, para a prévia do Fortes (de onde se imprime ou salva em PDF).

interface

uses
  System.SysUtils;

type
  TDanfePrinter = class
  public
    // ALogo vazio = sem logotipo. ALogoMediaType: image/png, image/jpeg ou image/bmp.
    class procedure Print(const AXml: string; const ALogo: TBytes; const ALogoMediaType, APrinterName: string); static;
  end;

implementation

uses
  Winapi.Windows, System.IOUtils, Vcl.Imaging.pngimage, Vcl.Imaging.jpeg, ACBrNFe, ACBrDFe.Conversao, ACBrNFe.Conversao, ACBrDANFCeFortesFr;

class procedure TDanfePrinter.Print(const AXml: string; const ALogo: TBytes; const ALogoMediaType,
  APrinterName: string);
var
  Nfe: TACBrNFe;
  Danfe: TACBrNFeDANFCeFortes;
  LogoFile, Extension: string;
begin
  LogoFile := '';
  Nfe := TACBrNFe.Create(nil);
  Danfe := TACBrNFeDANFCeFortes.Create(nil);
  try
    Nfe.Configuracoes.Geral.ModeloDF := moNFCe;
    Nfe.Configuracoes.Geral.VersaoDF := ve400;
    Nfe.DANFE := Danfe;
    Nfe.NotasFiscais.LoadFromString(AXml);
    if Length(ALogo) > 0 then
    begin
      if ALogoMediaType = 'image/png' then Extension := '.png'
      else if ALogoMediaType = 'image/jpeg' then Extension := '.jpg'
      else Extension := '.bmp';
      LogoFile := TPath.Combine(TPath.GetTempPath, 'RhemAliceFood-logo-' + IntToStr(GetCurrentThreadId) + Extension);
      TFile.WriteAllBytes(LogoFile, ALogo);
      Danfe.Logo := LogoFile;
    end;
    Danfe.MostraStatus := False;
    Danfe.MostraSetup := False;
    Danfe.MostraPreview := APrinterName = '';
    if APrinterName <> '' then Danfe.Impressora := APrinterName;
    Nfe.NotasFiscais.Imprimir;
  finally
    Nfe.DANFE := nil;
    Danfe.Free;
    Nfe.Free;
    if (LogoFile <> '') and TFile.Exists(LogoFile) then
      TFile.Delete(LogoFile);
  end;
end;

end.
