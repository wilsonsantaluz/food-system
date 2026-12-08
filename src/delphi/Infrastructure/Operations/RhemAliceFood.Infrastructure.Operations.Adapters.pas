unit RhemAliceFood.Infrastructure.Operations.Adapters;

// Liga as portas da administração da instalação aos serviços locais do Windows.

interface

uses
  System.JSON, RhemAliceFood.Application.Operations.Ports;

type
  TLocalBackupControl = class(TBackupControl)
  public
    function StateJson: TJSONObject; override;
    function ValidateSettings(const ASettings: TBackupSettings; out AError: string): Boolean; override;
    procedure SaveSettings(const ASettings: TBackupSettings); override;
    function StartBackup(const ATrigger: string; out AError: string): Boolean; override;
    function StartRestore(const AFolder: string; out AError: string): Boolean; override;
  end;

  TLocalMailControl = class(TMailControl)
  public
    function LoadSettings: TSmtpSettings; override;
    procedure SaveSettings(const ASettings: TSmtpSettings); override;
    function SettingsJson: TJSONObject; override;
    function ValidateSettings(const ASettings: TSmtpSettings; out AError: string): Boolean; override;
    function SendTest(const ATo: string; out AError: string): Boolean; override;
    function QueueJson: TJSONArray; override;
  end;

  TLocalDeploymentProbe = class(TDeploymentProbe)
  public
    function Service(const AName: string): TServiceProbe; override;
    function Certificate(const AHttpsPort: Word): TCertificateProbe; override;
    function Firewall(const AHttpPort, AHttpsPort: Word): TFirewallProbe; override;
    function HostName: string; override;
    function Addresses: TArray<string>; override;
  end;

implementation

uses
  RhemAliceFood.Infrastructure.Backup.LocalBackup, RhemAliceFood.Infrastructure.Notification.Mail,
  RhemAliceFood.Infrastructure.Windows.Deployment;

function TLocalBackupControl.StateJson: TJSONObject;
begin
  Result := TLocalBackup.StateJson;
end;

function TLocalBackupControl.ValidateSettings(const ASettings: TBackupSettings; out AError: string): Boolean;
begin
  Result := TLocalBackup.ValidateSettings(ASettings, AError);
end;

procedure TLocalBackupControl.SaveSettings(const ASettings: TBackupSettings);
begin
  TLocalBackup.SaveSettings(ASettings);
end;

function TLocalBackupControl.StartBackup(const ATrigger: string; out AError: string): Boolean;
begin
  Result := TLocalBackup.StartBackup(ATrigger, AError);
end;

function TLocalBackupControl.StartRestore(const AFolder: string; out AError: string): Boolean;
begin
  Result := TLocalBackup.StartRestore(AFolder, AError);
end;

function TLocalMailControl.LoadSettings: TSmtpSettings;
begin
  Result := TMailQueue.LoadSettings;
end;

procedure TLocalMailControl.SaveSettings(const ASettings: TSmtpSettings);
begin
  TMailQueue.SaveSettings(ASettings);
end;

function TLocalMailControl.SettingsJson: TJSONObject;
begin
  Result := TMailQueue.SettingsJson;
end;

function TLocalMailControl.ValidateSettings(const ASettings: TSmtpSettings; out AError: string): Boolean;
begin
  Result := TMailQueue.ValidateSettings(ASettings, AError);
end;

function TLocalMailControl.SendTest(const ATo: string; out AError: string): Boolean;
begin
  Result := TMailQueue.SendTest(ATo, AError);
end;

function TLocalMailControl.QueueJson: TJSONArray;
begin
  Result := TMailQueue.QueueJson;
end;

function TLocalDeploymentProbe.Service(const AName: string): TServiceProbe;
begin
  Result := TWindowsDeploymentProbe.Service(AName);
end;

function TLocalDeploymentProbe.Certificate(const AHttpsPort: Word): TCertificateProbe;
begin
  Result := TWindowsDeploymentProbe.Certificate(AHttpsPort);
end;

function TLocalDeploymentProbe.Firewall(const AHttpPort, AHttpsPort: Word): TFirewallProbe;
begin
  Result := TWindowsDeploymentProbe.Firewall(AHttpPort, AHttpsPort);
end;

function TLocalDeploymentProbe.HostName: string;
begin
  Result := TWindowsDeploymentProbe.HostName;
end;

function TLocalDeploymentProbe.Addresses: TArray<string>;
begin
  Result := TWindowsDeploymentProbe.Addresses;
end;

end.
