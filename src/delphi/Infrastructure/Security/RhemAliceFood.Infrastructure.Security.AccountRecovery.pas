unit RhemAliceFood.Infrastructure.Security.AccountRecovery;

// Tokens de recuperação de senha: hash SHA-256 em repouso, uso único, validade de 30 minutos
// e invalidação dos tokens anteriores do mesmo usuário. O envio passa pela fila de e-mail.

interface

uses
  RhemAliceFood.Application.Services.Access;

type
  TAccountRecovery = class(TInterfacedObject, IAccountRecovery)
  public
    function IssueReset(const AUserId: string): string;
    function IssueInvite(const AUserId: string): string;
    function ConsumeReset(const AToken: string; out AUserId: string): Boolean;
    procedure SendReset(const AToEmail, AUserName, AToken: string);
    procedure SendInvite(const AToEmail, AUserName, ALogin, AToken: string);
  end;

implementation

uses
  System.SysUtils, System.Classes, System.JSON, System.IOUtils, System.DateUtils,
  System.Hash, System.SyncObjs, RhemAliceFood.Infrastructure.Notification.Mail,
  RhemAliceFood.Infrastructure.Security.Random;

const
  TokensFile = 'account-recovery-tokens.json';
  ResetLifetimeSeconds = 30 * 60;

var
  GLock: TCriticalSection;

function TokenPath: string;
begin
  Result := TPath.Combine(MailDataDirectory, TokensFile);
end;

function NowUnix: Int64;
begin
  Result := DateTimeToUnix(TTimeZone.Local.ToUniversalTime(Now), False);
end;

function NewToken: string;
const
  Hex: array[0..15] of Char = '0123456789abcdef';
var
  Bytes: TBytes;
  I: Integer;
begin
  Bytes := TSecureRandom.Bytes(32);
  SetLength(Result, 64);
  for I := 0 to High(Bytes) do
  begin
    Result[I * 2 + 1] := Hex[Bytes[I] shr 4];
    Result[I * 2 + 2] := Hex[Bytes[I] and 15];
  end;
end;

function HashToken(const AToken: string): string;
begin
  Result := THashSHA2.GetHashString(AToken, SHA256);
end;

procedure WriteAtomic(const APath, AContent: string);
var
  Temp: string;
begin
  TDirectory.CreateDirectory(ExtractFileDir(APath));
  Temp := APath + '.tmp';
  TFile.WriteAllText(Temp, AContent, TEncoding.UTF8);
  if TFile.Exists(APath) then TFile.Delete(APath);
  TFile.Move(Temp, APath);
end;

function LoadTokens: TJSONArray;
var
  Value: TJSONValue;
begin
  Result := TJSONArray.Create;
  if not TFile.Exists(TokenPath) then Exit;
  try
    Value := TJSONObject.ParseJSONValue(TFile.ReadAllText(TokenPath, TEncoding.UTF8));
    if Value is TJSONArray then
    begin
      Result.Free;
      Result := TJSONArray(Value);
    end
    else
      Value.Free;
  except
  end;
end;

procedure SaveTokens(const ATokens: TJSONArray);
begin
  WriteAtomic(TokenPath, ATokens.ToJSON);
end;

function JsonText(const AObject: TJSONObject; const AName: string): string;
var
  Value: TJSONValue;
begin
  Result := '';
  Value := AObject.GetValue(AName);
  if Value is TJSONString then Result := Value.Value;
end;

function JsonInt(const AObject: TJSONObject; const AName: string; const ADefault: Int64): Int64;
var
  Value: TJSONValue;
begin
  Result := ADefault;
  Value := AObject.GetValue(AName);
  if Value is TJSONNumber then Result := TJSONNumber(Value).AsInt64;
end;

function TAccountRecovery.IssueReset(const AUserId: string): string;
var
  Tokens: TJSONArray;
  Entry: TJSONObject;
  I: Integer;
begin
  Result := NewToken;
  GLock.Enter;
  try
    Tokens := LoadTokens;
    try
      // Tokens expirados não ficam no arquivo; um novo token invalida os anteriores do usuário.
      for I := Tokens.Count - 1 downto 0 do
        if Tokens.Items[I] is TJSONObject then
        begin
          if JsonInt(TJSONObject(Tokens.Items[I]), 'expires_at', 0) <= NowUnix then
            Tokens.Remove(I).Free
          else if SameText(JsonText(TJSONObject(Tokens.Items[I]), 'user_id'), AUserId) and
            (JsonText(TJSONObject(Tokens.Items[I]), 'purpose') = 'password_reset') then
            Tokens.Remove(I).Free;
        end;
      Entry := TJSONObject.Create;
      Entry.AddPair('token_hash', HashToken(Result));
      Entry.AddPair('user_id', AUserId);
      Entry.AddPair('purpose', 'password_reset');
      Entry.AddPair('created_at', TJSONNumber.Create(NowUnix));
      Entry.AddPair('expires_at', TJSONNumber.Create(NowUnix + ResetLifetimeSeconds));
      Tokens.AddElement(Entry);
      SaveTokens(Tokens);
    finally
      Tokens.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

