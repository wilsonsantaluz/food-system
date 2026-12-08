unit RhemAliceFood.Infrastructure.Operations.Support;

// Cliente do serviço de suporte (src/support-service). A instalação se identifica por um
// segredo próprio em <DataDir>\support.key e só enxerga os próprios chamados. O pacote de
// diagnóstico leva logs recentes e dados da máquina; nunca o banco, a configuração ou segredos.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Application.Operations.Ports;

type
  TSupportContext = record
    DataDirectory: string;
    LogDirectory: string;
  end;

  TRemoteSupportDesk = class(TSupportDesk)
  private
    function Request(const AMethod, APath, ABody: string): TJSONObject;
  public
    function Tickets: TJSONObject; override;
    function Open(const AAuthor: string; const ATicket: TJSONObject): TJSONObject; override;
    function Reply(const ATicketId: Integer; const AAuthor, ABody: string): TJSONObject; override;
  end;

// Mascara senhas e tokens antes de qualquer log sair da máquina.
function RedactSecrets(const AText: string): string;

var
  // Definido pelo Composition Root.
  SupportContext: TSupportContext;

implementation

uses
  System.Classes, System.IOUtils, System.Zip, System.NetEncoding, System.RegularExpressions,
  System.Net.HttpClient, System.Net.URLClient;

const
  DefaultSupportUrl = 'https://santaluz.ddns.net/rhemalice-food/suporte';
  LogDays = 5;
  MaxLogBytes = 2 * 1024 * 1024; // por arquivo: o final é o que interessa

function RedactSecrets(const AText: string): string;
begin
  Result := TRegEx.Replace(AText, '(?i)(bearer\s+)[A-Za-z0-9._~+/=\-]+', '$1***');
  Result := TRegEx.Replace(Result,
    '(?i)((?:password|senha|passwd|pwd|token|secret|pin|authorization)["'']?\s*[=:]\s*["'']?)(?!bearer)[^\s"'',;&]+',
    '$1***');
end;

function SupportUrl: string;
begin
  Result := GetEnvironmentVariable('RHEMALICE_FOOD_SUPPORT_URL');
  if Result = '' then
    Result := DefaultSupportUrl;
end;

function InstallKey: string;
var
  FileName: string;
begin
  FileName := TPath.Combine(SupportContext.DataDirectory, 'support.key');
  if TFile.Exists(FileName) then
    Exit(Trim(TFile.ReadAllText(FileName)));
  // Dois GUIDs: 64 caracteres aleatórios.
  Result := (TGUID.NewGuid.ToString + TGUID.NewGuid.ToString).Replace('{', '').Replace('}', '').Replace('-', '');
  TFile.WriteAllText(FileName, Result);
end;

function InstalledVersion: string;
var
  FileName: string;
begin
  Result := '';
  FileName := ExtractFilePath(ParamStr(0)) + 'version.txt';
  if TFile.Exists(FileName) then
    Result := Trim(TFile.ReadAllText(FileName));
end;

// Lê um log que pode estar aberto para escrita e devolve no máximo o trecho final.
function LogTail(const AFileName: string): string;
var
  Stream: TFileStream;
  Bytes: TBytes;
  Encoding: TEncoding;
begin
  Stream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    if Stream.Size > MaxLogBytes then
      Stream.Position := Stream.Size - MaxLogBytes;
    SetLength(Bytes, Stream.Size - Stream.Position);
    if Length(Bytes) > 0 then
      Stream.ReadBuffer(Bytes, Length(Bytes));
  finally
    Stream.Free;
  end;
  // O corte pode cair no meio de um caractere UTF-8: decodifica sem falhar.
  Encoding := TUTF8Encoding.Create(False);
  try
    Result := Encoding.GetString(Bytes);
  finally
    Encoding.Free;
  end;
end;

function DiagnosticPackage: TBytes;
var
  Stream: TBytesStream;
  Zip: TZipFile;
  FileName: string;

  procedure Add(const AName, AText: string);
  begin
    Zip.Add(TEncoding.UTF8.GetBytes(AText), AName);
  end;

begin
  Stream := TBytesStream.Create;
  Zip := TZipFile.Create;
  try
    Zip.Open(Stream, zmWrite);
    Add('ambiente.txt', 'versao=' + InstalledVersion + sLineBreak + 'windows=' + TOSVersion.ToString +
      sLineBreak + 'gerado=' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + sLineBreak);
    if TDirectory.Exists(SupportContext.LogDirectory) then
      for FileName in TDirectory.GetFiles(SupportContext.LogDirectory, '*.log') do
        if TFile.GetLastWriteTime(FileName) >= Now - LogDays then
        try
          Add('logs/' + ExtractFileName(FileName), RedactSecrets(LogTail(FileName)));
        except
          on E: Exception do
            Add('logs/' + ExtractFileName(FileName) + '.erro', E.ClassName);
        end;
    Zip.Close;
    Result := Copy(Stream.Bytes, 0, Stream.Size);
  finally
    Zip.Free;
    Stream.Free;
  end;
