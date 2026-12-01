<#
.SYNOPSIS
  Instala, atualiza a configuração ou remove o serviço do Windows do RhemAlice-Food Server.

.DESCRIPTION
  O serviço executa o mesmo RhemAliceFood.Server.exe do modo console, com --service
  (ADR-0015). Inicia automaticamente com o Windows (início atrasado), roda como LocalSystem
  sem usuário conectado e reinicia após falha (5 s, 5 s, 30 s; contador zerado em 24 h).
  A configuração fica em RhemAliceFood.Server.ini ao lado do executável; os dados ficam em
  DataDir (padrão C:\ProgramData\RhemAliceFood). Exige PowerShell elevado.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\install-service.ps1 -BinaryPath C:\RhemAliceFood\RhemAliceFood.Server.exe
  powershell -ExecutionPolicy Bypass -File scripts\install-service.ps1 -Uninstall
#>
param(
    [string]$BinaryPath,
    [ValidatePattern('^[A-Za-z_][A-Za-z0-9_]*$')][string]$Name = 'RhemAliceFoodServer',
    [switch]$Uninstall,
    [switch]$NoStart
)
$ErrorActionPreference = 'Stop'

$identity = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $identity.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Execute em um PowerShell elevado (Administrador).'
}

function Invoke-Sc([string[]]$Arguments) {
    & sc.exe @Arguments | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "sc.exe $($Arguments -join ' ') falhou ($LASTEXITCODE)." }
}

$existing = Get-Service -Name $Name -ErrorAction SilentlyContinue
if ($Uninstall) {
    if ($existing) {
        if ($existing.Status -ne 'Stopped') { Stop-Service -Name $Name -Force; (Get-Service $Name).WaitForStatus('Stopped', '00:00:30') }
        Invoke-Sc @('delete', $Name)
    }
    Write-Host "Serviço $Name removido. Dados e configuração foram preservados."
    exit 0
}

if (-not $BinaryPath) { throw 'Informe -BinaryPath com o caminho absoluto de RhemAliceFood.Server.exe.' }
$BinaryPath = (Resolve-Path $BinaryPath).Path
if (-not (Test-Path (Join-Path (Split-Path $BinaryPath) 'libsodium.dll'))) {
    throw 'libsodium.dll deve estar ao lado do executável.'
}
$command = "`"$BinaryPath`" --service $Name"
if ($existing) {
    if ($existing.Status -ne 'Stopped') {
        Stop-Service -Name $Name -Force
        (Get-Service $Name).WaitForStatus('Stopped', '00:00:30')
    }
    # CIM passes the command as a string, without native argv quote conversion (PS 5.1/7).
    $service = Get-CimInstance Win32_Service -Filter "Name='$Name'"
    $changed = Invoke-CimMethod -InputObject $service -MethodName Change -Arguments @{
        PathName = $command; DisplayName = 'RhemAlice-Food Server'; StartMode = 'Automatic'
    }
    if ($changed.ReturnValue -ne 0) { throw "Win32_Service.Change falhou ($($changed.ReturnValue))." }
} else {
    New-Service -Name $Name -BinaryPathName $command -DisplayName 'RhemAlice-Food Server' `
        -StartupType Automatic -Description 'API REST do RhemAlice-Food (Horse + HTTP.sys).' | Out-Null
}
# Only simple, quote-free arguments go through sc.exe, on both PowerShell versions.
Invoke-Sc @('config', $Name, 'start=', 'delayed-auto')
Invoke-Sc @('failure', $Name, 'reset=', '86400', 'actions=', 'restart/5000/restart/5000/restart/30000')
Invoke-Sc @('failureflag', $Name, '1')
$registered = Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
if ($registered.ImagePath -cne $command -or $registered.Start -ne 2 -or $registered.DelayedAutoStart -ne 1) {
    throw "Registro do serviço inválido: ImagePath/inicialização de $Name."
}
Write-Host "ImagePath conferido: $($registered.ImagePath)"
if (-not $NoStart) {
    Start-Service -Name $Name
    (Get-Service $Name).WaitForStatus('Running', '00:00:30')
}
Get-Service -Name $Name | Format-Table Name, Status, StartType -AutoSize
