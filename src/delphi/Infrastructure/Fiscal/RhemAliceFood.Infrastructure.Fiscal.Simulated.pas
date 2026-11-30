unit RhemAliceFood.Infrastructure.Fiscal.Simulated;

// SEFAZ simulada (Fase 8), para desenvolver e testar sem certificado ICP-Brasil nem envio real.
// Ligada por RHEMALICE_FOOD_FISCAL_SIMULATOR=1. A montagem, a assinatura e a validação do XML
// continuam reais (ACBr, com o certificado cadastrado; nos testes, um autoassinado); só a
// comunicação é simulada. Nunca atende o ambiente de produção.
//
// Cada chamada de rede consome a primeira linha de <dados>\fiscal-simulator.txt (sem arquivo
// ou sem linhas: tudo autoriza). Linhas:
//   authorize                 100 Autorizado o uso da NF-e (eventos: 135; inutilização: 102)
//   reject[:cStat[:motivo]]   rejeição (padrão 225 Falha no Schema XML)
//   deny                      302 Uso denegado
//   offline                   sem comunicação (EFiscalProviderUnavailable)
//   paralyzed                 108 Serviço paralisado
//   duplicate                 204 Duplicidade: a nota já está autorizada; a consulta devolve 100
// Linhas vazias e começadas por # são ignoradas. As notas autorizadas e canceladas ficam na
// memória do processo, para a consulta responder como a SEFAZ.

interface

uses
  System.SysUtils, System.SyncObjs, System.Generics.Collections, RhemAliceFood.Domain.Entities.FiscalSettings,
  RhemAliceFood.Application.Services.FiscalSettings;

type
  TSimulatedFiscalProvider = class(TInterfacedObject, IFiscalProvider)
  private
    FBuilder: IFiscalProvider;
    FScenarioFile: string;
    FLock: TCriticalSection;
    FAuthorized: TDictionary<string, string>; // chave -> protocolo
    FCancelled: TDictionary<string, string>;
    FSequence: Int64;
    function NextScenario: string;
    function NextProtocol: string;
    procedure Guard(const ASettings: TFiscalSettings);
    function Parse(const AScenario: string; out ACode: Integer; out AReason: string): string;
  public
    // ABuilder: o provider real (ACBr), usado só para montar e assinar.
    constructor Create(const ABuilder: IFiscalProvider; const ADataDirectory: string);
    destructor Destroy; override;
    function ServiceStatus(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials): TFiscalServiceStatus;
    function BuildNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
      const ARequest: TNfceRequest): TNfceDocument;
    function TransmitNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
      const AXml: string): TFiscalReply;
    function ConsultNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
      const AAccessKey: string): TFiscalReply;
    function CancelNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
      const AAccessKey, AProtocol, AReason: string): TFiscalReply;
    function InvalidateNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
      const ACnpj: string; const ASeries, AFirst, ALast: Integer; const AReason: string): TFiscalReply;
  end;

implementation

uses
  System.IOUtils, System.DateUtils, System.Classes;

function UtcNow: string;
begin
  Result := DateToISO8601(TTimeZone.Local.ToUniversalTime(Now), True);
end;

function KeyOf(const AXml: string): string;
var I: Integer;
begin
  Result := '';
  I := Pos('Id="NFe', AXml);
  if I > 0 then Result := Copy(AXml, I + 7, 44);
end;

constructor TSimulatedFiscalProvider.Create(const ABuilder: IFiscalProvider; const ADataDirectory: string);
begin
  inherited Create;
  FBuilder := ABuilder;
  FScenarioFile := TPath.Combine(ADataDirectory, 'fiscal-simulator.txt');
  FLock := TCriticalSection.Create;
  FAuthorized := TDictionary<string, string>.Create;
  FCancelled := TDictionary<string, string>.Create;
  FSequence := 0;
end;

destructor TSimulatedFiscalProvider.Destroy;
begin
  FCancelled.Free;
  FAuthorized.Free;
  FLock.Free;
  inherited;
end;

function TSimulatedFiscalProvider.NextScenario: string;
var
  Lines: TStringList;
  I: Integer;
  Line: string;
begin
  Result := 'authorize';
  if not TFile.Exists(FScenarioFile) then Exit;
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(FScenarioFile, TEncoding.UTF8);
    for I := 0 to Lines.Count - 1 do
    begin
      Line := Trim(Lines[I]);
      if (Line = '') or Line.StartsWith('#') then Continue;
      Result := Line;
      Lines.Delete(I);
      Lines.SaveToFile(FScenarioFile, TEncoding.UTF8);
      Exit;
    end;
  finally
    Lines.Free;
  end;
