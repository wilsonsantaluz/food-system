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
    [string]$EstablishmentName = '',
    [string]$ServerIp = '',
    [string]$InstallationId = '',
    [switch]$NewCertificateAuthority,
    [switch]$LoadDemo,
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

function Remove-IniKey([string]$Path, [string]$Key) {
    if (-not (Test-Path $Path)) { return }
    $lines = New-Object System.Collections.Generic.List[string]
    $section = ''
    foreach ($line in Get-Content $Path -Encoding UTF8) {
        if ($line -match '^\s*\[(.+)\]\s*$') { $section = $Matches[1] }
        if ($section -eq 'Server' -and $line -match "^\s*$([regex]::Escape($Key))\s*=") { continue }
        $lines.Add($line)
    }
    [IO.File]::WriteAllLines($Path, $lines, (New-Object Text.UTF8Encoding($false)))
}

# Rede local (0) antes de outros (1) e de VPN/sobreposição (2: 26/8 Radmin/Hamachi, 25/8, 100.64/10, 198.18/15).
function Get-AddressRank([string]$Address) {
    $o = $Address.Split('.') | ForEach-Object { [int]$_ }
    if (($o[0] -eq 192 -and $o[1] -eq 168) -or $o[0] -eq 10 -or ($o[0] -eq 172 -and $o[1] -ge 16 -and $o[1] -le 31)) { return 0 }
    if ($o[0] -eq 26 -or $o[0] -eq 25 -or ($o[0] -eq 100 -and $o[1] -ge 64 -and $o[1] -le 127) -or ($o[0] -eq 198 -and ($o[1] -eq 18 -or $o[1] -eq 19))) { return 2 }
    return 1
}

function Get-LanAddresses {
    Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and $_.AddressState -eq 'Preferred' } |
        Select-Object -ExpandProperty IPAddress -Unique |
        Sort-Object { Get-AddressRank $_ }
}

function Test-IsIpv4([string]$Text) {
    return $Text -match '^\d{1,3}(\.\d{1,3}){3}$'
}

function Get-NamesTag([string[]]$Names) {
    $sha = [Security.Cryptography.SHA256]::Create()
    $bytes = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes(($Names | Sort-Object) -join ','))
    return ([BitConverter]::ToString($bytes) -replace '-', '').Substring(0, 12)
}

function Get-ServiceConfigPath([string]$ServiceName) {
    $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$ServiceName"
    if (-not (Test-Path $key)) { return '' }
    $environment = (Get-ItemProperty -LiteralPath $key -Name Environment -ErrorAction SilentlyContinue).Environment
    foreach ($line in @($environment)) {
        if ($line -match '^\s*RHEMALICE_FOOD_CONFIG\s*=\s*(.+)$') { return $Matches[1].Trim() }
    }
    return ''
}

# A instalação existente manda no caminho dos dados: o serviço pode apontar para outro .ini
# (RHEMALICE_FOOD_CONFIG). Sem serviço, -DataDir explícito nunca é trocado pelo .ini padrão.
$DefaultIniPath = Join-Path (Join-Path $env:ProgramData 'RhemAliceFood') 'RhemAliceFood.Server.ini'
$IniPath = Join-Path $DataDir 'RhemAliceFood.Server.ini'
$serviceObject = Get-Service -Name $Name -ErrorAction SilentlyContinue
$serviceIni = ''
if ($serviceObject) { $serviceIni = Get-ServiceConfigPath $Name }
if ($serviceIni) {
    $IniPath = $serviceIni
} elseif (-not $serviceObject -and -not $PSBoundParameters.ContainsKey('DataDir')) {
    $IniPath = $DefaultIniPath
}
$existingIni = Read-Ini $IniPath
if ($serviceIni -and $existingIni.ContainsKey('DataDir') -and $existingIni['DataDir']) {
    $DataDir = $existingIni['DataDir']
    $IniPath = Join-Path $DataDir 'RhemAliceFood.Server.ini'
}
$CertificatesDir = Join-Path $DataDir 'certificates'
$CaFile = Join-Path $CertificatesDir 'rhemalice-food-ca.crt'
# Instalação existente = serviço registrado OU banco com conteúdo. Restos de uma desinstalação manual
# (.ini, certificados) sem serviço nem banco são instalação nova: reaproveitam .ini e certificados válidos
# (chamado #9). Serviço sem banco continua abortando em Test-DatabaseFile (proteção).
$DatabaseFile = Join-Path $DataDir 'rhemalice-food.fdb'
$HasDatabase = (Test-Path $DatabaseFile) -and ((Get-Item $DatabaseFile).Length -gt 0)
$IsExisting = [bool]((Get-Service -Name $Name -ErrorAction SilentlyContinue) -or $HasDatabase)
if (-not $EstablishmentName -and $existingIni.ContainsKey('EstablishmentName')) {
    $EstablishmentName = $existingIni['EstablishmentName']
}
if (-not $ServerIp -and $existingIni.ContainsKey('ServerIp')) { $ServerIp = $existingIni['ServerIp'] }
if (-not $InstallationId -and $existingIni.ContainsKey('InstallationId')) {
    $InstallationId = $existingIni['InstallationId']
}
if (-not $EstablishmentName) { $EstablishmentName = $env:COMPUTERNAME }
if ($ServerIp -and $ServerIp -notmatch '^\d{1,3}(\.\d{1,3}){3}$') {
    throw "IP local inválido: '$ServerIp'."
}
if (-not $InstallationId) { $InstallationId = [guid]::NewGuid().ToString() }
if ($InstallationId -notmatch '^[0-9a-fA-F-]{36}$') { throw "Identificador de instalação inválido." }

