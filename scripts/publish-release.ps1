<#
.SYNOPSIS
  Gera e publica uma versão do RhemAlice-Food para o Setup (instalar/atualizar pela internet).

.DESCRIPTION
  1. Monta o pacote a partir do build (build-delphi.cmd, com a pasta web do React): executáveis,
     firebird, fiscal, web, styles, licenças, version.txt e scripts\install-server.ps1 +
     install-service.ps1 (usados pelo Setup). Nunca inclui .ini, dcu, logs nem executáveis de teste.
  2. Gera rhemalice-food-<versão>.zip, RhemAliceFood.Setup-<versão>.exe e latest.json (versão, arquivos,
     tamanho, SHA-256), assinado com ECDSA P-256 (latest.json.sig, Base64 de r||s). O Setup só aceita um
     manifesto com assinatura válida para a chave pública embutida nele, e só instala arquivos cujo
     SHA-256 bate com o manifesto.
  3. -Upload: envia por scp para o servidor de releases (arquivos versionados primeiro; manifesto e
     assinatura por último, trocados juntos com mv, para o Setup nunca ver um par incompleto).

  Chave de assinatura: arquivo protegido pelo DPAPI do usuário atual (padrão
  %APPDATA%\RhemAliceFood\release-signing.key). -NewKey cria uma e mostra a chave pública para
  colocar em RhemAliceFood.Setup.Release.pas (ReleasePublicKey). Faça cópia do arquivo: perdendo a
  chave, os Setups já distribuídos deixam de aceitar novas versões e será preciso redistribuir o Setup.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\publish-release.ps1
  powershell -ExecutionPolicy Bypass -File scripts\publish-release.ps1 -Upload
  powershell -ExecutionPolicy Bypass -File scripts\publish-release.ps1 -Upload -RemotePassword 123456
  powershell -ExecutionPolicy Bypass -File scripts\publish-release.ps1 -Upload -PromptPassword
  powershell -ExecutionPolicy Bypass -File scripts\publish-release.ps1 -NewKey

  -Upload usa a chave OpenSSH quando -RemotePassword não é informado (ssh/scp -BatchMode).
  Com -RemotePassword (ou a variável RHEMALICE_FOOD_RELEASE_PASSWORD), o envio usa o sftpc.exe
  do Bitvise, que aceita autenticação por senha e usa as chaves/host keys do perfil do Bitvise.
#>
param(
    [string]$Version,
    [string]$BuildDir,
    [string]$Output,
    [string]$Notes = '',
    # UTF-8; texto mostrado ao usuario na janela de atualizacao do Desktop.
    [string]$NotesFile = '',
    [switch]$Upload,
    [string]$RemoteHost = 'oracle-ubuntu',
    [string]$RemotePath = '/srv/rhemalice-food/releases',
    [string]$RemotePassword = '',
    [switch]$PromptPassword,
    [string]$SftpClient = '',
    [string]$KeyFile = (Join-Path $env:APPDATA 'RhemAliceFood\release-signing.key'),
    [switch]$NewKey
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 3
Add-Type -AssemblyName System.Security
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Core
if ($NotesFile) { $Notes = [IO.File]::ReadAllText((Resolve-Path $NotesFile).Path, [Text.Encoding]::UTF8).Trim() }

$root = Split-Path -Parent $PSScriptRoot

function Get-SigningKey {
    if (-not (Test-Path $KeyFile)) { throw "Chave de assinatura não encontrada em $KeyFile. Rode com -NewKey uma única vez." }
    $blob = [Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($KeyFile), $null,
        [Security.Cryptography.DataProtectionScope]::CurrentUser)
    return [Security.Cryptography.CngKey]::Import($blob, [Security.Cryptography.CngKeyBlobFormat]::EccPrivateBlob)
}

function Get-PublicKeyText([Security.Cryptography.CngKey]$Key) {
    return [Convert]::ToBase64String($Key.Export([Security.Cryptography.CngKeyBlobFormat]::EccPublicBlob))
}

function Find-SftpClient {
    $candidates = @($SftpClient)
    $command = Get-Command sftpc.exe -ErrorAction SilentlyContinue
    if ($command) { $candidates += $command.Source }
    $candidates += (Join-Path ${env:ProgramFiles(x86)} 'Bitvise SSH Client\sftpc.exe')
    $candidates += (Join-Path $env:ProgramFiles 'Bitvise SSH Client\sftpc.exe')
    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path $candidate)) { return $candidate }
    }
    throw 'sftpc.exe do Bitvise não encontrado. Informe -SftpClient ou instale o Bitvise SSH Client.'
}

