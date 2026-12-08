unit RhemAliceFood.Infrastructure.Fiscal.Acbr;

// Provider fiscal com o ACBr (ADR-0017): NFC-e modelo 65, layout 4.00, criptografia nativa do
// Windows (WinCrypt + WinHTTP + MSXML), sem OpenSSL. Um componente ACBr por chamada (thread
// segura). O certificado A1 é carregado da memória (DadosPFX): nunca é gravado em disco nem
// instalado no repositório do Windows. Nada é salvo pelo ACBr (Salvar = False); o XML que
// precisar ser guardado é persistido pelo serviço, no banco.
//
// Fase 8: a montagem segue AlimentarNFCe do exemplo oficial (r49437). O envio é síncrono (uma
// nota por lote). Falha de comunicação vira EFiscalProviderUnavailable; resposta da SEFAZ
// (autorizada, rejeitada, denegada, duplicidade) volta em TFiscalReply para o serviço decidir.

interface

uses
  System.SysUtils, RhemAliceFood.Domain.Fiscal.Settings,
  RhemAliceFood.Application.Fiscal.SettingsPorts;

type
  TAcbrFiscalProvider = class(TInterfacedObject, IFiscalProvider)
  private
    FSchemasDir: string;
    FTimeoutMs: Integer;
  public
    // ASchemasDir: pasta com os XSD da NF-e (build: <saida>\fiscal\schemas\NFe).
    constructor Create(const ASchemasDir: string; const ATimeoutMs: Integer = 15000);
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
  System.DateUtils, Winapi.Windows, Winapi.ActiveX, ACBrNFe, ACBrDFeSSL, ACBrDFeUtil, ACBrUtil.Base,
  ACBrDFe.Conversao, ACBrNFe.Conversao, ACBrNFe.Classes, ACBrNFe.EventoClass;

// tBand da NF-e a partir do nome da bandeira informado pelo provedor.
function BrandCode(const ABrand: string): string;
var
  Name: string;
begin
  Name := UpperCase(ABrand);
  if Name.Contains('VISA') then Result := '01'
  else if Name.Contains('MASTER') then Result := '02'
  else if Name.Contains('AMEX') or Name.Contains('AMERICAN') then Result := '03'
  else if Name.Contains('SOROCRED') then Result := '04'
  else if Name.Contains('DINERS') then Result := '05'
  else if Name.Contains('ELO') then Result := '06'
  else if Name.Contains('HIPER') then Result := '07'
  else Result := '99';
end;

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

function OneLine(const AText: string): string;
begin
  // Só o início: em erro HTTP a SEFAZ devolve uma página HTML inteira.
  Result := Copy(StringReplace(StringReplace(AText, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]), 1, 400);
end;

function Money(const ACents: Int64): Currency;
begin
  Result := ACents / 100;
end;

function OnlyDigits(const AText: string): string;
var C: Char;
begin
  Result := '';
  for C in AText do
    if CharInSet(C, ['0'..'9']) then Result := Result + C;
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
          raise EFiscalProviderUnavailable.Create(OneLine(E.ClassName + ': ' + E.Message));
      end;
    finally
      Nfe.Free;
    end;
  finally
    Com.Leave;
  end;
end;

function TAcbrFiscalProvider.BuildNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
  const ARequest: TNfceRequest): TNfceDocument;
var
  Com: TComScope;
  Nfe: TACBrNFe;
  Ok, Simples: Boolean;
  Item: TNfceItem;
  Payment: TNfcePayment;
  Index: Integer;
  Base, IcmsBase, IcmsTotal, PisTotal, CofinsTotal: Currency;
