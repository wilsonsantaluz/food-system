<#
.SYNOPSIS
  Instala, atualiza ou remove o RhemAlice-Food Server com HTTPS nativo (Fase 9.6, ADR-0018).

.DESCRIPTION
  Idempotente: pode ser executado de novo para atualizar binários, nomes/IPs ou portas.
  Reversível: -Uninstall desfaz tudo o que criou, preservando banco, imagens, logs e configuração.

  Instalação:
    1. copia o pacote (saída do build-delphi.cmd, com a pasta web do React) para -InstallDir
       (padrão: Program Files\RhemAliceFood). Nunca copia .ini, dcu nem executáveis de teste;
    2. dados graváveis e configuração em -DataDir (padrão: ProgramData\RhemAliceFood):
       RhemAliceFood.Server.ini (só as chaves gerenciadas são alteradas), banco, imagens, logs e
       certificates\rhemalice-food-ca.crt;
    3. certificado TLS próprio (nunca o certificado fiscal A1):
       - padrão: CA interna "RhemAlice-Food CA local" (10 anos, chave não exportável) confiável neste
         computador + certificado do servidor assinado por ela com localhost, nome do computador, IPs
         da rede e -HostNames (825 dias). É reaproveitado enquanto os nomes não mudarem e faltarem mais
         de 30 dias para vencer. Os tablets instalam a CA (http://servidor:porta/rhemalice-food-ca.crt);
       - ou -CertificateThumbprint de um certificado já importado em LocalMachine\My (domínio próprio
         com certificado público e DNS local);
    4. HTTP.sys: associação do certificado à porta HTTPS (netsh http add sslcert) e URL ACL das duas
       portas para o modo console de diagnóstico;
    5. Firewall do Windows: entrada TCP nas duas portas, perfis Domínio e Privado;
    6. serviço do Windows (install-service.ps1): início automático atrasado, LocalSystem, sem usuário
       logado, reinício após falha; RHEMALICE_FOOD_CONFIG aponta para o .ini em -DataDir;
    7. confere https://localhost:<HttpsPort>/health.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\install-server.ps1
  powershell -ExecutionPolicy Bypass -File scripts\install-server.ps1 -HostNames pdv.restaurante.local -PublicHost pdv.restaurante.local
  powershell -ExecutionPolicy Bypass -File scripts\install-server.ps1 -Uninstall
  powershell -ExecutionPolicy Bypass -File scripts\install-server.ps1 -Uninstall -RemoveCertificates -RemoveFiles
#>
param(
    [string]$PackageDir,
    [string]$InstallDir = (Join-Path $env:ProgramFiles 'RhemAliceFood'),
    [string]$DataDir = (Join-Path $env:ProgramData 'RhemAliceFood'),
    [ValidateRange(1, 65535)][int]$Port = 8090,
    [ValidateRange(1, 65535)][int]$HttpsPort = 8443,
    [string[]]$HostNames = @(),
    [string]$PublicHost = '',
    [string]$CertificateThumbprint = '',
    [ValidatePattern('^[A-Za-z_][A-Za-z0-9_]*$')][string]$Name = 'RhemAliceFoodServer',
    [switch]$Uninstall,
    [switch]$RemoveCertificates,
    [switch]$RemoveFiles,
    [switch]$NoStart
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 3

$identity = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $identity.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Execute em um PowerShell elevado (Administrador).'
}
if ($Port -eq $HttpsPort) { throw '-Port e -HttpsPort devem ser diferentes.' }
# Aceita nomes separados por vírgula num só argumento (Setup.exe, powershell -File).
$HostNames = @($HostNames | ForEach-Object { $_ -split '[,; ]' } | Where-Object { $_ })

$AppId = '{6f1b7d1e-7c55-4b8e-9b55-1f0c3d6a9e61}'  # identifica as associações SSL do RhemAlice-Food
$FirewallGroup = "RhemAlice-Food ($Name)"
$CaFriendly = "RhemAlice-Food CA local ($Name)"
$ServerFriendly = "RhemAlice-Food servidor ($Name)"
$IniPath = Join-Path $DataDir 'RhemAliceFood.Server.ini'
$CertificatesDir = Join-Path $DataDir 'certificates'
$CaFile = Join-Path $CertificatesDir 'rhemalice-food-ca.crt'
$ServiceScript = Join-Path $PSScriptRoot 'install-service.ps1'
$UrlAclSddl = 'D:(A;;GX;;;BU)'  # Usuários (independente do idioma do Windows)

function Step([string]$Text) { Write-Host "==> $Text" }

function Invoke-Netsh([string[]]$Arguments) {
    $output = & netsh.exe @Arguments 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) {
        throw "netsh $($Arguments -join ' ') falhou ($LASTEXITCODE): $output"
    }
    return $LASTEXITCODE -eq 0
}