end;

function TSimulatedFiscalProvider.NextProtocol: string;
begin
  Inc(FSequence);
  Result := Format('135%s%.4d', [FormatDateTime('yymmddhhnn', Now), FSequence mod 10000]);
end;

procedure TSimulatedFiscalProvider.Guard(const ASettings: TFiscalSettings);
begin
  if ASettings.Production then
    raise EFiscalProviderUnavailable.Create('simulator_refuses_production');
end;

// Devolve o nome do cenário e, para reject, o código e o motivo informados.
function TSimulatedFiscalProvider.Parse(const AScenario: string; out ACode: Integer; out AReason: string): string;
var Parts: TArray<string>;
begin
  Parts := AScenario.Split([':'], 3);
  Result := LowerCase(Trim(Parts[0]));
  ACode := 225;
  AReason := 'Rejeição: Falha no Schema XML do lote de NFe (simulado)';
  if Length(Parts) > 1 then ACode := StrToIntDef(Parts[1], ACode);
  if Length(Parts) > 2 then AReason := 'Rejeição: ' + Parts[2] + ' (simulado)';
  if Result = 'offline' then
    raise EFiscalProviderUnavailable.Create('simulated: sem comunicação com a SEFAZ');
end;

function TSimulatedFiscalProvider.ServiceStatus(const ASettings: TFiscalSettings;
  const ACredentials: TFiscalCredentials): TFiscalServiceStatus;
var Code: Integer; Reason, Kind: string;
begin
  Guard(ASettings);
  FLock.Enter;
  try
    Kind := Parse(NextScenario, Code, Reason);
  finally
    FLock.Leave;
  end;
  Result := Default(TFiscalServiceStatus);
  if Kind = 'paralyzed' then
  begin
    Result.Code := 108;
    Result.Reason := 'Serviço Paralisado Momentaneamente (simulado)';
  end
  else
  begin
    Result.Code := 107;
    Result.Reason := 'Serviço em Operação (simulado)';
  end;
  Result.State := ASettings.State;
  Result.Production := False;
  Result.ReceivedAt := UtcNow;
  Result.AverageSeconds := 1;
end;

function TSimulatedFiscalProvider.BuildNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
  const ARequest: TNfceRequest): TNfceDocument;
begin
  Guard(ASettings);
  Result := FBuilder.BuildNfce(ASettings, ACredentials, ARequest);
end;

function TSimulatedFiscalProvider.TransmitNfce(const ASettings: TFiscalSettings;
  const ACredentials: TFiscalCredentials; const AXml: string): TFiscalReply;
var
  Code: Integer;
  Reason, Kind, Key, Protocol, Body: string;
begin
  Guard(ASettings);
  Result := Default(TFiscalReply);
  Key := KeyOf(AXml);
  Result.AccessKey := Key;
  FLock.Enter;
  try
    Kind := Parse(NextScenario, Code, Reason);
    if Kind = 'reject' then
    begin
      Result.Code := Code;
      Result.Reason := Reason;
    end
    else if Kind = 'deny' then
    begin
      Result.Code := 302;
      Result.Reason := 'Uso Denegado: Irregularidade fiscal do destinatário (simulado)';
    end
    else if Kind = 'paralyzed' then
    begin
      Result.Code := 108;
      Result.Reason := 'Serviço Paralisado Momentaneamente (simulado)';
    end
    else
    begin
      // authorize e duplicate: a nota passa a existir na "SEFAZ".
      if not FAuthorized.TryGetValue(Key, Protocol) then
      begin
        Protocol := NextProtocol;
        FAuthorized.Add(Key, Protocol);
      end;
      if Kind = 'duplicate' then
      begin
        Result.Code := 204;
        Result.Reason := 'Rejeição: Duplicidade de NF-e [chNFe:' + Key + '] (simulado)';
      end
      else
      begin
        Result.Code := 100;
        Result.Reason := 'Autorizado o uso da NF-e (simulado)';
        Result.Protocol := Protocol;
        Result.ReceivedAt := UtcNow;
        Body := AXml;
        if Body.StartsWith('<?xml') then Body := Copy(Body, Pos('?>', Body) + 2, MaxInt);
        Result.Xml := '<nfeProc versao="4.00" xmlns="http://www.portalfiscal.inf.br/nfe">' + Body +
          '<protNFe versao="4.00"><infProt><tpAmb>2</tpAmb><verAplic>SIMULADOR</verAplic><chNFe>' + Key +
          '</chNFe><dhRecbto>' + Result.ReceivedAt + '</dhRecbto><nProt>' + Protocol +
          '</nProt><cStat>100</cStat><xMotivo>' + Result.Reason + '</xMotivo></infProt></protNFe></nfeProc>';
      end;
    end;
  finally
    FLock.Leave;
  end;