begin
  Result := Default(TNfceDocument);
  Com := TComScope.Enter;
  try
    Nfe := nil;
    try
      try
        Nfe := NewNfe(ASettings, ACredentials, FSchemasDir, FTimeoutMs);
        if ARequest.Contingency then
          Nfe.Configuracoes.Geral.FormaEmissao := teOffLine;
        Simples := ASettings.TaxRegime in [1, 4];
        IcmsBase := 0; IcmsTotal := 0; PisTotal := 0; CofinsTotal := 0;
        with Nfe.NotasFiscais.Add.NFe do
        begin
          Ide.cUF := UFparaCodigoUF(ASettings.State);
          Ide.natOp := 'VENDA';
          Ide.indPag := ipVista;
          Ide.modelo := 65;
          Ide.serie := ARequest.Series;
          Ide.nNF := ARequest.Number;
          Ide.cNF := GerarCodigoDFe(ARequest.Number);
          Ide.dEmi := ARequest.IssuedAt;
          Ide.tpNF := tnSaida;
          Ide.idDest := doInterna;
          Ide.tpAmb := Nfe.Configuracoes.WebServices.Ambiente;
          Ide.cMunFG := StrToInt(ASettings.CityCode);
          Ide.tpImp := tiNFCe;
          Ide.finNFe := fnNormal;
          Ide.indFinal := cfConsumidorFinal;
          if ARequest.HomeDelivery then Ide.indPres := pcEntregaDomicilio else Ide.indPres := pcPresencial;
          Ide.indIntermed := iiSemOperacao;
          Ide.procEmi := peAplicativoContribuinte;
          Ide.verProc := 'RhemAlice-Food';
          if ARequest.Contingency then
          begin
            Ide.tpEmis := teOffLine;
            Ide.dhCont := ARequest.ContingencyAt;
            Ide.xJust := ARequest.ContingencyReason;
          end
          else
            Ide.tpEmis := teNormal;

          Emit.CNPJCPF := ARequest.Cnpj;
          Emit.IE := ASettings.StateRegistration;
          Emit.xNome := ASettings.LegalName;
          Emit.xFant := ASettings.TradeName;
          Emit.EnderEmit.fone := ASettings.Phone;
          Emit.EnderEmit.CEP := StrToIntDef(ASettings.ZipCode, 0);
          Emit.EnderEmit.xLgr := ASettings.Street;
          Emit.EnderEmit.nro := ASettings.StreetNumber;
          Emit.EnderEmit.xCpl := ASettings.Complement;
          Emit.EnderEmit.xBairro := ASettings.District;
          Emit.EnderEmit.cMun := StrToInt(ASettings.CityCode);
          Emit.EnderEmit.xMun := ASettings.City;
          Emit.EnderEmit.UF := ASettings.State;
          Emit.EnderEmit.cPais := 1058;
          Emit.EnderEmit.xPais := 'BRASIL';
          Emit.CRT := StrToCRT(Ok, IntToStr(ASettings.TaxRegime));

          if ARequest.CustomerDocument <> '' then
          begin
            Dest.CNPJCPF := ARequest.CustomerDocument;
            Dest.indIEDest := inNaoContribuinte;
          end;

          Index := 0;
          for Item in ARequest.Items do
          begin
            Inc(Index);
            with Det.New do
            begin
              Prod.nItem := Index;
              Prod.cProd := Item.Code;
              Prod.cEAN := 'SEM GTIN';
              Prod.xProd := Item.Description;
              Prod.NCM := Item.Ncm;
              Prod.CEST := Item.Cest;
              Prod.CFOP := Item.Cfop;
              Prod.uCom := Item.UnitCode;
              Prod.qCom := Item.Quantity;
              Prod.vUnCom := Item.UnitPriceCents / 100;
              Prod.vProd := Money(Item.TotalCents);
              Prod.cEANTrib := 'SEM GTIN';
              Prod.uTrib := Item.UnitCode;
              Prod.qTrib := Item.Quantity;
              Prod.vUnTrib := Item.UnitPriceCents / 100;
              Prod.vDesc := Money(Item.DiscountCents);
              Prod.vOutro := Money(Item.OtherCents);
              Prod.IndTot := itSomaTotalNFe;
              Base := Money(Item.TotalCents - Item.DiscountCents + Item.OtherCents);
              with Imposto do
              begin
                ICMS.orig := StrToOrig(Item.Origin);
                if Simples then
                  ICMS.CSOSN := StrToCSOSNIcms(Item.IcmsCst)
                else
                begin
                  ICMS.CST := StrToCSTICMS(Item.IcmsCst);
                  if (Item.IcmsRateBps > 0) and (ICMS.CST in [cst00, cst20, cst90]) then
                  begin
                    ICMS.modBC := dbiValorOperacao;
                    ICMS.vBC := Base;
                    ICMS.pICMS := Item.IcmsRateBps / 100;
                    ICMS.vICMS := Round(Base * Item.IcmsRateBps) / 10000;
                    IcmsBase := IcmsBase + ICMS.vBC;
                    IcmsTotal := IcmsTotal + ICMS.vICMS;
                  end;
                end;
                PIS.CST := StrToCSTPIS(Item.PisCst);
                if Item.PisRateBps > 0 then
                begin
                  PIS.vBC := Base;
                  PIS.pPIS := Item.PisRateBps / 100;
                  PIS.vPIS := Round(Base * Item.PisRateBps) / 10000;
                  PisTotal := PisTotal + PIS.vPIS;
                end;
                COFINS.CST := StrToCSTCOFINS(Item.CofinsCst);
                if Item.CofinsRateBps > 0 then
                begin
                  COFINS.vBC := Base;
                  COFINS.pCOFINS := Item.CofinsRateBps / 100;
                  COFINS.vCOFINS := Round(Base * Item.CofinsRateBps) / 10000;
                  CofinsTotal := CofinsTotal + COFINS.vCOFINS;
                end;
              end;
            end;
          end;

          Total.ICMSTot.vBC := IcmsBase;
          Total.ICMSTot.vICMS := IcmsTotal;
          Total.ICMSTot.vProd := Money(ARequest.ProductsCents);
          Total.ICMSTot.vDesc := Money(ARequest.DiscountCents);
          Total.ICMSTot.vOutro := Money(ARequest.OtherCents);
          Total.ICMSTot.vPIS := PisTotal;
          Total.ICMSTot.vCOFINS := CofinsTotal;
          Total.ICMSTot.vNF := Money(ARequest.TotalCents);
          Transp.modFrete := mfSemFrete;
          for Payment in ARequest.Payments do
            with pag.New do
            begin
              tPag := StrToFormaPagamento(Ok, Payment.FiscalCode);
              if Payment.FiscalCode = '99' then xPag := Copy(Payment.Description, 1, 60);
              vPag := Money(Payment.AmountCents);
              if Payment.Integrated then
              begin
                tpIntegra := tiPagIntegrado;
                CNPJ := OnlyDigits(Payment.AcquirerDocument);
                tBand := StrToBandeiraCartao(Ok, BrandCode(Payment.Brand));
                cAut := Copy(Payment.Authorization, 1, 128);
              end;
            end;
          pag.vTroco := Money(ARequest.ChangeCents);
          InfAdic.infCpl := ARequest.AdditionalInfo;
        end;
        Nfe.NotasFiscais.Assinar;
        Nfe.NotasFiscais.Validar;
        Result.AccessKey := OnlyDigits(Nfe.NotasFiscais[0].NFe.infNFe.ID);
        Result.Xml := Nfe.NotasFiscais[0].XMLAssinado;
        Result.QrCode := Nfe.NotasFiscais[0].NFe.infNFeSupl.qrCode;
        Result.ConsultUrl := Nfe.NotasFiscais[0].NFe.infNFeSupl.urlChave;
      except
        on E: EFiscalProviderUnavailable do raise;
        on E: Exception do
          raise EFiscalBuildFailed.Create(OneLine(E.Message));
      end;
    finally
      Nfe.Free;
    end;
  finally
    Com.Leave;
  end;