function Get-HttpEntry([string]$Kind, [string]$Selector) {
    $output = & netsh.exe http show $Kind $Selector 2>&1 | Out-String
    $code = $LASTEXITCODE
    $value = $Selector.Substring($Selector.IndexOf('=') + 1)
    if ($code -eq 0) {
        if ($output -match [regex]::Escape($value)) { return $output }
        return $null
    }
    # netsh reports missing entries as exit 1 on some Windows versions, 2 on others.
    # Confirm absence with a successful enumeration; never suppress a failed enumeration.
    $all = & netsh.exe http show $Kind 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { throw "netsh show $Kind falhou ($LASTEXITCODE): $all" }
    if ($all -match [regex]::Escape($value)) { throw "netsh show $Kind $Selector falhou ($code): $output" }
    return $null
}

function Read-Ini([string]$Path) {
    $values = @{}
    if (Test-Path $Path) {
        $section = ''
        foreach ($line in Get-Content $Path -Encoding UTF8) {
            if ($line -match '^\s*\[(.+)\]\s*$') { $section = $Matches[1]; continue }
            if ($section -eq 'Server' -and $line -match '^\s*([^=;#]+?)\s*=\s*(.*)$') { $values[$Matches[1]] = $Matches[2].Trim() }
        }
    }
    return $values
}

function Write-Ini([string]$Path, [System.Collections.Specialized.OrderedDictionary]$Values) {
    # Atualiza só as chaves gerenciadas da seção [Server]; o resto do arquivo é preservado.
    $lines = New-Object System.Collections.Generic.List[string]
    if (Test-Path $Path) { foreach ($line in Get-Content $Path -Encoding UTF8) { $lines.Add($line) } }
    $start = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\s*\[Server\]\s*$') { $start = $i; break } }
    if ($start -lt 0) { $lines.Add('[Server]'); $start = $lines.Count - 1 }
    $end = $lines.Count
    for ($i = $start + 1; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\s*\[') { $end = $i; break } }
    foreach ($key in $Values.Keys) {
        $text = "$key=$($Values[$key])"
        $found = $false
        for ($i = $start + 1; $i -lt $end; $i++) {
            if ($lines[$i] -match "^\s*$([regex]::Escape($key))\s*=") { $lines[$i] = $text; $found = $true; break }
        }
        if (-not $found) { $lines.Insert($end, $text); $end++ }
    }
    [IO.File]::WriteAllLines($Path, $lines, (New-Object Text.UTF8Encoding($false)))
}

function Get-LanAddresses {
    Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and $_.AddressState -eq 'Preferred' } |
        Select-Object -ExpandProperty IPAddress -Unique
}

function Get-NamesTag([string[]]$Names) {
    $sha = [Security.Cryptography.SHA256]::Create()
    $bytes = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes(($Names | Sort-Object) -join ','))
    return ([BitConverter]::ToString($bytes) -replace '-', '').Substring(0, 12)
}