function Find-SExecClient {
    $candidates = @()
    $command = Get-Command sexec.exe -ErrorAction SilentlyContinue
    if ($command) { $candidates += $command.Source }
    $candidates += (Join-Path ${env:ProgramFiles(x86)} 'Bitvise SSH Client\sexec.exe')
    $candidates += (Join-Path $env:ProgramFiles 'Bitvise SSH Client\sexec.exe')
    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path $candidate)) { return $candidate }
    }
    throw 'sexec.exe do Bitvise não encontrado.'
}

function Invoke-Sftp([string]$Commands) {
    $arguments = @($RemoteHost, "-pw=$script:releasePassword", "-cmd=$Commands", '-progress=none')
    & $script:sftpClient @arguments | Out-Host
    return $LASTEXITCODE
}

function Invoke-SExec([string]$Command) {
    $arguments = @($RemoteHost, "-pw=$script:releasePassword", "-cmd=$Command", '-exitZero')
    & $script:execClient @arguments | Out-Host
    return $LASTEXITCODE
}

function Test-RemoteFile([string]$Name) {
    $code = Invoke-Sftp "stat $RemotePath/$Name"
    return $code -eq 0
}

$script:releasePassword = $RemotePassword
if (-not $script:releasePassword) { $script:releasePassword = $env:RHEMALICE_FOOD_RELEASE_PASSWORD }
if (-not $script:releasePassword -and $PromptPassword) {
    $secure = Read-Host -AsSecureString "Senha SSH de $RemoteHost"
    $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { $script:releasePassword = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer) }
}
$script:sftpClient = ''
$script:execClient = ''

if ($NewKey) {
    if (Test-Path $KeyFile) { throw "Já existe uma chave em $KeyFile; não sobrescrevo (os Setups distribuídos dependem dela)." }
    $parameters = New-Object Security.Cryptography.CngKeyCreationParameters
    $parameters.ExportPolicy = [Security.Cryptography.CngExportPolicies]::AllowPlaintextExport
    $key = [Security.Cryptography.CngKey]::Create([Security.Cryptography.CngAlgorithm]::ECDsaP256, [NullString]::Value, $parameters)
    $blob = $key.Export([Security.Cryptography.CngKeyBlobFormat]::EccPrivateBlob)
    New-Item -ItemType Directory -Force (Split-Path $KeyFile) | Out-Null
    [IO.File]::WriteAllBytes($KeyFile, [Security.Cryptography.ProtectedData]::Protect($blob, $null,
        [Security.Cryptography.DataProtectionScope]::CurrentUser))
    Write-Host "Chave criada em $KeyFile (protegida pelo DPAPI deste usuário). Faça uma cópia segura."
    Write-Host "Chave pública (ReleasePublicKey em RhemAliceFood.Setup.Release.pas):"
    Write-Host (Get-PublicKeyText $key)
    exit 0
}

