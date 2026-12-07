unit RhemAliceFood.Api.Core.HttpSys;

// HTTPS nativo do HTTP.sys (ADR-0018, Fase 9.6) sem alterar o fonte fixado do Horse:
//  - AddHttpsListener acrescenta o prefixo https://<host|+>:<porta>/ ao mesmo URL group que o
//    provider do Horse criou para o HTTP (THorseProviderHttpSys.UrlGroupId). As requisições das
//    duas portas caem na mesma fila e no mesmo pipeline. O certificado é associado à porta fora
//    do processo (netsh http add sslcert, feito pelo instalador); sem associação o HTTP.sys
//    aceita o prefixo, mas recusa o handshake TLS.
//  - RequestIsTls lê HTTP_REQUEST.pSslInfo da requisição nativa (não nulo = chegou por TLS).
//    O provider não expõe o ponteiro; ele é lido pelo RTTI do campo privado FRequest de
//    THttpSysRawRequest, que só existe durante o atendimento da requisição.
// Com outro provider (define diferente de HORSE_PROVIDER_HTTPSYS) não há HTTPS nativo:
// AddHttpsListener falha com mensagem clara e RequestIsTls responde False.

interface

uses
  Horse;

// Registra o prefixo HTTPS no URL group ativo. Chame depois que o Horse estiver escutando.
procedure AddHttpsListener(const ABindAddress: string; const APort: Word);
// True quando a requisição chegou por TLS diretamente ao HTTP.sys.
function RequestIsTls(const ARequest: THorseRequest): Boolean;

implementation

uses
  System.SysUtils, System.Rtti
  {$IFDEF HORSE_PROVIDER_HTTPSYS}, Horse.Provider.HttpSys, Horse.Provider.RawInterfaces, Horse.Provider.RawAdapters{$ENDIF};

{$IFDEF HORSE_PROVIDER_HTTPSYS}
var
  RequestFieldOffset: Integer = -1;

function RequestOffset: Integer;
var
  Context: TRttiContext;
  Field: TRttiField;
begin
  if RequestFieldOffset < 0 then
  begin
    Context := TRttiContext.Create;
    try
      Field := Context.GetType(THttpSysRawRequest).GetField('FRequest');
      if Field = nil then
        raise ENotSupportedException.Create('THttpSysRawRequest.FRequest não encontrado (versão do Horse mudou).');
      RequestFieldOffset := Field.Offset;
    finally
      Context.Free;
    end;
  end;
  Result := RequestFieldOffset;
end;

procedure AddHttpsListener(const ABindAddress: string; const APort: Word);
var
  Prefix: string;
  Status: Cardinal;
begin
  if THorseProviderHttpSys.UrlGroupId = 0 then
    raise EInvalidOpException.Create('O HTTP.sys ainda não está escutando.');
  if (ABindAddress = '0.0.0.0') or (ABindAddress = '') then
    Prefix := Format('https://+:%d/', [APort])
  else
    Prefix := Format('https://%s:%d/', [ABindAddress, APort]);
  Status := HttpAddUrlToUrlGroup(THorseProviderHttpSys.UrlGroupId, PWideChar(Prefix), 0, 0);
  if Status <> 0 then
    raise EOSError.CreateFmt('Falha ao registrar %s no HTTP.sys (código %d). Execute o instalador ' +
      '(URL ACL e certificado) ou rode elevado.', [Prefix, Status]);
end;

function RequestIsTls(const ARequest: THorseRequest): Boolean;
var
  Raw: IHorseRawRequest;
  Instance: TObject;
  Native: PHTTP_REQUEST;
begin
  Result := False;
  if not (ARequest.RawWebRequest is TInterfacedWebRequest) then
    Exit;
  Raw := TInterfacedWebRequest(ARequest.RawWebRequest).RawReq;
  if Raw = nil then
    Exit;
  Instance := Raw as TObject;
  if not (Instance is THttpSysRawRequest) then
    Exit;
  Native := PHTTP_REQUEST(PPointer(PByte(Instance) + RequestOffset)^);
  Result := (Native <> nil) and (Native.pSslInfo <> nil);
end;
{$ELSE}
procedure AddHttpsListener(const ABindAddress: string; const APort: Word);
begin
  raise ENotSupportedException.Create('HTTPS nativo exige o provider HTTP.sys (HORSE_PROVIDER_HTTPSYS).');
end;

function RequestIsTls(const ARequest: THorseRequest): Boolean;
begin
  Result := False;
end;
{$ENDIF}

end.