function Remove-UrlAcls([int[]]$Ports) {
    foreach ($p in $Ports) {
        foreach ($url in @("http://+:$p/", "https://+:$p/")) {
            if (Get-HttpEntry 'urlacl' "url=$url") {
                Invoke-Netsh @('http', 'delete', 'urlacl', "url=$url") | Out-Null
            }
        }
    }
}

function Stop-ServerService {
    $service = Get-Service -Name $Name -ErrorAction SilentlyContinue
    if ($service -and $service.Status -ne 'Stopped') {
        $serviceProcessId = (Get-CimInstance Win32_Service -Filter "Name='$Name'").ProcessId
        Stop-Service -Name $Name -Force
        (Get-Service $Name).WaitForStatus('Stopped', '00:00:30')
        # SCM Stopped can precede process exit; do not copy over DLLs still in use.
        if ($serviceProcessId -gt 0) {
            $process = Get-Process -Id $serviceProcessId -ErrorAction SilentlyContinue
            if ($process) { $process | Wait-Process -Timeout 60 }
        }
    }
}

# ---- Desinstalação ---------------------------------------------------------------------------
if ($Uninstall) {
    $current = Read-Ini $IniPath
    $ports = @($Port, $HttpsPort)
    if ($current.ContainsKey('Port')) { $ports += [int]$current['Port'] }
    if ($current.ContainsKey('HttpsPort') -and [int]$current['HttpsPort'] -gt 0) { $ports += [int]$current['HttpsPort'] }
    $ports = $ports | Select-Object -Unique

    Step "Serviço $Name"
    if (Get-Service -Name $Name -ErrorAction SilentlyContinue) {
        & $ServiceScript -Uninstall -Name $Name
    }
    Step 'Firewall'
    Get-NetFirewallRule -Group $FirewallGroup -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    Step 'HTTP.sys (URL ACL e associação SSL)'
    Remove-UrlAcls $ports
    foreach ($p in $ports) {
        $binding = Get-HttpEntry 'sslcert' "ipport=0.0.0.0:$p"
        if ($binding -and $binding -match [regex]::Escape($AppId)) {
            Invoke-Netsh @('http', 'delete', 'sslcert', "ipport=0.0.0.0:$p") | Out-Null
        }
    }
    if ($RemoveCertificates) {
        Step 'Certificados'
        Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.FriendlyName -eq $ServerFriendly -or $_.FriendlyName -like "$ServerFriendly *" -or $_.FriendlyName -eq $CaFriendly } | Remove-Item
        Get-ChildItem Cert:\LocalMachine\Root | Where-Object { $_.FriendlyName -eq $CaFriendly } | Remove-Item
        if (Test-Path $CaFile) { Remove-Item $CaFile -Force }
    }
    if ($RemoveFiles -and (Test-Path $InstallDir)) {
        Step "Arquivos em $InstallDir"
        Remove-Item $InstallDir -Recurse -Force
    }
    Write-Host "RhemAlice-Food removido. Dados e configuração preservados em $DataDir."
    exit 0
}

# ---- Instalação / atualização ----------------------------------------------------------------
if (-not $PackageDir) {
    $PackageDir = if ($env:RHEMALICE_FOOD_BUILD_DIR) { $env:RHEMALICE_FOOD_BUILD_DIR } else { Join-Path (Split-Path -Parent $PSScriptRoot) 'build\delphi' }
}
# Repair/update keeps existing managed settings unless explicitly overridden.
$current = Read-Ini $IniPath
foreach ($key in @('Port', 'HttpsPort', 'PublicHost')) {
    if (-not $PSBoundParameters.ContainsKey($key) -and $current.ContainsKey($key)) {
        Set-Variable -Name $key -Value $current[$key]
    }
}
if ($Port -eq $HttpsPort) { throw '-Port e -HttpsPort devem ser diferentes.' }
if (-not $PSBoundParameters.ContainsKey('HostNames') -and $current.ContainsKey('AllowedHosts')) {
    $HostNames = @($current['AllowedHosts'] -split ',' | Where-Object { $_ -notmatch '^\d{1,3}(\.\d{1,3}){3}$' })
}
if (-not $PSBoundParameters.ContainsKey('CertificateThumbprint') -and $current.ContainsKey('CertificateThumbprint')) {
    $CertificateThumbprint = $current['CertificateThumbprint']
}
$PackageDir = (Resolve-Path $PackageDir).Path
foreach ($required in @('RhemAliceFood.Server.exe', 'libsodium.dll', 'firebird')) {
    if (-not (Test-Path (Join-Path $PackageDir $required))) { throw "Pacote incompleto: falta $required em $PackageDir." }
}
if (-not (Test-Path (Join-Path $PackageDir 'web\index.html'))) {
    Write-Warning 'O pacote não tem a pasta web (npm run build + build-delphi.cmd): a PWA não será publicada.'
}