if (-not $Version) { $Version = (Get-Content (Join-Path $root 'VERSION') -Raw).Trim() }
if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "Versão inválida: '$Version' (use major.minor.patch)." }
if (-not $BuildDir) {
    $BuildDir = if ($env:RHEMALICE_FOOD_BUILD_DIR) { $env:RHEMALICE_FOOD_BUILD_DIR } else { Join-Path $root 'build\delphi' }
}
if (-not $Output) { $Output = Join-Path $root 'build\releases' }
$BuildDir = (Resolve-Path $BuildDir).Path
foreach ($required in @('RhemAliceFood.Server.exe', 'RhemAliceFood.Desktop.exe', 'RhemAliceFood.AdminTool.exe',
                        'RhemAliceFood.Setup.exe', 'libsodium.dll', 'firebird', 'fiscal', 'web\index.html',
                        'web\manifest.webmanifest', 'web\sw.js')) {
    if (-not (Test-Path (Join-Path $BuildDir $required))) { throw "Build incompleto: falta $required em $BuildDir." }
}
& python.exe (Join-Path $PSScriptRoot 'test-setup-manifest.py') (Join-Path $BuildDir 'RhemAliceFood.Setup.exe')
if ($LASTEXITCODE -ne 0) { throw 'Setup sem manifesto requireAdministrator válido; publicação recusada.' }
$key = Get-SigningKey

New-Item -ItemType Directory -Force $Output | Out-Null
$zipName = "rhemalice-food-$Version.zip"
$setupName = "RhemAliceFood.Setup-$Version.exe"
foreach ($artifact in @($zipName, $setupName)) {
    if (Test-Path (Join-Path $Output $artifact)) { throw "Artefato já existe: $artifact. Use uma nova versão ou outra pasta de saída." }
}
if ($Upload) {
    if ($RemotePath -notmatch '^/[A-Za-z0-9_./-]+$') { throw 'RemotePath inválido.' }
    if ($script:releasePassword) {
        $script:sftpClient = Find-SftpClient
        $script:execClient = Find-SExecClient
        if ((Invoke-Sftp 'pwd') -ne 0) {
            throw 'Falha de conexão/autenticação no servidor de releases (sftpc/Bitvise).'
        }
        foreach ($name in @($zipName, $setupName)) {
            if (Test-RemoteFile $name) { throw "Destino já tem $name; use outra versão." }
        }
    } else {
        & ssh.exe -o BatchMode=yes $RemoteHost "test ! -e '$RemotePath/$zipName' && test ! -e '$RemotePath/$setupName'"
        if ($LASTEXITCODE -ne 0) { throw 'Destino inacessível ou versão já publicada; nenhum artefato foi enviado.' }
    }
}
$stage = Join-Path $Output "stage-$Version"
if (Test-Path $stage) { throw "Staging já existe: $stage. Use outra pasta de saída." }
New-Item -ItemType Directory -Force $stage, (Join-Path $stage 'scripts') | Out-Null
$exclude = @('RhemAliceFood.Tests.exe', 'RhemAliceFood.Desktop.TestRunner.exe', 'RhemAliceFood.ComponentGallery.exe',
             'RhemAliceFood.HttpProbe.exe', 'RhemAliceFood.CryptoProbe.exe', 'RhemAliceFood.DbProbe.exe',
             '*.ini', '*.res', '*.log', '*.map', '*.fdb', 'demo-credentials.txt',
             # Fontes e artefatos de compilação não integram o pacote de instalação.
             '*.pas', '*.dfm', '*.dpr', '*.dproj', '*.dpk', '*.inc', '*.drc', '*.dcp', '*.dcpil', '*.local')
& robocopy.exe $BuildDir $stage /E /R:2 /W:1 /NFL /NDL /NJH /NJS /NP /XD dcu __history __recovery evidence /XF @exclude | Out-Null
if ($LASTEXITCODE -ge 8) { throw "Falha ao montar o pacote ($LASTEXITCODE)." }
Copy-Item (Join-Path $PSScriptRoot 'install-server.ps1'), (Join-Path $PSScriptRoot 'install-service.ps1'),
    (Join-Path $PSScriptRoot 'renew-certificate.ps1') (Join-Path $stage 'scripts')
[IO.File]::WriteAllText((Join-Path $stage 'version.txt'), $Version, (New-Object Text.UTF8Encoding($false)))

