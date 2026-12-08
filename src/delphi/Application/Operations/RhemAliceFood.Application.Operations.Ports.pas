unit RhemAliceFood.Application.Operations.Ports;

// Portas da administração da instalação: backup, e-mail e diagnóstico de implantação.

interface

uses
  System.SysUtils, System.JSON;

type
  TBackupSettings = record
    Enabled: Boolean;
    Directory: string;
    Frequency: string;  // daily | weekly
    Time: string;       // HH:MM (hora local)
    Weekday: Integer;   // 1=segunda ... 7=domingo (ISO)
    Retention: Integer; // quantidade de backups mantidos
    NotifyOnFailure: Boolean;
  end;

  TSmtpSettings = record
    Enabled: Boolean;
    Host: string;
    Port: Integer;
    Security: string; // starttls | tls | none
    Username: string;
    Password: string;
    FromName: string;
    FromEmail: string;
    NotifyEmail: string;
  end;

  TServiceProbe = record
    Installed: Boolean;
    State: string; // running | stopped | start_pending | stop_pending | paused | not_installed | unknown
  end;

  TCertificateProbe = record
    Bound: Boolean;
    Found: Boolean;
    Thumbprint: string;
    StoreName: string;
    Subject: string;
    Issuer: string;
    NotAfter: TDateTime; // UTC
    DnsNames: TArray<string>;
  end;

  TFirewallProbe = record
    Checked: Boolean;
    HttpOpen: Boolean;
    HttpsOpen: Boolean;
  end;

  TBackupControl = class abstract
  public
    function StateJson: TJSONObject; virtual; abstract;
    function ValidateSettings(const ASettings: TBackupSettings; out AError: string): Boolean; virtual; abstract;
    procedure SaveSettings(const ASettings: TBackupSettings); virtual; abstract;
    function StartBackup(const ATrigger: string; out AError: string): Boolean; virtual; abstract;
    function StartRestore(const AFolder: string; out AError: string): Boolean; virtual; abstract;
  end;

  TMailControl = class abstract
  public
    function LoadSettings: TSmtpSettings; virtual; abstract;
    procedure SaveSettings(const ASettings: TSmtpSettings); virtual; abstract;
    function SettingsJson: TJSONObject; virtual; abstract;
    function ValidateSettings(const ASettings: TSmtpSettings; out AError: string): Boolean; virtual; abstract;
    function SendTest(const ATo: string; out AError: string): Boolean; virtual; abstract;
    function QueueJson: TJSONArray; virtual; abstract;
  end;

  // Versão instalada x publicada. Sem internet ou sem version.txt: Available = False.
  TUpdateStatus = record
    CurrentVersion: string;
    LatestVersion: string;
    PublishedAt: string;
    Notes: string;
    Available: Boolean;
  end;

  TUpdateCheck = class abstract
  public
    function Status: TUpdateStatus; virtual; abstract;
  end;

  // Canal de suporte (chamados do cliente). Sem internet: ESupportUnavailable; ao abrir, o
  // pacote fica salvo e o caminho vai em PackageFile para envio manual.
  ESupportUnavailable = class(Exception)
  public
    PackageFile: string;
  end;

  TSupportDesk = class abstract
  public
    function Tickets: TJSONObject; virtual; abstract;
    // ATicket: title, description, contact, establishment, include_logs, attachments[].
    function Open(const AAuthor: string; const ATicket: TJSONObject): TJSONObject; virtual; abstract;
    function Reply(const ATicketId: Integer; const AAuthor, ABody: string): TJSONObject; virtual; abstract;
  end;

  TDeploymentProbe = class abstract
  public
    function Service(const AName: string): TServiceProbe; virtual; abstract;
    function Certificate(const AHttpsPort: Word): TCertificateProbe; virtual; abstract;
    function Firewall(const AHttpPort, AHttpsPort: Word): TFirewallProbe; virtual; abstract;
    function HostName: string; virtual; abstract;
    function Addresses: TArray<string>; virtual; abstract;
  end;

implementation

end.
