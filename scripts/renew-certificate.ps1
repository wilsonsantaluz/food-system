<#
.SYNOPSIS
  Renova localmente o certificado HTTPS do RhemAlice-Food usando a CA da própria instalação.

.DESCRIPTION
  Executado mensalmente pela tarefa agendada criada pelo install-server.ps1. Não usa internet.
  Só reemite quando faltarem 30 dias ou menos para o vencimento; preserva a CA, a porta, o AppID,
  o .ini e os dados. Se a CA não existir/estiver vencida, falha sem alterar a instalação.
#>
param(
    [ValidatePattern('^[A-Za-z_][A-Za-z0-9_]*$')][string]$Name = 'RhemAliceFoodServer',
    [string]$IniPath = ''
)
$ErrorActionPreference = 'Stop'
$AppId = '{6f1b7d1e-7c55-4b8e-9b55-1f0c3d6a9e61}'
$CaFriendly = "RhemAlice-Food CA local ($Name)"
$ServerFriendly = "RhemAlice-Food servidor ($Name)"

if (-not $IniPath) {
    $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
    $environment = (Get-ItemProperty -LiteralPath $key -Name Environment -ErrorAction SilentlyContinue).Environment
    foreach ($line in @($environment)) {
        if ($line -match '^\s*RHEMALICE_FOOD_CONFIG\s*=\s*(.+)$') { $IniPath = $Matches[1].Trim() }
    }
}
if (-not $IniPath -or -not (Test-Path $IniPath)) { throw "Configuração não encontrada: $IniPath" }
$values = @{}
$section = ''
foreach ($line in Get-Content $IniPath -Encoding UTF8) {
    if ($line -match '^\s*\[(.+)\]\s*$') { $section = $Matches[1]; continue }
    if ($section -eq 'Server' -and $line -match '^\s*([^=;#]+?)\s*=\s*(.*)$') { $values[$Matches[1]] = $Matches[2].Trim() }
}
$DataDir = if ($values['DataDir']) { $values['DataDir'] } else { Join-Path $env:ProgramData 'RhemAliceFood' }
$logDir = Join-Path $DataDir 'logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$log = Join-Path $logDir 'certificate-renewal.log'
function Say([string]$Text) {
    Add-Content -LiteralPath $log -Value ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss ') + $Text) -Encoding UTF8
}
try {
    $httpsPort = [int]$values['HttpsPort']
    if ($httpsPort -le 0) { Say 'HTTPS desligado; nada a renovar.'; exit 0 }
    $ca = $null
    if ($values['CaThumbprint']) {
        $ca = Get-Item "Cert:\LocalMachine\My\$($values['CaThumbprint'] -replace '\s', '')" -ErrorAction SilentlyContinue
    }
    if (-not $ca) {
        $ca = Get-ChildItem Cert:\LocalMachine\My |
            Where-Object { $_.FriendlyName -eq $CaFriendly -and $_.HasPrivateKey } |
            Sort-Object NotAfter -Descending | Select-Object -First 1
    }
    if (-not $ca -or -not $ca.HasPrivateKey) { throw 'CA da instalação não encontrada; renovação abortada.' }
    if ($ca.NotAfter -le (Get-Date)) { throw "CA vencida em $($ca.NotAfter); renovação abortada." }
    $current = $null
    if ($values['ServerThumbprint']) {
        $current = Get-Item "Cert:\LocalMachine\My\$($values['ServerThumbprint'] -replace '\s', '')" -ErrorAction SilentlyContinue
    }
    if ($current -and $current.HasPrivateKey -and $current.Issuer -eq $ca.Subject -and
        $current.NotAfter -gt (Get-Date).AddDays(30)) {
        Say "Certificado atual válido até $($current.NotAfter); nada a fazer."
        exit 0
    }
    $computer = $env:COMPUTERNAME.ToLowerInvariant()
    $dns = @('localhost', $computer)
    $ips = @('127.0.0.1')
    if ($values['ServerIp']) { $ips += $values['ServerIp'] }
    foreach ($item in ($values['AllowedHosts'] -split ',')) {
        $hostName = $item.Trim()
        if (-not $hostName) { continue }
        if ($hostName -match '^\d{1,3}(\.\d{1,3}){3}$') { $ips += $hostName } else { $dns += $hostName.ToLowerInvariant() }
    }
    $ips += Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and
            $_.AddressState -eq 'Preferred' } | Select-Object -ExpandProperty IPAddress
    $dns = @($dns | Select-Object -Unique)
    $ips = @($ips | Select-Object -Unique)
    $safeName = ($values['EstablishmentName'] -replace '[^A-Za-z0-9 ._-]', '').Trim()
    if (-not $safeName) { $safeName = $computer }
    if ($safeName.Length -gt 60) { $safeName = $safeName.Substring(0, 60) }
    $sha = [Security.Cryptography.SHA256]::Create()
    $tag = ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes((@($dns + $ips + $safeName) | Sort-Object) -join ','))) -replace '-', '').Substring(0, 12)
    $san = (($dns | ForEach-Object { "DNS=$_" }) + ($ips | ForEach-Object { "IPAddress=$_" })) -join '&'
    $new = New-SelfSignedCertificate -Type Custom -Signer $ca -Subject "CN=$safeName" `
        -FriendlyName "$ServerFriendly $tag" `
        -TextExtension @("2.5.29.17={text}$san", '2.5.29.37={text}1.3.6.1.5.5.7.3.1') `
        -KeyUsage DigitalSignature, KeyEncipherment -KeyAlgorithm RSA -KeyLength 2048 -HashAlgorithm SHA256 `
        -NotAfter (Get-Date).AddDays(365) -KeyExportPolicy NonExportable -CertStoreLocation Cert:\LocalMachine\My
    $binding = & netsh.exe http show sslcert "ipport=0.0.0.0:$httpsPort" 2>&1 | Out-String
    if ($LASTEXITCODE -eq 0 -and $binding -match [regex]::Escape($AppId)) {
        & netsh.exe http update sslcert "ipport=0.0.0.0:$httpsPort" "certhash=$($new.Thumbprint)" "appid=$AppId" 'certstorename=MY' | Out-Null
    } else {
        & netsh.exe http add sslcert "ipport=0.0.0.0:$httpsPort" "certhash=$($new.Thumbprint)" "appid=$AppId" 'certstorename=MY' | Out-Null
    }
    if ($LASTEXITCODE -ne 0) { throw "netsh sslcert falhou ($LASTEXITCODE)." }
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($line in (Get-Content $IniPath -Encoding UTF8)) { $lines.Add($line) }
    $found = $false
    $caIndex = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\s*ServerThumbprint\s*=') { $lines[$i] = "ServerThumbprint=$($new.Thumbprint)"; $found = $true }
        if ($lines[$i] -match '^\s*CaThumbprint\s*=') { $caIndex = $i }
    }
    if (-not $found) {
        if ($caIndex -ge 0) { $lines.Insert($caIndex + 1, "ServerThumbprint=$($new.Thumbprint)") }
        else { $lines.Add("ServerThumbprint=$($new.Thumbprint)") }
    }
    [IO.File]::WriteAllLines($IniPath, $lines, (New-Object Text.UTF8Encoding($false)))
    Get-ChildItem Cert:\LocalMachine\My |
        Where-Object { $_.FriendlyName -like "$ServerFriendly *" -and $_.Thumbprint -ne $new.Thumbprint } |
        Remove-Item -Force -ErrorAction SilentlyContinue
    $wasRunning = ((Get-Service -Name $Name -ErrorAction SilentlyContinue).Status -eq 'Running')
    Stop-Service -Name $Name -Force -ErrorAction SilentlyContinue
    $service = Get-Service $Name -ErrorAction SilentlyContinue
    if ($service) { $service.WaitForStatus('Stopped', '00:00:30') }
    if ($wasRunning) {
        Start-Service -Name $Name
        (Get-Service $Name).WaitForStatus('Running', '00:00:45')
    }
    Say "Certificado renovado: $($new.Thumbprint), válido até $($new.NotAfter)."
    exit 0
} catch {
    Say ('ERRO: ' + $_.Exception.Message)
    exit 1
}