$zip = Join-Path $Output $zipName
$setup = Join-Path $Output $setupName
[IO.Compression.ZipFile]::CreateFromDirectory($stage, $zip, [IO.Compression.CompressionLevel]::Optimal, $false)
Copy-Item (Join-Path $BuildDir 'RhemAliceFood.Setup.exe') $setup
Remove-Item $stage -Recurse -Force

function Describe-File([string]$Path) {
    [ordered]@{
        file   = (Split-Path $Path -Leaf)
        sha256 = (Get-FileHash $Path -Algorithm SHA256).Hash.ToLowerInvariant()
        size   = (Get-Item $Path).Length
    }
}
$manifest = [ordered]@{
    product      = 'RhemAlice-Food'
    version      = $Version
    published_at = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    notes        = $Notes
    package      = Describe-File $zip
    setup        = Describe-File $setup
}
$json = ($manifest | ConvertTo-Json -Depth 4)
$bytes = (New-Object Text.UTF8Encoding($false)).GetBytes($json)
$ecdsa = New-Object Security.Cryptography.ECDsaCng($key)
$ecdsa.HashAlgorithm = [Security.Cryptography.CngAlgorithm]::Sha256
$signature = $ecdsa.SignData($bytes)
if (-not $ecdsa.VerifyData($bytes, $signature)) { throw 'A assinatura gerada não confere.' }
[IO.File]::WriteAllBytes((Join-Path $Output 'latest.json'), $bytes)
[IO.File]::WriteAllText((Join-Path $Output 'latest.json.sig'), [Convert]::ToBase64String($signature), (New-Object Text.UTF8Encoding($false)))
Write-Host "Versão $Version pronta em $Output"
Write-Host "  $zipName  ($([math]::Round((Get-Item $zip).Length / 1MB, 1)) MB)"
Write-Host "  $setupName"
Write-Host "  latest.json + latest.json.sig (chave pública $((Get-PublicKeyText $key).Substring(0, 16))...)"

if ($Upload) {
    Write-Host "Enviando para ${RemoteHost}:$RemotePath ..."
    if ($script:releasePassword) {
        $commands = 'cd ' + $RemotePath + '; lcd \"' + $Output + '\"; put \"' + $zipName + '\"; put \"' +
            $setupName + '\"; put \"' + $setupName + '\" RhemAliceFood.Setup.exe -o; put \"latest.json\" latest.json.new -o; ' +
            'put \"latest.json.sig\" latest.json.sig.new -o'
        if ((Invoke-Sftp $commands) -ne 0) { throw 'Envio por sftpc/Bitvise falhou; o manifesto anterior não foi trocado.' }
        $move = "cd $RemotePath && mv -f latest.json.sig.new latest.json.sig && mv -f latest.json.new latest.json"
        if ((Invoke-SExec $move) -ne 0) { throw 'Troca do manifesto por sexec/Bitvise falhou.' }
    } else {
        & scp.exe -q $zip $setup "${RemoteHost}:$RemotePath/"
        if ($LASTEXITCODE -ne 0) { throw "scp dos pacotes falhou ($LASTEXITCODE)." }
        & scp.exe -q (Join-Path $Output 'latest.json') "${RemoteHost}:$RemotePath/latest.json.new"
        if ($LASTEXITCODE -ne 0) { throw "scp do manifesto falhou ($LASTEXITCODE)." }
        & scp.exe -q (Join-Path $Output 'latest.json.sig') "${RemoteHost}:$RemotePath/latest.json.sig.new"
        if ($LASTEXITCODE -ne 0) { throw "scp da assinatura falhou ($LASTEXITCODE)." }
        $rp = $RemotePath
        & ssh.exe $RemoteHost "cd $rp && cp -f $setupName RhemAliceFood.Setup.exe.new && mv -f RhemAliceFood.Setup.exe.new RhemAliceFood.Setup.exe && mv -f latest.json.sig.new latest.json.sig && mv -f latest.json.new latest.json"
        if ($LASTEXITCODE -ne 0) { throw "Troca do manifesto falhou ($LASTEXITCODE)." }
    }
    Write-Host 'Publicado. O Setup passa a oferecer esta versão.'
}