function TAccountRecovery.IssueInvite(const AUserId: string): string;
var
  Tokens: TJSONArray;
  Entry: TJSONObject;
  I: Integer;
begin
  Result := NewToken;
  GLock.Enter;
  try
    Tokens := LoadTokens;
    try
      for I := Tokens.Count - 1 downto 0 do
        if Tokens.Items[I] is TJSONObject then
        begin
          if JsonInt(TJSONObject(Tokens.Items[I]), 'expires_at', 0) <= NowUnix then
            Tokens.Remove(I).Free
          else if SameText(JsonText(TJSONObject(Tokens.Items[I]), 'user_id'), AUserId) and
            (JsonText(TJSONObject(Tokens.Items[I]), 'purpose') = 'password_reset') then
            Tokens.Remove(I).Free;
        end;
      Entry := TJSONObject.Create;
      Entry.AddPair('token_hash', HashToken(Result));
      Entry.AddPair('user_id', AUserId);
      Entry.AddPair('purpose', 'password_reset');
      Entry.AddPair('created_at', TJSONNumber.Create(NowUnix));
      Entry.AddPair('expires_at', TJSONNumber.Create(NowUnix + 7 * 24 * 60 * 60));
      Tokens.AddElement(Entry);
      SaveTokens(Tokens);
    finally
      Tokens.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

function TAccountRecovery.ConsumeReset(const AToken: string; out AUserId: string): Boolean;
var
  Tokens: TJSONArray;
  I: Integer;
  Hash: string;
begin
  Result := False;
  AUserId := '';
  if AToken = '' then Exit;
  Hash := HashToken(AToken);
  GLock.Enter;
  try
    Tokens := LoadTokens;
    try
      for I := 0 to Tokens.Count - 1 do
        if Tokens.Items[I] is TJSONObject then
          if SameText(JsonText(TJSONObject(Tokens.Items[I]), 'token_hash'), Hash) and
            (JsonText(TJSONObject(Tokens.Items[I]), 'purpose') = 'password_reset') then
          begin
            if JsonInt(TJSONObject(Tokens.Items[I]), 'expires_at', 0) < NowUnix then
            begin
              Tokens.Remove(I).Free;
              SaveTokens(Tokens);
              Exit;
            end;
            AUserId := JsonText(TJSONObject(Tokens.Items[I]), 'user_id');
            Tokens.Remove(I).Free; // uso único
            SaveTokens(Tokens);
            Result := AUserId <> '';
            Exit;
          end;
    finally
      Tokens.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

procedure TAccountRecovery.SendReset(const AToEmail, AUserName, AToken: string);
var
  Message: TMailMessage;
  Id, Error: string;
begin
  Message.ToEmail := AToEmail;
  Message.ToName := AUserName;
  Message.Subject := 'Recuperação de senha — RhemAlice-Food';
  Message.Body := 'Olá, ' + AUserName + '.' + sLineBreak + sLineBreak +
    'Recebemos um pedido para redefinir sua senha do RhemAlice-Food.' + sLineBreak +
    'Código de recuperação (válido por 30 minutos e de uso único):' + sLineBreak + sLineBreak +
    AToken + sLineBreak + sLineBreak +
    'Abra o sistema, escolha "Tenho um código de recuperação" e informe o código e a nova senha. ' +
    'Se você não solicitou, ignore esta mensagem; sua senha atual continua válida.';
  Message.Kind := 'password_reset';
  TMailQueue.Enqueue(Message, Id, Error);
end;

procedure TAccountRecovery.SendInvite(const AToEmail, AUserName, ALogin, AToken: string);
var
  Message: TMailMessage;
  Id, Error: string;
begin
  Message.ToEmail := AToEmail;
  Message.ToName := AUserName;
  Message.Subject := 'Convite de acesso — RhemAlice-Food';
  Message.Body := 'Olá, ' + AUserName + '.' + sLineBreak + sLineBreak +
    'Você foi convidado a acessar o RhemAlice-Food com o login "' + ALogin + '".' + sLineBreak +
    'Código de primeiro acesso (válido por 7 dias e de uso único):' + sLineBreak + sLineBreak +
    AToken + sLineBreak + sLineBreak +
    'Abra o sistema, escolha "Tenho um código de recuperação" e defina sua senha. ' +
    'Se você não esperava este convite, ignore esta mensagem.';
  Message.Kind := 'invite';
  TMailQueue.Enqueue(Message, Id, Error);
end;

initialization
  GLock := TCriticalSection.Create;

finalization
  GLock.Free;

end.
