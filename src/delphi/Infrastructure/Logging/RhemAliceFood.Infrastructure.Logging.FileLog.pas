unit RhemAliceFood.Infrastructure.Logging.FileLog;

// Log persistente em arquivo diário (<LogDir>\server-AAAA-MM-DD.log), UTF-8, uma linha por
// evento, com horário UTC. Opcionalmente ecoa no console (modo console/debug).
// Thread-safe por seção crítica; o arquivo é aberto e fechado a cada linha para que um
// processo encerrado de forma abrupta não perca o que já foi registrado.

interface

uses
  System.SyncObjs, RhemAliceFood.Application.Core.ServerLog;

type
  TFileServerLog = class(TInterfacedObject, IServerLog)
  private
    FDirectory: string;
    FPrefix: string;
    FEcho: Boolean;
    FLock: TCriticalSection;
    procedure Write(const ALevel, AMessage: string; const AEcho: Boolean);
  public
    constructor Create(const ADirectory: string; const AEchoToConsole: Boolean;
      const APrefix: string = 'server');
    destructor Destroy; override;
    procedure Info(const AMessage: string);
    procedure Error(const AMessage: string);
    procedure Request(const AMessage: string);
    // Registro que não depende da configuração: %ProgramData%\RhemAliceFood\logs\bootstrap-AAAA-MM-DD.log.
    // Cobre falhas antes de o log normal existir e conflitos entre instâncias. Nunca levanta exceção.
    class procedure Bootstrap(const AMessage: string; const AIsError: Boolean = True); static;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.DateUtils;

constructor TFileServerLog.Create(const ADirectory: string; const AEchoToConsole: Boolean;
  const APrefix: string);
begin
  inherited Create;
  FDirectory := ADirectory;
  FPrefix := APrefix;
  FEcho := AEchoToConsole;
  FLock := TCriticalSection.Create;
  TDirectory.CreateDirectory(FDirectory);
end;

destructor TFileServerLog.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TFileServerLog.Write(const ALevel, AMessage: string; const AEcho: Boolean);
var
  Now_: TDateTime;
  Line: string;
  Bytes: TBytes;
  Stream: TFileStream;
  Path: string;
begin
  Now_ := TTimeZone.Local.ToUniversalTime(Now);
  Line := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"."zzz"Z"', Now_) + ' ' + ALevel + ' ' +
    AMessage.Replace(#13, ' ').Replace(#10, ' ') + sLineBreak;
  Bytes := TEncoding.UTF8.GetBytes(Line);
  Path := TPath.Combine(FDirectory, FPrefix + '-' + FormatDateTime('yyyy"-"mm"-"dd', Now_) + '.log');
  FLock.Enter;
  try
    if AEcho and FEcho then
      if ALevel = 'ERROR' then
        System.Write(ErrOutput, Line)
      else
        System.Write(Line);
    if TFile.Exists(Path) then
      Stream := TFileStream.Create(Path, fmOpenWrite or fmShareDenyWrite)
    else
      Stream := TFileStream.Create(Path, fmCreate or fmShareDenyWrite);
    try
      Stream.Seek(0, soEnd);
      Stream.WriteBuffer(Bytes, Length(Bytes));
    finally
      Stream.Free;
    end;
  finally
    FLock.Leave;
  end;
end;

class procedure TFileServerLog.Bootstrap(const AMessage: string; const AIsError: Boolean);
var
  Log: IServerLog;
begin
  try
    Log := TFileServerLog.Create(
      TPath.Combine(TPath.Combine(GetEnvironmentVariable('ProgramData'), 'RhemAliceFood'), 'logs'),
      False, 'bootstrap');
    if AIsError then
      Log.Error(AMessage)
    else
      Log.Info(AMessage);
  except
    // Diagnóstico nunca derruba o servidor (pasta sem permissão de escrita para o usuário comum).
  end;
end;

procedure TFileServerLog.Info(const AMessage: string);
begin
  Write('INFO', AMessage, True);
end;

procedure TFileServerLog.Error(const AMessage: string);
begin
  Write('ERROR', AMessage, True);
end;

procedure TFileServerLog.Request(const AMessage: string);
begin
  Write('HTTP', AMessage, False);
end;

end.