end;

function TAcbrFiscalProvider.TransmitNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
  const AXml: string): TFiscalReply;
var
  Com: TComScope;
  Nfe: TACBrNFe;
begin
  Result := Default(TFiscalReply);
  Com := TComScope.Enter;
  try
    Nfe := NewNfe(ASettings, ACredentials, FSchemasDir, FTimeoutMs);
    try
      Nfe.NotasFiscais.LoadFromString(AXml);
      Result.AccessKey := OnlyDigits(Nfe.NotasFiscais[0].NFe.infNFe.ID);
      try
        Nfe.Enviar(1, False, True);
      except
        on E: Exception do
          // Rejeição também levanta exceção no ACBr: com cStat é resposta da SEFAZ, sem é rede.
          if Nfe.WebServices.Enviar.cStat = 0 then
            raise EFiscalProviderUnavailable.Create(OneLine(E.ClassName + ': ' + E.Message));
      end;
      Result.Code := Nfe.WebServices.Enviar.cStat;
      Result.Reason := Nfe.WebServices.Enviar.xMotivo;
      if Nfe.NotasFiscais[0].NFe.procNFe.cStat > 0 then
      begin
        Result.Code := Nfe.NotasFiscais[0].NFe.procNFe.cStat;
        Result.Reason := Nfe.NotasFiscais[0].NFe.procNFe.xMotivo;
      end;
      Result.Protocol := Nfe.NotasFiscais[0].NFe.procNFe.nProt;
      Result.ReceivedAt := IsoOrEmpty(Nfe.NotasFiscais[0].NFe.procNFe.dhRecbto);
      if Result.Protocol <> '' then
        Result.Xml := Nfe.NotasFiscais[0].XMLOriginal
      else
        Result.Xml := Nfe.WebServices.Enviar.RetWS;
    finally
      Nfe.Free;
    end;
  finally
    Com.Leave;
  end;
end;

function TAcbrFiscalProvider.ConsultNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
  const AAccessKey: string): TFiscalReply;
var
  Com: TComScope;
  Nfe: TACBrNFe;
