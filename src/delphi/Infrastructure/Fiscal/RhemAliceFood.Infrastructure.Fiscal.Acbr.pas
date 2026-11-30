unit RhemAliceFood.Infrastructure.Fiscal.Acbr;

// Provider fiscal com o ACBr (ADR-0017): NFC-e modelo 65, layout 4.00, criptografia nativa do
// Windows (WinCrypt + WinHTTP + MSXML), sem OpenSSL. Um componente ACBr por chamada (thread
// segura). O certificado A1 é carregado da memória (DadosPFX): nunca é gravado em disco nem
// instalado no repositório do Windows. Nada é salvo pelo ACBr (Salvar = False); o XML que
// precisar ser guardado é persistido pelo serviço, no banco.

interface

uses
  System.SysUtils, RhemAliceFood.Domain.Entities.FiscalSettings,
  RhemAliceFood.Application.Services.FiscalSettings;

type
  TAcbrFiscalProvider = class(TInterfacedObject, IFiscalProvider)
  private
    FSchemasDir: string;
    FTimeoutMs: Integer;
  public
    // ASchemasDir: pasta com os XSD da NF-e (build: <saida>\fiscal\schemas\NFe).
    constructor Create(const ASchemasDir: string; const ATimeoutMs: Integer = 15000);
    function ServiceStatus(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials): TFiscalServiceStatus;
  end;

implementation

uses
  System.DateUtils, Winapi.Windows, Winapi.ActiveX, ACBrNFe, ACBrDFeSSL, pcnConversao, pcnConversaoNFe;

function BytesToAnsi(const ABytes: TBytes): AnsiString;
begin
  SetLength(Result, Length(ABytes));
  if Length(ABytes) > 0 then
    Move(ABytes[0], Result[1], Length(ABytes));
end;

function IsoOrEmpty(const AValue: TDateTime): string;
begin
  if AValue = 0 then
    Result := ''
  else
    Result := DateToISO8601(AValue, False);
end;

// MSXML e WinHTTP usam COM; a thread de trabalho do HTTP.sys não vem inicializada.
type
  TComScope = record
    Owned: Boolean;
    class function Enter: TComScope; static;
    procedure Leave;
  end;

class function TComScope.Enter: TComScope;
var
  Hr: HRESULT;
begin
  Hr := CoInitializeEx(nil, COINIT_MULTITHREADED);
  Result.Owned := Succeeded(Hr); // S_OK ou S_FALSE: precisa do CoUninitialize correspondente
end;

procedure TComScope.Leave;
begin
  if Owned then
    CoUninitialize;
end;

function NewNfe(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
  const ASchemasDir: string; const ATimeoutMs: Integer): TACBrNFe;
var
  Pfx: AnsiString;
begin
  Result := TACBrNFe.Create(nil);
  try
    Result.Configuracoes.Geral.SSLLib := libWinCrypt;
    Result.Configuracoes.Geral.ModeloDF := moNFCe;
    Result.Configuracoes.Geral.VersaoDF := ve400;
    Result.Configuracoes.Geral.FormaEmissao := teNormal;
    Result.Configuracoes.Geral.Salvar := False;
    Result.Configuracoes.Geral.IdCSC := ASettings.CscId;
    Result.Configuracoes.Geral.CSC := ACredentials.CscToken;
    Result.Configuracoes.Arquivos.Salvar := False;
    Result.Configuracoes.Arquivos.PathSchemas := IncludeTrailingPathDelimiter(ASchemasDir);
    Result.Configuracoes.WebServices.UF := ASettings.State;
    if ASettings.Production then
      Result.Configuracoes.WebServices.Ambiente := taProducao
    else
      Result.Configuracoes.WebServices.Ambiente := taHomologacao;
    Result.Configuracoes.WebServices.Visualizar := False;
    Result.Configuracoes.WebServices.Salvar := False;
    Result.Configuracoes.WebServices.TimeOut := ATimeoutMs;
    Pfx := BytesToAnsi(ACredentials.Pfx);
    try
      Result.Configuracoes.Certificados.DadosPFX := Pfx;
      Result.Configuracoes.Certificados.Senha := AnsiString(ACredentials.Password);
    finally
      if Length(Pfx) > 0 then
        FillChar(Pfx[1], Length(Pfx), 0);
    end;
  except
    Result.Free;
    raise;
  end;
end;

constructor TAcbrFiscalProvider.Create(const ASchemasDir: string; const ATimeoutMs: Integer);
begin
  inherited Create;
  FSchemasDir := ASchemasDir;
  FTimeoutMs := ATimeoutMs;
end;

function TAcbrFiscalProvider.ServiceStatus(const ASettings: TFiscalSettings;
  const ACredentials: TFiscalCredentials): TFiscalServiceStatus;
var
  Com: TComScope;
  Nfe: TACBrNFe;
begin
  Result := Default(TFiscalServiceStatus);
  Com := TComScope.Enter;
  try
    Nfe := nil;
    try
      try
        Nfe := NewNfe(ASettings, ACredentials, FSchemasDir, FTimeoutMs);
        Nfe.WebServices.StatusServico.Executar;
        Result.Code := Nfe.WebServices.StatusServico.cStat;
        Result.Reason := Nfe.WebServices.StatusServico.xMotivo;
        Result.AverageSeconds := Nfe.WebServices.StatusServico.TMed;
        Result.ReceivedAt := IsoOrEmpty(Nfe.WebServices.StatusServico.dhRecbto);
        Result.State := ASettings.State;
        Result.Production := ASettings.Production;
      except
        on E: Exception do
          // Só o início: em erro HTTP a SEFAZ devolve uma página HTML inteira.
          raise EFiscalProviderUnavailable.Create(Copy(E.ClassName + ': ' +
            StringReplace(StringReplace(E.Message, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]), 1, 400));
      end;
    finally
      Nfe.Free;
    end;
  finally
    Com.Leave;
  end;
end;

end.