end;

function Base64(const ABytes: TBytes): string;
var
  Encoding: TBase64Encoding;
begin
  Encoding := TBase64Encoding.Create(0);
  try
    Result := Encoding.EncodeBytesToString(ABytes);
  finally
    Encoding.Free;
  end;
end;

function TRemoteSupportDesk.Request(const AMethod, APath, ABody: string): TJSONObject;
var
  Client: THTTPClient;
  Content: TStringStream;
  Response: IHTTPResponse;
  Value: TJSONValue;
begin
  Client := THTTPClient.Create;
  Content := TStringStream.Create(ABody, TEncoding.UTF8);
  try
    Client.ConnectionTimeout := 5000;
    Client.SendTimeout := 60000;
    Client.ResponseTimeout := 60000;
    Client.CustomHeaders['X-Install-Key'] := InstallKey;
    try
      if AMethod = 'GET' then
        Response := Client.Get(SupportUrl + APath)
      else
        Response := Client.Post(SupportUrl + APath, Content, nil,
          [TNetHeader.Create('Content-Type', 'application/json')]);
      if (Response.StatusCode <> 200) and (Response.StatusCode <> 201) then
        raise ESupportUnavailable.CreateFmt('HTTP %d', [Response.StatusCode]);
      Value := TJSONObject.ParseJSONValue(Response.ContentAsString(TEncoding.UTF8));
      if not (Value is TJSONObject) then
      begin
        Value.Free;
        raise ESupportUnavailable.Create('resposta inválida');
      end;
      Result := TJSONObject(Value);
    except
      on E: ENetException do
        raise ESupportUnavailable.Create(E.ClassName);
    end;
  finally
    Content.Free;
    Client.Free;
  end;
end;

function TRemoteSupportDesk.Tickets: TJSONObject;
begin
  Result := Request('GET', '/tickets', '');
end;

function TRemoteSupportDesk.Open(const AAuthor: string; const ATicket: TJSONObject): TJSONObject;
var
  Body, Item: TJSONObject;
  Files: TJSONArray;
  Value: TJSONValue;
  Logs: TBytes;
  Folder, FileName: string;
  Error: ESupportUnavailable;
begin
  Logs := nil;
  Body := TJSONObject.Create;
  try
    Body.AddPair('title', ATicket.GetValue<string>('title', ''));
    Body.AddPair('description', ATicket.GetValue<string>('description', ''));
    Body.AddPair('contact', ATicket.GetValue<string>('contact', ''));
    Body.AddPair('establishment', ATicket.GetValue<string>('establishment', ''));
    Body.AddPair('author', AAuthor);
    Body.AddPair('version', InstalledVersion);
    Value := ATicket.GetValue('attachments');
    if Value is TJSONArray then
      Files := TJSONArray(Value.Clone)
    else
      Files := TJSONArray.Create;
    Body.AddPair('attachments', Files);
    if ATicket.GetValue<Boolean>('include_logs', True) then
    begin
      Logs := DiagnosticPackage;
      Item := TJSONObject.Create;
      Files.AddElement(Item);
      Item.AddPair('name', 'diagnostico.zip');
      Item.AddPair('content', Base64(Logs));
    end;
    try
      Result := Request('POST', '/tickets', Body.ToJSON);
    except
      on E: ESupportUnavailable do
      begin
        Error := ESupportUnavailable.Create(E.Message);
        if Logs <> nil then
        begin
          Folder := TPath.Combine(SupportContext.DataDirectory, 'support');
          TDirectory.CreateDirectory(Folder);
          FileName := TPath.Combine(Folder, 'diagnostico-' + FormatDateTime('yyyymmdd-hhnnss', Now) + '.zip');
          TFile.WriteAllBytes(FileName, Logs);
          Error.PackageFile := FileName;
        end;
        raise Error;
      end;
    end;
  finally
    Body.Free;
  end;
end;

function TRemoteSupportDesk.Reply(const ATicketId: Integer; const AAuthor, ABody: string): TJSONObject;
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create;
  try
    Body.AddPair('author', AAuthor);
    Body.AddPair('body', ABody);
    Result := Request('POST', Format('/tickets/%d/messages', [ATicketId]), Body.ToJSON);
  finally
    Body.Free;
  end;
end;

end.