Step "Binários em $InstallDir"
Stop-ServerService
New-Item -ItemType Directory -Force $InstallDir | Out-Null
$exclude = @('RhemAliceFood.Tests.exe', 'RhemAliceFood.Desktop.TestRunner.exe', 'RhemAliceFood.ComponentGallery.exe',
             'RhemAliceFood.HttpProbe.exe', 'RhemAliceFood.CryptoProbe.exe', 'RhemAliceFood.DbProbe.exe', '*.ini', '*.res', '*.log', '*.fdb', '*.fbk')
& robocopy.exe $PackageDir $InstallDir /E /R:3 /W:2 /NFL /NDL /NJH /NJS /NP /XD dcu __history __recovery /XF @exclude | Out-Null
if ($LASTEXITCODE -ge 8) { throw "Falha ao copiar o pacote ($LASTEXITCODE)." }
if (Test-Path (Join-Path $PackageDir 'web')) {
    # A pasta web é espelhada (arquivos antigos do React saem).
    & robocopy.exe (Join-Path $PackageDir 'web') (Join-Path $InstallDir 'web') /MIR /R:3 /W:2 /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Falha ao copiar a pasta web ($LASTEXITCODE)." }
}

Step "Dados e configuração em $DataDir"
New-Item -ItemType Directory -Force $DataDir, $CertificatesDir | Out-Null
$computer = $env:COMPUTERNAME.ToLowerInvariant()
$fqdn = try { [Net.Dns]::GetHostEntry('').HostName.ToLowerInvariant() } catch { $computer }
$addresses = @(Get-LanAddresses)
$dnsNames = @('localhost', $computer, $fqdn) + $HostNames + @($PublicHost) |
    Where-Object { $_ } | ForEach-Object { $_.ToLowerInvariant() } | Select-Object -Unique
$ipNames = @('127.0.0.1') + $addresses | Select-Object -Unique
$allowed = @($dnsNames + $ipNames | Where-Object { $_ -notin @('localhost', '127.0.0.1') })
$settings = [ordered]@{
    DataDir      = $DataDir
    Bind         = '0.0.0.0'
    Port         = $Port
    HttpsPort    = $HttpsPort
    AllowedHosts = ($allowed -join ',')
    WebRoot      = (Join-Path $InstallDir 'web')
}
if ($PublicHost) { $settings['PublicHost'] = $PublicHost.ToLowerInvariant() }
if ($CertificateThumbprint) { $settings['CertificateThumbprint'] = $CertificateThumbprint }
Write-Ini $IniPath $settings