function Test-DatabaseFile([string]$Path) {
    if (-not (Test-Path $Path) -or (Get-Item $Path).Length -le 0) {
        throw "Banco de dados da instalação não localizado ou vazio em $Path. Atualização abortada; nada foi alterado."
    }
}

function Test-DatabaseReadable([string]$Path, [string[]]$GBakCandidates) {
    $gbak = $GBakCandidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
    if (-not $gbak) {
        throw 'gbak.exe não encontrado para validar o banco existente; atualização abortada.'
    }
    $probe = Join-Path $env:TEMP ('rhemalice-dbcheck-' + [guid]::NewGuid().ToString('N') + '.fbk')
    try {
        & $gbak -b -g -user SYSDBA $Path $probe 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $probe) -or (Get-Item $probe).Length -le 0) {
            throw "O banco $Path não pôde ser aberto/validado (gbak $LASTEXITCODE). Atualização abortada."
        }
    } finally {
        if (Test-Path $probe) { Remove-Item $probe -Force -ErrorAction SilentlyContinue }
    }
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
    # Parada robusta: normal, timeout, PID do serviço validado e encerramento só desse processo.
    $expected = Join-Path $InstallDir 'RhemAliceFood.Server.exe'
    if (-not (Test-Path $expected)) { $expected = '' }
    & $ServiceScript -Stop -Name $Name -BinaryPath $expected
    if ($LASTEXITCODE -ne 0) {
        throw "O serviço $Name não pôde ser parado com segurança. Reinicie o Windows e tente novamente."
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
    Unregister-ScheduledTask -TaskName "RhemAlice-Food renovacao certificado ($Name)" -Confirm:$false -ErrorAction SilentlyContinue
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
if (-not $PSBoundParameters.ContainsKey('CertificateThumbprint') -and -not $NewCertificateAuthority -and
    $current.ContainsKey('CertificateThumbprint')) {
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
if ($IsExisting) {
    $database = Join-Path $DataDir 'rhemalice-food.fdb'
    Test-DatabaseFile $database
    Stop-ServerService
    Test-DatabaseReadable $database @(
        (Join-Path $InstallDir 'firebird\gbak.exe'),
        (Join-Path $PackageDir 'firebird\gbak.exe'))
} else {
    Stop-ServerService
}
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
    Where-Object { $_ -and -not (Test-IsIpv4 $_) } | ForEach-Object { $_.ToLowerInvariant() } | Select-Object -Unique
$ipNames = @('127.0.0.1') + $addresses + @($ServerIp) | Where-Object { $_ } | Select-Object -Unique
$allowed = @(($dnsNames + $ipNames) | Where-Object { $_ -notin @('localhost', '127.0.0.1') } | Select-Object -Unique)
$settings = [ordered]@{
    DataDir           = $DataDir
    Bind              = '0.0.0.0'
    Port              = $Port
    HttpsPort         = $HttpsPort
    AllowedHosts      = ($allowed -join ',')
    WebRoot           = (Join-Path $InstallDir 'web')
    EstablishmentName = $EstablishmentName
    InstallationId    = $InstallationId
}
if ($ServerIp) { $settings['ServerIp'] = $ServerIp }
if ($PublicHost) { $settings['PublicHost'] = $PublicHost.ToLowerInvariant() }
elseif ($ServerIp) { $settings['PublicHost'] = $ServerIp }
if ($CertificateThumbprint) { $settings['CertificateThumbprint'] = $CertificateThumbprint }
Write-Ini $IniPath $settings

Step 'Certificado TLS'
if ($CertificateThumbprint) {
    # Certificado de domínio público já importado: preservado; a migração para CA local é explícita.
    $serverCert = Get-Item "Cert:\LocalMachine\My\$($CertificateThumbprint -replace '\s', '')" -ErrorAction SilentlyContinue
    if (-not $serverCert -or -not $serverCert.HasPrivateKey -or $serverCert.NotBefore -gt (Get-Date) -or $serverCert.NotAfter -le (Get-Date)) {
        throw 'O certificado informado não está válido em LocalMachine\My com chave privada.'
    }
} else {
    $safeName = ($EstablishmentName -replace '[^A-Za-z0-9 ._-]', '').Trim()
    if (-not $safeName) { $safeName = $computer }
    if ($safeName.Length -gt 60) { $safeName = $safeName.Substring(0, 60) }
    $ca = $null
    $savedCaThumb = $existingIni['CaThumbprint']
    if ($savedCaThumb) {
        $ca = Get-Item "Cert:\LocalMachine\My\$($savedCaThumb -replace '\s', '')" -ErrorAction SilentlyContinue
        if ($ca -and (-not $ca.HasPrivateKey -or $ca.Subject -notlike '*CA*')) { $ca = $null }
    }
    if (-not $ca) {
        $ca = Get-ChildItem Cert:\LocalMachine\My |
            Where-Object { $_.FriendlyName -eq $CaFriendly -and $_.HasPrivateKey } |
            Sort-Object NotAfter -Descending | Select-Object -First 1
    }
    if ($ca -and $ca.NotAfter -le (Get-Date)) {
        if (-not $NewCertificateAuthority) {
            throw "A CA da instalação venceu em $($ca.NotAfter). Atualização abortada; reemita a CA com a opção explícita de migração."
        }
        $ca = $null
    }
    if (-not $ca) {
        if ($IsExisting -and -not $NewCertificateAuthority) {
            throw 'A CA desta instalação não foi encontrada. Nada foi alterado; use a migração explícita para gerar outra CA.'
        }
        $ca = New-SelfSignedCertificate -Type Custom -Subject "CN=RhemAlice-Food CA local - $safeName" -FriendlyName $CaFriendly `
            -KeyUsage CertSign, CRLSign, DigitalSignature -TextExtension @('2.5.29.19={critical}{text}ca=1&pathlength=0') `
            -KeyAlgorithm RSA -KeyLength 2048 -HashAlgorithm SHA256 -NotAfter (Get-Date).AddYears(10) `
            -KeyExportPolicy NonExportable -CertStoreLocation Cert:\LocalMachine\My
        Write-Host "   CA interna criada: $($ca.Thumbprint)"
    }
    # O certificado público da CA vai para os dispositivos; a chave privada fica só nesta máquina.
    Export-Certificate -Cert $ca -FilePath $CaFile -Type CERT | Out-Null
    if (-not (Get-ChildItem Cert:\LocalMachine\Root | Where-Object Thumbprint -eq $ca.Thumbprint)) {
        $imported = Import-Certificate -FilePath $CaFile -CertStoreLocation Cert:\LocalMachine\Root
        $imported.FriendlyName = $CaFriendly
    }
    $tag = Get-NamesTag ($dnsNames + $ipNames + @($safeName))
    $friendly = "$ServerFriendly $tag"
    $serverCert = $null
    $savedServerThumb = $existingIni['ServerThumbprint']
    if ($savedServerThumb) {
        $serverCert = Get-Item "Cert:\LocalMachine\My\$($savedServerThumb -replace '\s', '')" -ErrorAction SilentlyContinue
        if ($serverCert -and ($serverCert.FriendlyName -ne $friendly -or $serverCert.Issuer -ne $ca.Subject -or
            -not $serverCert.HasPrivateKey -or $serverCert.NotAfter -le (Get-Date).AddDays(30))) { $serverCert = $null }
    }
    if (-not $serverCert) {
        $serverCert = Get-ChildItem Cert:\LocalMachine\My |
            Where-Object { $_.FriendlyName -eq $friendly -and $_.HasPrivateKey -and $_.Issuer -eq $ca.Subject -and
                $_.NotAfter -gt (Get-Date).AddDays(30) } |
            Sort-Object NotAfter -Descending | Select-Object -First 1
    }
    if (-not $serverCert) {
        $san = (($dnsNames | ForEach-Object { "DNS=$_" }) + ($ipNames | ForEach-Object { "IPAddress=$_" })) -join '&'
        $serverCert = New-SelfSignedCertificate -Type Custom -Signer $ca -Subject "CN=$safeName" -FriendlyName $friendly `
            -TextExtension @("2.5.29.17={text}$san", '2.5.29.37={text}1.3.6.1.5.5.7.3.1') `
            -KeyUsage DigitalSignature, KeyEncipherment -KeyAlgorithm RSA -KeyLength 2048 -HashAlgorithm SHA256 `
            -NotAfter (Get-Date).AddDays(365) -KeyExportPolicy NonExportable -CertStoreLocation Cert:\LocalMachine\My
        Write-Host "   Certificado do servidor criado: $($serverCert.Thumbprint) ($($dnsNames + $ipNames -join ', '))"
    }
    $settings = [ordered]@{
        CaThumbprint     = $ca.Thumbprint
        ServerThumbprint = $serverCert.Thumbprint
    }
    Write-Ini $IniPath $settings
    Remove-IniKey $IniPath 'CertificateThumbprint'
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
if ($LoadDemo) {
    # Só em instalação nova: se já existe banco, os dados de exemplo nunca são misturados a ele.
    Step 'Restaurante de demonstração'
    $hasDatabase = [bool](Get-ChildItem -Path $DataDir -Filter '*.fdb' -ErrorAction SilentlyContinue)
    $adminTool = Join-Path $InstallDir 'RhemAliceFood.AdminTool.exe'
    if ($hasDatabase) {
        Write-Warning 'Já existe banco de dados neste computador; a demonstração não foi carregada.'
    } elseif (-not (Test-Path $adminTool)) {
        Write-Warning 'AdminTool ausente do pacote; a demonstração não foi carregada.'
    } else {
        $env:RHEMALICE_FOOD_DATA_DIR = $DataDir  # o AdminTool lê o diretório de dados, não o .ini
        'CARREGAR EXEMPLO' | & $adminTool sample
        if ($LASTEXITCODE -ne 0) { Write-Warning "Falha ao carregar a demonstração (código $LASTEXITCODE); a instalação segue sem ela." }
    }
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
$first = if ($ServerIp) { $ServerIp } elseif ($PublicHost) { $PublicHost } elseif ($addresses) { $addresses[0] } else { $computer }
if (-not $CertificateThumbprint) {
    Step 'Renovação automática do certificado (tarefa local)'
    $renewScript = Join-Path $InstallDir 'scripts\renew-certificate.ps1'
    if (Test-Path $renewScript) {
        $taskName = "RhemAlice-Food renovacao certificado ($Name)"
        try {
            $action = New-ScheduledTaskAction -Execute (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') `
                -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$renewScript`" -Name $Name -IniPath `"$IniPath`""
            $trigger = New-ScheduledTaskTrigger -Daily -At '03:00'
            $principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
            Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Force `
                -Description 'Renova o certificado HTTPS local com a CA da instalação quando faltarem 30 dias.' | Out-Null
            Write-Host '   Tarefa de renovação diária registrada (sem internet).'
        } catch {
            Write-Warning "Tarefa de renovação não registrada: $($_.Exception.Message)"
        }
    } else {
        Write-Warning 'renew-certificate.ps1 ausente no pacote; a renovação automática não foi agendada.'
    }
}
Write-Host ''
Write-Host "Pronto. Tablets: https://$($first):$HttpsPort/tablet"
if (-not $CertificateThumbprint) {
    Write-Host "Página de configuração dos dispositivos: http://$($first):$Port/setup"
    Write-Host "Certificado da CA para os tablets: http://$($first):$Port/rhemalice-food-ca.crt"
}
Write-Host "Configuração: $IniPath. Desinstalar: install-server.ps1 -Uninstall"
