<#
.SYNOPSIS
  Instala, atualiza a configuração, para ou remove o serviço do Windows do RhemAlice-Food Server.

.DESCRIPTION
  O serviço executa o mesmo RhemAliceFood.Server.exe do modo console, com --service
  (ADR-0015). Inicia automaticamente com o Windows (início atrasado), roda como LocalSystem
  sem usuário conectado e reinicia após falha (5 s, 5 s, 30 s; contador zerado em 24 h).
  A configuração fica em RhemAliceFood.Server.ini ao lado do executável; os dados ficam em
  DataDir (padrão C:\ProgramData\RhemAliceFood). Exige PowerShell elevado.

  Parada robusta (usada por atualização, reparo e remoção): pede a parada normal, aguarda com
  timeout, identifica o PID do serviço, confirma que o executável pertence a esta instalação e só
  então encerra esse processo. Serviço marcado para exclusão (1072) é aguardado e, se o Windows
  não liberar, a operação aborta pedindo reinicialização — nunca fica em loop nem deixa atualização
  parcial.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\install-service.ps1 -BinaryPath C:\RhemAliceFood\RhemAliceFood.Server.exe
  powershell -ExecutionPolicy Bypass -File scripts\install-service.ps1 -Stop
  powershell -ExecutionPolicy Bypass -File scripts\install-service.ps1 -Uninstall