Step 'Certificado TLS'
if ($CertificateThumbprint) {
    $serverCert = Get-Item "Cert:\LocalMachine\My\$($CertificateThumbprint -replace '\s', '')" -ErrorAction SilentlyContinue
    if (-not $serverCert -or -not $serverCert.HasPrivateKey -or $serverCert.NotBefore -gt (Get-Date) -or $serverCert.NotAfter -le (Get-Date)) {
        throw 'O certificado informado não está válido em LocalMachine\My com chave privada.'
    }
} else {
    $ca = Get-ChildItem Cert:\LocalMachine\My |
        Where-Object { $_.FriendlyName -eq $CaFriendly -and $_.HasPrivateKey -and $_.NotAfter -gt (Get-Date).AddYears(1) } |
        Sort-Object NotAfter -Descending | Select-Object -First 1
    if (-not $ca) {
        $ca = New-SelfSignedCertificate -Type Custom -Subject "CN=RhemAlice-Food CA local ($computer)" -FriendlyName $CaFriendly `
            -KeyUsage CertSign, CRLSign, DigitalSignature -TextExtension @('2.5.29.19={critical}{text}ca=1&pathlength=0') `
            -KeyAlgorithm RSA -KeyLength 2048 -HashAlgorithm SHA256 -NotAfter (Get-Date).AddYears(10) `
            -KeyExportPolicy NonExportable -CertStoreLocation Cert:\LocalMachine\My
        Write-Host "   CA interna criada: $($ca.Thumbprint)"
    }
    # Confiável neste computador (Desktop e navegador do servidor) e publicada para os tablets.
    Export-Certificate -Cert $ca -FilePath $CaFile -Type CERT | Out-Null
    if (-not (Get-ChildItem Cert:\LocalMachine\Root | Where-Object Thumbprint -eq $ca.Thumbprint)) {
        $imported = Import-Certificate -FilePath $CaFile -CertStoreLocation Cert:\LocalMachine\Root
        $imported.FriendlyName = $CaFriendly
    }
    $tag = Get-NamesTag ($dnsNames + $ipNames)
    $friendly = "$ServerFriendly $tag"
    $serverCert = Get-ChildItem Cert:\LocalMachine\My |
        Where-Object { $_.FriendlyName -eq $friendly -and $_.HasPrivateKey -and $_.Issuer -eq $ca.Subject -and $_.NotAfter -gt (Get-Date).AddDays(30) } |
        Sort-Object NotAfter -Descending | Select-Object -First 1
    if (-not $serverCert) {
        $san = (($dnsNames | ForEach-Object { "DNS=$_" }) + ($ipNames | ForEach-Object { "IPAddress=$_" })) -join '&'
        $serverCert = New-SelfSignedCertificate -Type Custom -Signer $ca -Subject "CN=$computer" -FriendlyName $friendly `
            -TextExtension @("2.5.29.17={text}$san", '2.5.29.37={text}1.3.6.1.5.5.7.3.1') `
            -KeyUsage DigitalSignature, KeyEncipherment -KeyAlgorithm RSA -KeyLength 2048 -HashAlgorithm SHA256 `
            -NotAfter (Get-Date).AddDays(825) -KeyExportPolicy NonExportable -CertStoreLocation Cert:\LocalMachine\My
        Write-Host "   Certificado do servidor criado: $($serverCert.Thumbprint) ($($dnsNames + $ipNames -join ', '))"
    }
}

Step "HTTP.sys: associação SSL 0.0.0.0:$HttpsPort e URL ACL"
$binding = Get-HttpEntry 'sslcert' "ipport=0.0.0.0:$HttpsPort"
if ($binding) {
    if ($binding -notmatch [regex]::Escape($AppId)) { throw "Porta TLS $HttpsPort pertence a outro aplicativo." }
    if ($binding -notmatch [regex]::Escape($serverCert.Thumbprint)) {
        Invoke-Netsh @('http', 'update', 'sslcert', "ipport=0.0.0.0:$HttpsPort", "certhash=$($serverCert.Thumbprint)", "appid=$AppId", 'certstorename=MY') | Out-Null
    }
} else {
    Invoke-Netsh @('http', 'add', 'sslcert', "ipport=0.0.0.0:$HttpsPort", "certhash=$($serverCert.Thumbprint)", "appid=$AppId", 'certstorename=MY') | Out-Null
}
foreach ($url in @("http://+:$Port/", "https://+:$HttpsPort/")) {
    $acl = Get-HttpEntry 'urlacl' "url=$url"
    if (-not $acl) {
        Invoke-Netsh @('http', 'add', 'urlacl', "url=$url", "sddl=$UrlAclSddl") | Out-Null
    } elseif ($acl -notmatch [regex]::Escape($UrlAclSddl)) { throw "URL ACL incompatível em $url : $acl" }
}
if (-not $CertificateThumbprint) {
    # Certificados antigos deste servidor (nomes ou IPs que mudaram) saem depois da nova associação.
    Get-ChildItem Cert:\LocalMachine\My |
        Where-Object { $_.FriendlyName -like "$ServerFriendly *" -and $_.Thumbprint -ne $serverCert.Thumbprint } | Remove-Item
}

