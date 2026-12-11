unit RhemAliceFood.Desktop.Core.Api;

// Comunicação do administrativo com a API local (nunca com o SQLite).
//  - TApiClient: chamadas JSON autenticadas (token somente em memória).
//  - EApiError: erro da API com código técnico e mensagem em português.
//  - TDesktopSession: usuário logado, empresas/filiais acessíveis e contexto escolhido.
//  - TApiRunner: executa a chamada em outra thread e devolve o resultado na thread
//    da tela. Se a tela for fechada antes, o resultado é descartado com segurança.
//  - IDesktopPage: contrato simples que cada tela (TFrame) implementa.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.ExtCtrls,
  RhemAliceFood.Desktop.Core.Http, RhemAliceFood.Desktop.Core.SessionClient;

type
  EApiError = class(Exception)
  private
    FStatusCode: Integer;
    FCode: string;
  public
    constructor Create(const AStatusCode: Integer; const ACode, ARequestId: string);
    property StatusCode: Integer read FStatusCode;
    property Code: string read FCode;
  end;

  TApiClient = class
  private
    FTransport: IAdminTransport;
    FPort: Integer;
    function Send(const AMethod, APath, AToken, AJson, AIfMatch: string; const AExpected: Integer;
      const AAllowNotFound: Boolean = False): TJSONObject;
  public
    constructor Create(const ATransport: IAdminTransport; const APort: Integer);
    // Endereço do servidor desta estação (estação remota, variável de ambiente ou local com porta).
    function BaseUrl: string;
    // Todas as funções são seguras para uso em thread de trabalho (sem estado mutável).
    function Get(const AToken, APath: string): TJSONObject;
    // Como Get, mas 404 (registro inexistente) devolve nil em vez de exceção: o depurador da IDE
    // não para em consultas que simplesmente não têm dados (caixa fechado, sem parâmetros...).
    function TryGet(const AToken, APath: string): TJSONObject;
    function Post(const AToken, APath: string; const ABody: string): TJSONObject;
    function Put(const AToken, APath: string; const ABody: string; const AVersion: Integer): TJSONObject;
    // POST de ação que responde 200 (fechar, pagar...); If-Match quando AVersion > 0.
    function PostAction(const AToken, APath, ABody: string; const AVersion: Integer): TJSONObject;
    procedure Delete(const AToken, APath: string);
    // Exclusão com If-Match (controle de concorrência dos cadastros).
    procedure DeleteWithVersion(const AToken, APath: string; const AVersion: Integer);
    procedure PutNoContent(const AToken, APath, ABody: string);
    // PUT que cria (AVersion = 0, sem If-Match) ou altera (If-Match com a versão).
    function PutUpsert(const AToken, APath, ABody: string; const AVersion: Integer): TJSONObject;
    function GetBytes(const AToken, APath: string): TBytes;
    // Como GetBytes, mas 404 devolve False (sem exceção).
    function TryGetBytes(const AToken, APath: string; out ABytes: TBytes): Boolean;
  end;

  TDesktopSession = class
  private
    FClient: TApiClient;
    FToken: string;
    FContexts: TJSONObject;
    FCompanyId, FEstablishmentId: string;
  public
    constructor Create(AClient: TApiClient);
    destructor Destroy; override;
    procedure SignedIn(const AToken: string; AContexts: TJSONObject);
    procedure SignedOut;
    function HasPermission(const ACode: string): Boolean;
    function CompanyName: string;
    function EstablishmentName: string;
    procedure SelectContext(const ACompanyId, AEstablishmentId: string);
    property Client: TApiClient read FClient;
    property Token: string read FToken;
    property Contexts: TJSONObject read FContexts;
    property CompanyId: string read FCompanyId;
    property EstablishmentId: string read FEstablishmentId;
  end;

  IDesktopPage = interface
    ['{F6B0D3A2-5C47-4E19-9A8B-2D61E7C4F095}']
    procedure AttachSession(ASession: TDesktopSession);
    // Chamado após login, logout ou troca de empresa/filial.
    procedure SessionChanged;
  end;

  TApiWork = reference to function: TJSONValue;
  TApiDone = reference to procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer);

  TApiThread = class(TThread)
  private
    FWork: TApiWork;
  protected
    procedure Execute; override;
  public
    Result_: TJSONValue;
    Error: string;
    Status: Integer;
    constructor Create(const AWork: TApiWork);
    destructor Destroy; override;
  end;

  TApiRunner = class(TComponent)
  private
    FTimer: TTimer;
    FThread: TApiThread;
    FDone, FNextDone: TApiDone;
    FNextWork: TApiWork;
    FKeepLatest: Boolean;
    procedure Poll(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // Só para consultas: chamada feita durante outra não se perde, a mais recente roda em seguida.
    property KeepLatest: Boolean read FKeepLatest write FKeepLatest;
    // Retorna False se já houver uma chamada em andamento (e KeepLatest desligado).
    function Run(const AWork: TApiWork; const ADone: TApiDone): Boolean;
    function Busy: Boolean;
  end;

function FriendlyError(const ACode: string): string;
function FormatCents(const ACents: Int64): string;
// Data/hora da API (ISO 8601 em UTC) na hora local, como 'dd/mm/aaaa hh:nn'. Texto inválido volta igual.
function LocalDateTimeText(const AIso: string): string;
function ParseCents(const AText: string; out ACents: Int64): Boolean;
function JsonText(const AObject: TJSONObject; const AName: string): string;
function JsonInt(const AObject: TJSONObject; const AName: string; const ADefault: Int64 = 0): Int64;
function JsonBool(const AObject: TJSONObject; const AName: string): Boolean;
// Base64 sem quebras de linha (a API rejeita caracteres fora do alfabeto base64).
function EncodeBase64(const ABytes: TBytes): string;
function DecodeBase64(const AText: string): TBytes;

implementation

uses
  System.StrUtils, System.DateUtils, System.NetEncoding, System.Net.HttpClient, System.Net.URLClient, System.Net.HttpClient.Win;

{ helpers }

function FriendlyError(const ACode: string): string;
var Field: string;
begin
  Field := '';
  if Pos(':', ACode) > 0 then Field := Copy(ACode, Pos(':', ACode) + 1, MaxInt);
  if ACode = 'invalid_session' then Result := 'Sessão expirada ou inválida. Entre novamente na tela Acesso.'
  else if ACode = 'invalid_credentials' then Result := 'Usuário ou senha inválidos.'
  else if ACode = 'permission_denied' then Result := 'Seu perfil não tem permissão para esta operação neste contexto.'
  else if ACode = 'duplicate_record' then Result := 'Já existe um registro com estes dados (código, nome ou vínculo duplicado).'
  else if ACode = 'price_overlap' then Result := 'Já existe preço ativo com vigência sobreposta para este produto e canal.'
  else if ACode = 'version_conflict' then Result := 'O registro foi alterado por outra pessoa. Atualize a lista e tente novamente.'
  else if ACode = 'not_found' then Result := 'Registro não encontrado ou fora do seu escopo de acesso.'
  else if ACode = 'cannot_deactivate_self' then Result := 'Você não pode inativar o próprio usuário.'
  else if ACode = 'last_administrator_binding' then Result := 'Não é possível remover o último administrador da instalação.'
  else if ACode = 'protected_role' then Result := 'O perfil do administrador inicial é protegido e não pode ser alterado.'
  else if ACode = 'too_many_images' then Result := 'O produto já possui o máximo de 5 imagens.'
  else if ACode = 'invalid_image_content' then Result := 'O arquivo não é uma imagem PNG ou JPEG válida (até 4096 x 4096).'
  else if ACode = 'invalid_image_size' then Result := 'A imagem deve ter no máximo 512 KB.'
  else if ACode = 'image_type_mismatch' then Result := 'A extensão do arquivo não corresponde ao conteúdo da imagem.'
  else if ACode.StartsWith('password_must') then Result := 'A senha deve ter pelo menos 6 caracteres.'
  else if ACode.StartsWith('login_must') or (ACode = 'invalid_login_character') then
    Result := 'Login deve ter de 3 a 80 caracteres: letras, números, ponto, hífen ou sublinhado.'
  else if ACode.StartsWith('permission_scope_mismatch') then
    Result := 'A permissão ' + Field + ' não pode ser concedida neste tipo de perfil.'
  else if ACode.StartsWith('required_field') then Result := 'Campo obrigatório não informado: ' + Field + '.'
  else if ACode.StartsWith('invalid_field') then Result := 'Valor inválido no campo: ' + Field + '.'
  else if ACode.StartsWith('inactive_reference') then Result := 'O item selecionado em ' + Field + ' está inativo.'
  else if ACode.StartsWith('invalid_reference') then Result := 'Referência inválida ou de outro escopo: ' + Field + '.'
  else if ACode.StartsWith('fiscal_required') then Result := 'Para emitir NFC-e, informe: ' + Field + '.'
  else if ACode = 'invalid_certificate_password' then Result := 'Senha do certificado incorreta.'
  else if ACode = 'invalid_certificate' then Result := 'O arquivo não é um certificado A1 (.pfx) válido.'
  else if ACode = 'certificate_without_cnpj' then Result := 'O certificado não identifica um CNPJ (padrão ICP-Brasil).'
  else if ACode = 'certificate_document_mismatch' then Result := 'O CNPJ do certificado é diferente do CNPJ da filial.'
  else if ACode = 'certificate_expired' then Result := 'O certificado está vencido.'
  else if ACode = 'if_match_required' then Result := 'Recarregue os parâmetros antes de alterar.'
  else if ACode = 'invalid_cnpj' then Result := 'CNPJ inválido.'
  else if ACode = 'invalid_establishment' then Result := 'Selecione um estabelecimento da empresa do perfil.'
  else if ACode = 'establishment_not_allowed_for_role' then Result := 'Este perfil não é de estabelecimento; não informe filial.'
  else if ACode = 'order_not_closing' then Result := 'A conta do pedido não está fechada (precisa fechar antes de receber).'
  else if ACode = 'order_not_open' then Result := 'O pedido não está aberto.'
  else if ACode = 'required_field:discount_reason' then Result := 'Informe o motivo do desconto.'
  else if ACode = 'cash_not_open' then Result := 'O seu caixa está fechado. Abra o caixa para receber.'
  else if ACode = 'cash_already_open' then Result := 'Você já tem um caixa aberto nesta filial.'
  else if ACode = 'amount_exceeds_balance' then Result := 'Valor acima do que falta pagar (esta forma não dá troco).'
  else if ACode = 'customer_required' then Result := 'Fiado exige um cliente no pedido.'
  else if ACode = 'credit_limit_exceeded' then Result := 'O cliente passou do limite de fiado.'
  else if ACode = 'payment_method_inactive' then Result := 'Forma de pagamento inativa.'
  else if ACode = 'required_field:reference' then Result := 'Esta forma exige a referência (NSU, autorização ou cheque).'
  else if ACode = 'support_unavailable' then
    Result := 'Sem acesso ao suporte agora. Se enviou logs, o pacote ficou na pasta "support" dos dados do servidor.'
  else if ACode = 'service_request_closed' then Result := 'Este chamado já foi resolvido ou cancelado pela mesa.'
  else if ACode = 'card_payment_pending' then Result := 'Há cobrança em andamento na maquininha para esta comanda.'
  else if ACode = 'card_payment_unknown' then Result := 'Há uma cobrança sem resposta nesta comanda. Aguarde o resultado antes de cobrar de novo.'
  else if ACode = 'card_amount_exceeds_balance' then Result := 'O valor ultrapassa o saldo disponível da comanda.'
  else if ACode = 'card_integration_disabled' then Result := 'O pagamento por maquininha está desligado nesta filial.'
  else if ACode = 'card_method_not_integrated' then Result := 'Esta forma de pagamento não usa a maquininha.'
  else if ACode = 'terminal_busy' then Result := 'A maquininha está ocupada.'
  else if ACode = 'card_cancel_unavailable' then Result := 'A cobrança não pode mais ser cancelada. Consulte a situação.'
  else if ACode = 'card_refund_unavailable' then Result := 'Esta transação não pode ser estornada agora.'
  else if ACode = 'card_refund_rejected' then Result := 'O estorno foi recusado.'
  else if ACode = 'card_pix_refund_unsupported' then Result := 'A adquirente não permite estornar este PIX.'
  else if ACode = 'card_no_answer' then Result := 'O provedor não respondeu.'
  else if ACode = 'card_not_received' then Result := 'O provedor não recebeu a cobrança.'
  else if ACode = 'card_credentials_missing' then Result := 'Credenciais do Smart TEF não configuradas.'
  else if ACode = 'card_provider_denied' then Result := 'O Smart TEF recusou as credenciais.'
  else if ACode = 'card_provider_refused' then Result := 'O Smart TEF recusou a cobrança.'
  else if ACode = 'card_terminal_serial_missing' then Result := 'Informe o número de série da maquininha.'
  else if ACode = 'card_amount_below_minimum' then Result := 'O valor mínimo na maquininha é R$ 1,00.'
  else if ACode = 'card_amount_mismatch' then Result := 'O valor confirmado difere do cobrado. Confira antes de lançar.'
  else if ACode = 'card_not_approved' then Result := 'A cobrança não está aprovada.'
  else if ACode = 'simulator_forbidden_in_production' then Result := 'O simulador não é permitido com a NFC-e em produção.'
  else if ACode = 'simulator_action_unavailable' then Result := 'Essa ação não vale para a situação atual.'
  else if ACode = 'cash_card_pending' then Result := 'Há cobrança na maquininha sem desfecho neste caixa. Resolva antes de fechar.'
  else if ACode = 'card_manual_blocked' then Result := 'Esta forma só é recebida pela maquininha nesta filial.'
  else if ACode = 'card_refund_table_busy' then Result := 'A mesa já tem outro pedido aberto; encerre-o antes de estornar.'
  else if ACode = 'card_refund_fiscal_pending' then Result := 'Falta cancelar a NFC-e deste estorno.'
  else if ACode = 'nothing_to_send' then
    Result := 'Não há itens pendentes: os itens do tablet já foram enviados à produção automaticamente.'
  else Result := 'A API recusou a operação: ' + ACode + '.';
end;

function LocalDateTimeText(const AIso: string): string;
var
  Value: TDateTime;
begin
  if (AIso <> '') and TryISO8601ToDate(AIso, Value, False) then
    Result := FormatDateTime('dd/mm/yyyy hh:nn', Value)
  else
    Result := AIso;
end;

function FormatCents(const ACents: Int64): string;
begin
  Result := Format('%d,%.2d', [ACents div 100, Abs(ACents mod 100)]);
end;

function ParseCents(const AText: string; out ACents: Int64): Boolean;
var Text, IntPart, FracPart: string; P: Integer; Whole: Int64;
begin
  // Aceita "12", "12,5", "12,50" e "1.234,56". Nunca usa ponto flutuante.
  Text := Trim(StringReplace(Trim(AText), 'R$', '', []));
  Text := StringReplace(Text, '.', '', [rfReplaceAll]);
  P := Pos(',', Text);
  if P > 0 then begin IntPart := Copy(Text, 1, P - 1); FracPart := Copy(Text, P + 1, MaxInt); end
  else begin IntPart := Text; FracPart := ''; end;
  if Length(FracPart) = 1 then FracPart := FracPart + '0';
  if FracPart = '' then FracPart := '00';
  Result := (IntPart <> '') and (Length(FracPart) = 2) and (Length(IntPart) <= 9) and
    TryStrToInt64(IntPart, Whole) and (Whole >= 0) and
    CharInSet(FracPart[1], ['0'..'9']) and CharInSet(FracPart[2], ['0'..'9']);
  if Result then ACents := Whole * 100 + StrToInt(FracPart);
end;

function JsonText(const AObject: TJSONObject; const AName: string): string;
var Value: TJSONValue;
begin
  Value := AObject.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then Result := ''
  else Result := Value.Value;
end;

function JsonInt(const AObject: TJSONObject; const AName: string; const ADefault: Int64): Int64;
var Value: TJSONValue;
begin
  Value := AObject.GetValue(AName);
  if Value is TJSONNumber then Result := TJSONNumber(Value).AsInt64 else Result := ADefault;
end;

function JsonBool(const AObject: TJSONObject; const AName: string): Boolean;
var Value: TJSONValue;
begin
  Value := AObject.GetValue(AName);
  Result := (Value is TJSONBool) and TJSONBool(Value).AsBoolean;
end;

function EncodeBase64(const ABytes: TBytes): string;
var Encoding: TBase64Encoding;
begin
  Encoding := TBase64Encoding.Create(0);
  try Result := Encoding.EncodeBytesToString(ABytes); finally Encoding.Free; end;
end;

function DecodeBase64(const AText: string): TBytes;
var Encoding: TBase64Encoding;
begin
  Encoding := TBase64Encoding.Create(0);
  try Result := Encoding.DecodeStringToBytes(AText); finally Encoding.Free; end;
end;

{ EApiError }

constructor EApiError.Create(const AStatusCode: Integer; const ACode, ARequestId: string);
begin
  FStatusCode := AStatusCode; FCode := ACode;
  inherited Create(FriendlyError(ACode));
end;

{ TApiClient }

constructor TApiClient.Create(const ATransport: IAdminTransport; const APort: Integer);
begin
  inherited Create;
  if ATransport = nil then raise EArgumentNilException.Create('ATransport');
  FTransport := ATransport; FPort := APort;
end;

function TApiClient.Send(const AMethod, APath, AToken, AJson, AIfMatch: string;
  const AExpected: Integer; const AAllowNotFound: Boolean): TJSONObject;
var Request: TAdminRequest; Response: THttpResult; Value: TJSONValue; Code: string;
begin
  Request := Default(TAdminRequest);
  Request.Method := AMethod; Request.Path := APath; Request.Token := AToken;
  Request.Json := AJson; Request.IfMatch := AIfMatch;
  Response := FTransport.Send(Request);
  Value := nil;
  if Response.Content <> '' then Value := TJSONObject.ParseJSONValue(Response.Content);
  if AAllowNotFound and (Response.StatusCode = 404) then
  begin
    Value.Free;
    Exit(nil);
  end;
  if Response.StatusCode <> AExpected then
  begin
    Code := 'http_' + IntToStr(Response.StatusCode);
    if (Value is TJSONObject) and (JsonText(TJSONObject(Value), 'error') <> '') then
      Code := JsonText(TJSONObject(Value), 'error');
    Value.Free;
    raise EApiError.Create(Response.StatusCode, Code, Response.RequestId);
  end;
  if AExpected = 204 then begin Value.Free; Exit(nil); end;
  if not (Value is TJSONObject) then
  begin
    Value.Free;
    raise EApiError.Create(Response.StatusCode, 'invalid_response', Response.RequestId);
  end;
  Result := TJSONObject(Value);
end;

function TApiClient.Get(const AToken, APath: string): TJSONObject;
begin
  Result := Send('GET', APath, AToken, '', '', 200);
end;

function TApiClient.TryGet(const AToken, APath: string): TJSONObject;
begin
  Result := Send('GET', APath, AToken, '', '', 200, True);
end;

function TApiClient.BaseUrl: string;
begin
  Result := ApiBaseUrl(FPort);
end;

function TApiClient.Post(const AToken, APath: string; const ABody: string): TJSONObject;
begin
  Result := Send('POST', APath, AToken, ABody, '', 201);
end;

function TApiClient.Put(const AToken, APath: string; const ABody: string; const AVersion: Integer): TJSONObject;
begin
  Result := Send('PUT', APath, AToken, ABody, '"' + IntToStr(AVersion) + '"', 200);
end;

function TApiClient.PostAction(const AToken, APath, ABody: string; const AVersion: Integer): TJSONObject;
var IfMatch: string;
begin
  IfMatch := '';
  if AVersion > 0 then IfMatch := '"' + IntToStr(AVersion) + '"';
  Result := Send('POST', APath, AToken, ABody, IfMatch, 200);
end;

procedure TApiClient.Delete(const AToken, APath: string);
begin
  Send('DELETE', APath, AToken, '', '', 204);
end;

procedure TApiClient.DeleteWithVersion(const AToken, APath: string; const AVersion: Integer);
var IfMatch: string;
begin
  IfMatch := '';
  if AVersion > 0 then IfMatch := '"' + IntToStr(AVersion) + '"';
  Send('DELETE', APath, AToken, '', IfMatch, 204);
end;

procedure TApiClient.PutNoContent(const AToken, APath, ABody: string);
begin
  Send('PUT', APath, AToken, ABody, '', 204);
end;

function TApiClient.PutUpsert(const AToken, APath, ABody: string; const AVersion: Integer): TJSONObject;
begin
  if AVersion = 0 then Result := Send('PUT', APath, AToken, ABody, '', 200)
  else Result := Put(AToken, APath, ABody, AVersion);
end;

function TApiClient.GetBytes(const AToken, APath: string): TBytes;
var Client: THTTPClient; Response: IHTTPResponse; Stream: TBytesStream;
begin
  if not APath.StartsWith('/v1/') then raise EArgumentException.Create('Caminho de API inválido.');
  Client := THTTPClient.Create;
  Stream := TBytesStream.Create;
  try
    Client.ConnectionTimeout := 2000; Client.ResponseTimeout := 5000;
    Client.HandleRedirects := False; Client.ProxySettings := TProxySettings.Create('', 0);
    Response := Client.Get(ApiBaseUrl(FPort) + APath, Stream,
      [TNameValuePair.Create('Authorization', 'Bearer ' + AToken)]);
    if Response.StatusCode <> 200 then
      raise EApiError.Create(Response.StatusCode, 'http_' + IntToStr(Response.StatusCode), '');
    Result := Copy(Stream.Bytes, 0, Stream.Size);
  finally
    Stream.Free; Client.Free;
  end;
end;

function TApiClient.TryGetBytes(const AToken, APath: string; out ABytes: TBytes): Boolean;
var Client: THTTPClient; Response: IHTTPResponse; Stream: TBytesStream;
begin
  if not APath.StartsWith('/v1/') then raise EArgumentException.Create('Caminho de API inválido.');
  Client := THTTPClient.Create;
  Stream := TBytesStream.Create;
  try
    Client.ConnectionTimeout := 2000; Client.ResponseTimeout := 5000;
    Client.HandleRedirects := False; Client.ProxySettings := TProxySettings.Create('', 0);
    Response := Client.Get(ApiBaseUrl(FPort) + APath, Stream,
      [TNameValuePair.Create('Authorization', 'Bearer ' + AToken)]);
    Result := Response.StatusCode <> 404;
    if not Result then
    begin
      ABytes := nil;
      Exit;
    end;
    if Response.StatusCode <> 200 then
      raise EApiError.Create(Response.StatusCode, 'http_' + IntToStr(Response.StatusCode), '');
    ABytes := Copy(Stream.Bytes, 0, Stream.Size);
  finally
    Stream.Free; Client.Free;
  end;
end;

{ TDesktopSession }

constructor TDesktopSession.Create(AClient: TApiClient);
begin
  inherited Create;
  FClient := AClient;
end;

destructor TDesktopSession.Destroy;
begin
  FContexts.Free;
  FClient.Free;
  FToken := '';
  inherited;
end;

procedure TDesktopSession.SignedIn(const AToken: string; AContexts: TJSONObject);
var Companies: TJSONArray; First: TJSONObject; Units: TJSONArray;
begin
  FContexts.Free;
  FToken := AToken; FContexts := AContexts;
  FCompanyId := ''; FEstablishmentId := '';
  // Contexto inicial: primeira empresa e primeira filial acessíveis.
  Companies := FContexts.GetValue('companies') as TJSONArray;
  if (Companies <> nil) and (Companies.Count > 0) then
  begin
    First := Companies.Items[0] as TJSONObject;
    FCompanyId := JsonText(First, 'id');
    Units := First.GetValue('establishments') as TJSONArray;
    if (Units <> nil) and (Units.Count > 0) then
      FEstablishmentId := JsonText(Units.Items[0] as TJSONObject, 'id');
  end;
end;

procedure TDesktopSession.SignedOut;
begin
  FToken := '';
  FreeAndNil(FContexts);
  FCompanyId := ''; FEstablishmentId := '';
end;

function TDesktopSession.HasPermission(const ACode: string): Boolean;
var Items: TJSONArray; Item: TJSONValue;
begin
  Result := False;
  if FContexts = nil then Exit;
  Items := FContexts.GetValue('permissions') as TJSONArray;
  if Items <> nil then
    for Item in Items do
      if Item.Value = ACode then Exit(True);
end;

function FindNamed(const AItems: TJSONArray; const AId: string): TJSONObject;
var Item: TJSONValue;
begin
  Result := nil;
  if AItems <> nil then
    for Item in AItems do
      if JsonText(Item as TJSONObject, 'id') = AId then Exit(Item as TJSONObject);
end;

function TDesktopSession.CompanyName: string;
var Company: TJSONObject;
begin
  Result := '';
  if FContexts = nil then Exit;
  Company := FindNamed(FContexts.GetValue('companies') as TJSONArray, FCompanyId);
  if Company <> nil then Result := JsonText(Company, 'name');
end;

function TDesktopSession.EstablishmentName: string;
var Company, Unit_: TJSONObject;
begin
  Result := '';
  if FContexts = nil then Exit;
  Company := FindNamed(FContexts.GetValue('companies') as TJSONArray, FCompanyId);
  if Company = nil then Exit;
  Unit_ := FindNamed(Company.GetValue('establishments') as TJSONArray, FEstablishmentId);
  if Unit_ <> nil then Result := JsonText(Unit_, 'name');
end;

procedure TDesktopSession.SelectContext(const ACompanyId, AEstablishmentId: string);
begin
  FCompanyId := ACompanyId; FEstablishmentId := AEstablishmentId;
end;

{ TApiThread }

constructor TApiThread.Create(const AWork: TApiWork);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FWork := AWork;
end;

destructor TApiThread.Destroy;
begin
  Result_.Free;
  inherited;
end;

procedure TApiThread.Execute;
begin
  try
    Result_ := FWork();
  except
    on E: EApiError do begin Error := E.Message; Status := E.StatusCode; end;
    on E: EAdminApiError do begin Error := E.Message; Status := E.StatusCode; end;
    on E: Exception do Error := 'Falha de comunicação com o ' + ApiServerDescription + ': ' + E.Message +
      '. Se esta estação usa o servidor de outro computador, confira o endereço em "Configurar estação" (tela de acesso).';
  end;
end;

{ TApiRunner }

constructor TApiRunner.Create(AOwner: TComponent);
begin
  inherited;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False; FTimer.Interval := 50; FTimer.OnTimer := Poll;
end;

destructor TApiRunner.Destroy;
begin
  FTimer.Enabled := False;
  FDone := nil; // a tela está sendo destruída: o resultado é descartado
  if FThread <> nil then
  begin
    FThread.WaitFor;
    FreeAndNil(FThread);
  end;
  inherited;
end;

function TApiRunner.Busy: Boolean;
begin
  Result := FThread <> nil;
end;

function TApiRunner.Run(const AWork: TApiWork; const ADone: TApiDone): Boolean;
begin
  if FThread <> nil then
  begin
    if FKeepLatest then
    begin
      // Trocar de filial no meio de uma carga deixava os combos com os dados da anterior.
      FNextWork := AWork;
      FNextDone := ADone;
    end;
    Exit(FKeepLatest);
  end;
  Result := True;
  FDone := ADone;
  FThread := TApiThread.Create(AWork);
  FThread.Start;
  FTimer.Enabled := True;
end;

procedure TApiRunner.Poll(Sender: TObject);
var Thread: TApiThread; Done, NextDone: TApiDone; NextWork: TApiWork;
begin
  if (FThread = nil) or not FThread.Finished then Exit;
  FTimer.Enabled := False;
  Thread := FThread; FThread := nil;
  Done := FDone; FDone := nil;
  try
    Thread.WaitFor;
    if Assigned(Done) then Done(Thread.Result_, Thread.Error, Thread.Status);
  finally
    Thread.Free; // libera também o JSON de resultado
    if Assigned(FNextWork) then
    begin
      NextWork := FNextWork; FNextWork := nil;
      NextDone := FNextDone; FNextDone := nil;
      Run(NextWork, NextDone);
    end;
  end;
end;

end.
