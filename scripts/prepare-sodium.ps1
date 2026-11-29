$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$lock = Get-Content (Join-Path $projectRoot 'dependencies/libsodium.lock.json') -Raw | ConvertFrom-Json
$source = Join-Path $projectRoot 'build/deps/libsodium'
$output = Join-Path $projectRoot 'build/delphi'
$freshClone = $false
if (!(Test-Path -LiteralPath (Join-Path $source '.git'))) {
    New-Item -ItemType Directory -Force (Split-Path -Parent $source) | Out-Null
    & git clone --no-checkout $lock.repository $source
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao obter fonte oficial libsodium.' }
    $freshClone = $true
}
$remote = (& git -C $source remote get-url origin).Trim()
if ($remote -ne $lock.repository) { throw 'Origem inesperada para libsodium.' }
& git -C $source cat-file -e "$($lock.commit)^{commit}" 2>$null
if ($LASTEXITCODE -ne 0) {
    & git -C $source fetch --depth 1 origin $lock.commit
    if ($LASTEXITCODE -ne 0) { throw 'Nao foi possivel obter o commit fixado.' }
}
$head = (& git -C $source rev-parse HEAD).Trim()
if ($freshClone -or $head -ne $lock.commit) {
    if (!$freshClone -and (& git -C $source status --porcelain)) { throw 'Fonte local modificada; nao sobrescrever.' }
    & git -C $source checkout --detach $lock.commit
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao selecionar fonte fixada.' }
}
if ((& git -C $source status --porcelain --untracked-files=no)) { throw 'Fonte rastreada libsodium modificada.' }
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
$installation = (& $vswhere -latest -products '*' -version '[17.0,18.0)' -requires Microsoft.Component.MSBuild Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath)
if (!$installation) { throw 'MSBuild/VC v143 instalado e necessario para compilar libsodium Win32.' }
$msbuild = Join-Path $installation 'MSBuild/Current/Bin/MSBuild.exe'
& $msbuild (Join-Path $source $lock.project) /m /v:minimal /p:Configuration=ReleaseDLL /p:Platform=Win32 /p:WindowsTargetPlatformVersion=10.0 /nologo
if ($LASTEXITCODE -ne 0) { throw 'Compilacao libsodium falhou.' }
$library = Join-Path $source 'bin/Win32/Release/v143/dynamic/libsodium.dll'
New-Item -ItemType Directory -Force $output | Out-Null
Copy-Item -LiteralPath $library -Destination (Join-Path $output 'libsodium.dll') -Force
Copy-Item -LiteralPath (Join-Path $source 'LICENSE') -Destination (Join-Path $output 'libsodium-LICENSE.txt') -Force
$manifest = [ordered]@{ source_commit = $lock.commit; version = $lock.version; architecture = 'Win32'; sha256 = (Get-FileHash $library -Algorithm SHA256).Hash.ToLowerInvariant() }
$manifest | ConvertTo-Json | Set-Content (Join-Path $output 'libsodium-build.json') -Encoding UTF8
Write-Output "libsodium $($lock.version) Win32 compilada do commit $($lock.commit)."