Step "Firewall: TCP $Port e $HttpsPort (Domínio, Privado)"
foreach ($endpoint in @(@{Label='HTTP'; Port=$Port}, @{Label='HTTPS'; Port=$HttpsPort})) {
    $display = "RhemAlice-Food $($endpoint.Label) ($($endpoint.Port))"
    $rules = @(Get-NetFirewallRule -Group $FirewallGroup -ErrorAction SilentlyContinue | Where-Object DisplayName -eq $display)
    if ($rules.Count -eq 0) {
        New-NetFirewallRule -DisplayName $display -Group $FirewallGroup -Direction Inbound -Protocol TCP `
            -LocalPort $endpoint.Port -Profile Domain, Private -Action Allow | Out-Null
    } else {
        $rules | Set-NetFirewallRule -Enabled True -Direction Inbound -Profile Domain, Private -Action Allow
        $rules | Get-NetFirewallPortFilter | Set-NetFirewallPortFilter -Protocol TCP -LocalPort $endpoint.Port
    }
}
$public = Get-NetConnectionProfile -ErrorAction SilentlyContinue | Where-Object NetworkCategory -eq 'Public'
if ($public) {
    Write-Warning "A rede '$($public.Name -join ', ')' está como Pública: os tablets não alcançam o servidor. Mude para Privada (Configurações > Rede)."
}

Step "Serviço $Name"
& $ServiceScript -BinaryPath (Join-Path $InstallDir 'RhemAliceFood.Server.exe') -Name $Name -NoStart
Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$Name" -Name Environment -Type MultiString `
    -Value @("RHEMALICE_FOOD_CONFIG=$IniPath")
if ($NoStart) {
    Write-Host 'Serviço configurado (não iniciado: -NoStart).'
    exit 0
}
Start-Service -Name $Name
(Get-Service $Name).WaitForStatus('Running', '00:00:30')

Step 'Conferindo HTTP e HTTPS /health'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$healthy = $false
for ($i = 0; $i -lt 60 -and -not $healthy; $i++) {
    try {
        $response = Invoke-WebRequest -UseBasicParsing -TimeoutSec 5 "https://localhost:$HttpsPort/health"
        $http = Invoke-WebRequest -UseBasicParsing -TimeoutSec 5 "http://127.0.0.1:$Port/health"
        $healthy = $response.StatusCode -eq 200 -and $http.StatusCode -eq 200 -and `
            ($response.Content | ConvertFrom-Json).status -eq 'ok' -and `
            ($http.Content | ConvertFrom-Json).status -eq 'ok' -and (Get-Service $Name).Status -eq 'Running'
    } catch { Start-Sleep -Milliseconds 500 }
}
if (-not $healthy) {
    throw "O serviço não respondeu com status=ok em http://127.0.0.1:$Port/health e https://localhost:$HttpsPort/health. Veja os logs em $DataDir\logs."
}
$first = if ($PublicHost) { $PublicHost } elseif ($addresses) { $addresses[0] } else { $computer }
Write-Host ''
Write-Host "Pronto. Tablets: https://$($first):$HttpsPort/tablet"
if (-not $CertificateThumbprint) {
    Write-Host "Certificado da CA para os tablets: http://$($first):$Port/rhemalice-food-ca.crt"
}
Write-Host "Configuração: $IniPath. Desinstalar: install-server.ps1 -Uninstall"