end;

function TSimulatedFiscalProvider.ConsultNfce(const ASettings: TFiscalSettings;
  const ACredentials: TFiscalCredentials; const AAccessKey: string): TFiscalReply;
var
  Code: Integer;
  Reason, Protocol: string;
begin
  Guard(ASettings);
  Result := Default(TFiscalReply);
  Result.AccessKey := AAccessKey;
  FLock.Enter;
  try
    Parse(NextScenario, Code, Reason);
    if FCancelled.TryGetValue(AAccessKey, Protocol) then
    begin
      Result.Code := 101;
      Result.Reason := 'Cancelamento de NF-e homologado (simulado)';
      Result.Protocol := Protocol;
    end
    else if FAuthorized.TryGetValue(AAccessKey, Protocol) then
    begin
      Result.Code := 100;
      Result.Reason := 'Autorizado o uso da NF-e (simulado)';
      Result.Protocol := Protocol;
      Result.ReceivedAt := UtcNow;
    end
    else
    begin
      Result.Code := 217;
      Result.Reason := 'Rejeição: NF-e não consta na base de dados da SEFAZ (simulado)';
    end;
  finally
    FLock.Leave;
  end;
end;

function TSimulatedFiscalProvider.CancelNfce(const ASettings: TFiscalSettings;
  const ACredentials: TFiscalCredentials; const AAccessKey, AProtocol, AReason: string): TFiscalReply;
var
  Code: Integer;
  Reason, Kind, Protocol: string;
begin
  Guard(ASettings);
  Result := Default(TFiscalReply);
  Result.AccessKey := AAccessKey;
  FLock.Enter;
  try
    Kind := Parse(NextScenario, Code, Reason);
    if Kind = 'reject' then
    begin
      Result.Code := Code;
      Result.Reason := Reason;
    end
    else if not FAuthorized.ContainsKey(AAccessKey) then
    begin
      Result.Code := 217;
      Result.Reason := 'Rejeição: NF-e não consta na base de dados da SEFAZ (simulado)';
    end
    else
    begin
      Protocol := NextProtocol;
      FCancelled.AddOrSetValue(AAccessKey, Protocol);
      Result.Code := 135;
      Result.Reason := 'Evento registrado e vinculado a NF-e (simulado)';
      Result.Protocol := Protocol;
      Result.ReceivedAt := UtcNow;
      Result.Xml := '<retEvento versao="1.00"><infEvento><cStat>135</cStat><chNFe>' + AAccessKey +
        '</chNFe><tpEvento>110111</tpEvento><nProt>' + Protocol + '</nProt></infEvento></retEvento>';
    end;
  finally
    FLock.Leave;
  end;
end;

function TSimulatedFiscalProvider.InvalidateNfce(const ASettings: TFiscalSettings;
  const ACredentials: TFiscalCredentials; const ACnpj: string; const ASeries, AFirst, ALast: Integer;
  const AReason: string): TFiscalReply;
var
  Code: Integer;
  Reason, Kind: string;
begin
  Guard(ASettings);
  Result := Default(TFiscalReply);
  FLock.Enter;
  try
    Kind := Parse(NextScenario, Code, Reason);
    if Kind = 'reject' then
    begin
      Result.Code := Code;
      Result.Reason := Reason;
    end
    else
    begin
      Result.Code := 102;
      Result.Reason := 'Inutilização de número homologado (simulado)';
      Result.Protocol := NextProtocol;
      Result.ReceivedAt := UtcNow;
      Result.Xml := Format('<retInutNFe versao="4.00"><infInut><cStat>102</cStat><serie>%d</serie>' +
        '<nNFIni>%d</nNFIni><nNFFin>%d</nNFFin><nProt>%s</nProt></infInut></retInutNFe>',
        [ASeries, AFirst, ALast, Result.Protocol]);
    end;
  finally
    FLock.Leave;
  end;
end;

end.