begin
  Result := Default(TFiscalReply);
  Result.AccessKey := AAccessKey;
  Com := TComScope.Enter;
  try
    Nfe := NewNfe(ASettings, ACredentials, FSchemasDir, FTimeoutMs);
    try
      Nfe.WebServices.Consulta.NFeChave := AAccessKey;
      try
        Nfe.WebServices.Consulta.Executar;
      except
        on E: Exception do
          if Nfe.WebServices.Consulta.cStat = 0 then
            raise EFiscalProviderUnavailable.Create(OneLine(E.ClassName + ': ' + E.Message));
      end;
      Result.Code := Nfe.WebServices.Consulta.cStat;
      Result.Reason := Nfe.WebServices.Consulta.xMotivo;
      Result.Xml := Nfe.WebServices.Consulta.RetWS;
      if Nfe.WebServices.Consulta.protNFe.nProt <> '' then
      begin
        Result.Protocol := Nfe.WebServices.Consulta.protNFe.nProt;
        Result.ReceivedAt := IsoOrEmpty(Nfe.WebServices.Consulta.protNFe.dhRecbto);
        if Nfe.WebServices.Consulta.protNFe.cStat > 0 then
        begin
          Result.Code := Nfe.WebServices.Consulta.protNFe.cStat;
          Result.Reason := Nfe.WebServices.Consulta.protNFe.xMotivo;
        end;
      end;
      // Como no gb_dfe: evento de cancelamento homologado na resposta = nota cancelada (101).
      if Pos('<tpEvento>110111</tpEvento>', Nfe.WebServices.Consulta.RetWS) > 0 then
        Result.Code := 101;
    finally
      Nfe.Free;
    end;
  finally
    Com.Leave;
  end;
end;

function TAcbrFiscalProvider.CancelNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
  const AAccessKey, AProtocol, AReason: string): TFiscalReply;
var
  Com: TComScope;
  Nfe: TACBrNFe;
begin
  Result := Default(TFiscalReply);
  Result.AccessKey := AAccessKey;
  Com := TComScope.Enter;
  try
    Nfe := NewNfe(ASettings, ACredentials, FSchemasDir, FTimeoutMs);
    try
      Nfe.EventoNFe.Evento.Clear;
      with Nfe.EventoNFe.Evento.New do
      begin
        InfEvento.chNFe := AAccessKey;
        InfEvento.CNPJ := Copy(AAccessKey, 7, 14);
        InfEvento.dhEvento := Now;
        InfEvento.tpEvento := teCancelamento;
        InfEvento.nSeqEvento := 1;
        InfEvento.detEvento.nProt := AProtocol;
        InfEvento.detEvento.xJust := AReason;
      end;
      try
        Nfe.EnviarEvento(1);
      except
        on E: Exception do
          if (Nfe.WebServices.EnvEvento.EventoRetorno.retEvento.Count = 0) then
            raise EFiscalProviderUnavailable.Create(OneLine(E.ClassName + ': ' + E.Message));
      end;
      if Nfe.WebServices.EnvEvento.EventoRetorno.retEvento.Count > 0 then
        with Nfe.WebServices.EnvEvento.EventoRetorno.retEvento.Items[0].RetInfEvento do
        begin
          Result.Code := cStat;
          Result.Reason := xMotivo;
          Result.Protocol := nProt;
          Result.ReceivedAt := IsoOrEmpty(dhRegEvento);
          Result.Xml := string(XML);
        end;
    finally
      Nfe.Free;
    end;
  finally
    Com.Leave;
  end;
end;

function TAcbrFiscalProvider.InvalidateNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
  const ACnpj: string; const ASeries, AFirst, ALast: Integer; const AReason: string): TFiscalReply;
var
  Com: TComScope;
  Nfe: TACBrNFe;
begin
  Result := Default(TFiscalReply);
  Com := TComScope.Enter;
  try
    Nfe := NewNfe(ASettings, ACredentials, FSchemasDir, FTimeoutMs);
    try
      try
        Nfe.WebServices.Inutiliza(ACnpj, AReason, YearOf(Now) mod 100, 65, ASeries, AFirst, ALast);
      except
        on E: Exception do
          if Nfe.WebServices.Inutilizacao.cStat = 0 then
            raise EFiscalProviderUnavailable.Create(OneLine(E.ClassName + ': ' + E.Message));
      end;
      Result.Code := Nfe.WebServices.Inutilizacao.cStat;
      Result.Reason := Nfe.WebServices.Inutilizacao.xMotivo;
      Result.Protocol := Nfe.WebServices.Inutilizacao.Protocolo;
      Result.ReceivedAt := IsoOrEmpty(Nfe.WebServices.Inutilizacao.dhRecbto);
      Result.Xml := Nfe.WebServices.Inutilizacao.XML_ProcInutNFe;
    finally
      Nfe.Free;
    end;
  finally
    Com.Leave;
  end;
end;

end.
