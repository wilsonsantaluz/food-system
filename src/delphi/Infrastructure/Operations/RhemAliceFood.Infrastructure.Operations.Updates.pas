unit RhemAliceFood.Infrastructure.Operations.Updates;

// Consulta a versão publicada (a mesma origem e assinatura do Setup) e guarda o resultado em
// memória: 6 horas quando responde, 15 minutos quando falha, para uma instalação sem internet
// não esperar a cada abertura do Desktop.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Operations.Ports;

type
  TReleaseUpdateCheck = class(TUpdateCheck)
  private
    FVersionFile: string;
    FSource: string;
  public
    // Vazio = version.txt ao lado do executável e a origem oficial.
    constructor Create(const AVersionFile: string = ''; const ASource: string = '');
    function Status: TUpdateStatus; override;
  end;

implementation

uses
  System.Classes, System.IOUtils, System.SyncObjs, System.DateUtils, System.Net.HttpClient,
  RhemAliceFood.Setup.Release;

var
  Lock: TCriticalSection;
  CachedSource: string;
  CachedManifest: TReleaseManifest;
  ValidUntil: TDateTime;

function Download(const AUrl: string): TBytes;
var
  Client: THTTPClient;
  Content: TBytesStream;
begin
  Client := THTTPClient.Create;
  Content := TBytesStream.Create;
  try
    Client.ConnectionTimeout := 3000;
    Client.ResponseTimeout := 5000;
    if Client.Get(AUrl, Content).StatusCode <> 200 then
      raise EReleaseInvalid.Create('release_unavailable');
    Result := Copy(Content.Bytes, 0, Content.Size);
  finally
    Content.Free;
    Client.Free;
  end;
end;

// Manifesto em cache; versão vazia = não foi possível consultar.
function Latest(const ASource: string): TReleaseManifest;
begin
  Lock.Enter;
  try
    if (CachedSource <> ASource) or (Now >= ValidUntil) then
    begin
      CachedSource := ASource;
      try
        CachedManifest := TRelease.Parse(Download(TRelease.FileUrl(ASource, 'latest.json')),
          TEncoding.ASCII.GetString(Download(TRelease.FileUrl(ASource, 'latest.json.sig'))));
        ValidUntil := IncHour(Now, 6);
      except
        on Exception do
        begin
          CachedManifest := Default(TReleaseManifest);
          ValidUntil := IncMinute(Now, 15);
        end;
      end;
    end;
    Result := CachedManifest;
  finally
    Lock.Leave;
  end;
end;

constructor TReleaseUpdateCheck.Create(const AVersionFile, ASource: string);
begin
  inherited Create;
  FVersionFile := AVersionFile;
  if FVersionFile = '' then
    FVersionFile := TPath.Combine(ExtractFilePath(ParamStr(0)), 'version.txt');
  FSource := ASource;
  if FSource = '' then
    FSource := DefaultReleaseSource;
end;

function TReleaseUpdateCheck.Status: TUpdateStatus;
var
  Manifest: TReleaseManifest;
begin
  Result := Default(TUpdateStatus);
  // Sem version.txt (build de desenvolvimento) não há o que comparar.
  if TFile.Exists(FVersionFile) then
    Result.CurrentVersion := Trim(TFile.ReadAllText(FVersionFile));
  if not TRelease.IsValidVersion(Result.CurrentVersion) then
    Exit;
  Manifest := Latest(FSource);
  Result.LatestVersion := Manifest.Version;
  Result.PublishedAt := Manifest.PublishedAt;
  Result.Notes := Manifest.Notes;
  Result.Available := TRelease.CompareVersions(Manifest.Version, Result.CurrentVersion) > 0;
end;

initialization
  Lock := TCriticalSection.Create;

finalization
  Lock.Free;

end.