#>
param(
    [string]$BinaryPath,
    [ValidatePattern('^[A-Za-z_][A-Za-z0-9_]*$')][string]$Name = 'RhemAliceFoodServer',
    [switch]$Stop,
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

function Get-ServiceImagePath([string]$ServiceName) {
    $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$ServiceName"
    if (-not (Test-Path $key)) { return '' }
    $image = (Get-ItemProperty -LiteralPath $key -Name ImagePath -ErrorAction SilentlyContinue).ImagePath
    if (-not $image) { return '' }
    $image = $image.Trim()
    if ($image.StartsWith('"')) {
        $end = $image.IndexOf('"', 1)
        if ($end -gt 0) { return $image.Substring(1, $end - 1) }
    }
    # Caminho sem aspas: corta no primeiro espaço antes de um argumento.
    $match = [regex]::Match($image, '^(.*?\.exe)(\s|$)', 'IgnoreCase')
    if ($match.Success) { return $match.Groups[1].Value }
    return $image
}

function Wait-ServiceProcessExit([string]$ExpectedExe) {
    if (-not $ExpectedExe) { return }
    $deadline = (Get-Date).AddSeconds(45)
    while ((Get-Date) -lt $deadline) {
        $running = @(Get-Process -Name 'RhemAliceFood.Server' -ErrorAction SilentlyContinue | Where-Object {
            try { [string]::Equals($_.Path, $ExpectedExe, 'OrdinalIgnoreCase') } catch { $false }
        })
        if ($running.Count -eq 0) { return }
        Start-Sleep -Milliseconds 300
    }
    throw "O processo do serviço ainda está liberando os arquivos de $ExpectedExe. Reinicie o Windows antes de continuar."
}

function Stop-RhemAliceService([string]$ServiceName, [string]$ExpectedExe) {
    $service = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
    if (-not $service) { Wait-ServiceProcessExit $ExpectedExe; return }
    if (-not $ExpectedExe) { $ExpectedExe = Get-ServiceImagePath $ServiceName }

    # START_PENDING/STOP_PENDING: aguarda o estado transitório terminar antes de agir.
    $deadline = (Get-Date).AddSeconds(45)
    while ($service.Status -in @('StartPending', 'StopPending', 'Paused', 'PausePending', 'ContinuePending') -and
           (Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 500
        $service = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
        if (-not $service) { Wait-ServiceProcessExit $ExpectedExe; return }
    }
    if ($service.Status -eq 'Stopped') { Wait-ServiceProcessExit $ExpectedExe; return }

    try { Stop-Service -Name $ServiceName -Force -ErrorAction Stop } catch { }
    $deadline = (Get-Date).AddSeconds(40)
    while ((Get-Date) -lt $deadline) {
        $service = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
        if (-not $service) { Wait-ServiceProcessExit $ExpectedExe; return }
        if ($service.Status -eq 'Stopped') { Wait-ServiceProcessExit $ExpectedExe; return }
        Start-Sleep -Milliseconds 500
    }

    # Ainda não parou: confirma o PID e que o executável é desta instalação antes de encerrar.
    $processId = 0
    try { $processId = [int](Get-CimInstance Win32_Service -Filter "Name='$ServiceName'" -ErrorAction Stop).ProcessId }
    catch { $processId = 0 }
    if ($processId -gt 0) {
        $process = Get-Process -Id $processId -ErrorAction SilentlyContinue
        if ($process) {
            $path = ''
            try { $path = $process.Path } catch { $path = '' }
            if (-not $ExpectedExe -or ($path -and [string]::Equals($path, $ExpectedExe, 'OrdinalIgnoreCase'))) {
                Write-Host "Serviço travado; encerrando somente o processo $processId ($path)."
                Stop-Process -Id $processId -Force -ErrorAction Stop
                $deadline = (Get-Date).AddSeconds(20)
                while ((Get-Date) -lt $deadline -and (Get-Process -Id $processId -ErrorAction SilentlyContinue)) {
                    Start-Sleep -Milliseconds 300
                }
                if (-not (Get-Process -Id $processId -ErrorAction SilentlyContinue)) { return }
            } else {
                throw "O serviço $ServiceName não parou e o PID $processId não pertence a $ExpectedExe."
            }
        }
    }
    throw "O serviço $ServiceName não parou em 105 s. Reinicie o Windows antes de continuar."
}

function Wait-ServiceDeleted([string]$ServiceName) {
    $deadline = (Get-Date).AddSeconds(30)
    while ((Get-Date) -lt $deadline) {
        if (-not (Get-Service -Name $ServiceName -ErrorAction SilentlyContinue) -and
            -not (Test-Path "HKLM:\SYSTEM\CurrentControlSet\Services\$ServiceName")) { return }
        Start-Sleep -Milliseconds 500
    }
    throw "O serviço $ServiceName está marcado para exclusão (erro 1072) e o Windows não liberou em 30 s. Reinicie o Windows e execute novamente."
}

$existing = Get-Service -Name $Name -ErrorAction SilentlyContinue
if ($Stop) {
    Stop-RhemAliceService $Name $BinaryPath
    Write-Host "Serviço $Name parado."
    exit 0
}
if ($Uninstall) {
    Stop-RhemAliceService $Name $BinaryPath
    if (Get-Service -Name $Name -ErrorAction SilentlyContinue) {
        # 1072 = marcado para exclusão; aguarda o Windows liberar sem recriar/apagar à força.
        & sc.exe delete $Name | Out-Host
        if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne 1060) { Wait-ServiceDeleted $Name }
        else { Wait-ServiceDeleted $Name }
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
    Stop-RhemAliceService $Name $BinaryPath
    # CIM passa o comando como string, sem conversão nativa de argv (PS 5.1/7).
    $service = Get-CimInstance Win32_Service -Filter "Name='$Name'"
    if (-not $service) { throw "O serviço $Name desapareceu durante a atualização." }
    $changed = Invoke-CimMethod -InputObject $service -MethodName Change -Arguments @{
        PathName = $command; DisplayName = 'RhemAlice-Food Server'; StartMode = 'Automatic'
    }
    if ($changed.ReturnValue -ne 0) { throw "Win32_Service.Change falhou ($($changed.ReturnValue))." }
} else {
    New-Service -Name $Name -BinaryPathName $command -DisplayName 'RhemAlice-Food Server' `
        -StartupType Automatic -Description 'API REST do RhemAlice-Food (Horse + HTTP.sys).' | Out-Null
}
# Só argumentos simples e sem aspas passam pelo sc.exe, nas duas versões do PowerShell.
Invoke-Sc @('config', $Name, 'start=', 'delayed-auto')
Invoke-Sc @('failure', $Name, 'reset=', '86400', 'actions=', 'restart/5000/restart/5000/restart/30000')
Invoke-Sc @('failureflag', $Name, '1')
$registered = Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
if ($registered.ImagePath -cne $command -or $registered.Start -ne 2 -or $registered.DelayedAutoStart -ne 1) {
    throw "Registro do serviço inválido: ImagePath/inicialização de $Name."
}
Write-Host "ImagePath conferido: $($registered.ImagePath)"
if (-not $NoStart) {
    try {
        Start-Service -Name $Name -ErrorAction Stop
        (Get-Service $Name).WaitForStatus('Running', '00:00:45')
    } catch {
        $events = Get-WinEvent -LogName System -MaxEvents 20 -ErrorAction SilentlyContinue |
            Where-Object { $_.ProviderName -eq 'Service Control Manager' -and $_.Message -match [regex]::Escape($Name) }
        if ($events) { $events | Select-Object -First 5 | ForEach-Object { Write-Host $_.Message } }
        throw "O serviço $Name não iniciou: $($_.Exception.Message)"
    }
}
Get-Service -Name $Name | Format-Table Name, Status, StartType -AutoSize
