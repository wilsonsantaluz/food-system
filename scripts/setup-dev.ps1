<#
.SYNOPSIS
  Prepara uma máquina de desenvolvimento para abrir, compilar e editar o RhemAlice-Food na IDE
  (Delphi 13 Florence, Win32).

.DESCRIPTION
  Feche o RAD Studio antes de executar. Passos (idempotentes, podem ser repetidos):
    1. Dependências nas versões fixadas em dependencies\*.lock.json (build\deps, não versionado):
       Trysil, Horse, Firebird Embedded, Fortes Report CE (antes do ACBr, que depende dele),
       ACBr (fontes congelados) e libsodium.
    2. Pacotes visuais na IDE: Virtual TreeView e componentes RhemAlice-Food (paleta
       "RhemAlice-Food"), via scripts\prepare-components.ps1 -InstallIde.
    3. Library Path da IDE (Win32) com caminhos ABSOLUTOS de todos os fontes: componentes,
       Virtual TreeView, Trysil, Horse, Fortes Report e ACBr. Assim os três projetos
       (Server, Desktop, AdminTool) compilam pela IDE.
    4. Build completo uma vez (scripts\build-delphi.cmd), que deixa em build\delphi os arquivos
       de execução (firebird\, libsodium.dll, fiscal\schemas, estilos). A IDE gera os .exe na
       mesma pasta.

  ACBr e Fortes Report não precisam de pacote instalado: o projeto não tem componente deles em
  nenhum .dfm (o DANFE cria TACBrNFe e TACBrNFeDANFCeFortes em código). Basta o Library Path.
  Se quiser os componentes do ACBr na paleta para outros projetos, use o instalador do ACBr
  apontando para build\deps\acbr\Fontes (mesmos fontes congelados).

  Requisitos: Delphi 13 (37.0), Git e Python 3 no PATH. libsodium: com Visual Studio 2022 (VC
  v143) é compilada do fonte; sem ele, informe -SodiumDll com a libsodium.dll de outra máquina.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\setup-dev.ps1
  powershell -ExecutionPolicy Bypass -File scripts\setup-dev.ps1 -SodiumDll D:\libsodium.dll
#>
param(
    [string]$SodiumDll = '',
    [switch]$SkipBuild
)
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$delphi = if ($env:DELPHI_ROOT) { $env:DELPHI_ROOT } else { 'C:\Program Files (x86)\Embarcadero\Studio\37.0' }
$deps = Join-Path $root 'build\deps'

function Step([string]$text) { Write-Host ''; Write-Host "== $text" -ForegroundColor Cyan }

# 0. Pré-requisitos
if (!(Test-Path (Join-Path $delphi 'bin\rsvars.bat'))) { throw "Delphi 13 não encontrado em $delphi (defina DELPHI_ROOT)." }
if (Get-Process bds -ErrorAction SilentlyContinue) { throw 'Feche o RAD Studio antes de executar.' }
foreach ($tool in 'git', 'python') {
    if (!(Get-Command $tool -ErrorAction SilentlyContinue)) { throw "$tool não encontrado no PATH." }
}

function Run-Ps([string]$script, [string[]]$arguments = @()) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot $script) @arguments
    if ($LASTEXITCODE -ne 0) { throw "$script falhou ($LASTEXITCODE)." }
}
function Run-Py([string]$script) {
    & python -I (Join-Path $PSScriptRoot $script)
    if ($LASTEXITCODE -ne 0) { throw "$script falhou ($LASTEXITCODE)." }
}

# 1. Dependências fixadas
Step 'Trysil (ORM)'; Run-Ps 'prepare-trysil.ps1'
Step 'Horse (API REST)'; Run-Ps 'prepare-horse.ps1'
Step 'Firebird Embedded'; Run-Ps 'prepare-firebird.ps1'
Step 'Fortes Report CE (antes do ACBr)'; Run-Py 'prepare-fortes.py'
Step 'ACBr (fontes congelados)'; Run-Py 'prepare-acbr.py'

Step 'libsodium'
$sodiumTarget = Join-Path $root 'build\delphi\libsodium.dll'
New-Item -ItemType Directory -Force (Split-Path $sodiumTarget) | Out-Null
if ($SodiumDll) {
    Copy-Item -LiteralPath $SodiumDll -Destination $sodiumTarget -Force
    Write-Host "libsodium copiada de $SodiumDll."
}
elseif (Test-Path $sodiumTarget) {
    Write-Host 'libsodium já presente em build\delphi.'
}
else {
    try { Run-Ps 'prepare-sodium.ps1' }
    catch { throw "libsodium: $($_.Exception.Message) Sem Visual Studio 2022, rode de novo com -SodiumDll <caminho da libsodium.dll>." }
    $built = Get-ChildItem -Path (Join-Path $root 'build') -Recurse -Filter 'libsodium.dll' |
        Where-Object { $_.FullName -notlike '*\deps\*' } | Select-Object -First 1
    if ($built -and ($built.FullName -ne $sodiumTarget)) { Copy-Item $built.FullName $sodiumTarget -Force }
}

# 2. Pacotes visuais na IDE
Step 'Componentes visuais na IDE (Virtual TreeView e RhemAlice-Food)'
Run-Ps 'prepare-components.ps1' @('-InstallIde')

# 3. Library Path absoluto
Step 'Library Path da IDE (Win32)'
$acbrPaths = (Get-Content (Join-Path $deps 'acbr\paths.txt') -Raw).Trim() -split ';' | Where-Object { $_ } |
    ForEach-Object { [IO.Path]::GetFullPath((Join-Path (Join-Path $root 'src\delphi') $_)) }
$wanted = @(
    (Join-Path $root 'src\delphi\components'),
    (Join-Path $deps 'Virtual-TreeView\Source'),
    (Join-Path $deps 'Trysil\Trysil'),
    (Join-Path $deps 'Trysil\Trysil\Data'),
    (Join-Path $deps 'Trysil\Trysil\Data\FireDAC'),
    (Join-Path $deps 'Trysil\Trysil\Data\SqlSyntax'),
    (Join-Path $deps 'horse\src'),
    (Join-Path $deps 'fortesreport-ce\Source')
) + $acbrPaths
$key = 'HKCU:\Software\Embarcadero\BDS\37.0\Library\Win32'
# Só cria a chave se não existir: New-Item -Force em chave existente apaga todas as configurações dela.
if (!(Test-Path $key)) { New-Item -Path $key -Force | Out-Null }
$current = (Get-ItemProperty -Path $key -Name 'Search Path' -ErrorAction SilentlyContinue).'Search Path'
$entries = New-Object System.Collections.Generic.List[string]
if ($current) { $current -split ';' | Where-Object { $_ } | ForEach-Object { $entries.Add($_) } }
$added = 0
foreach ($path in $wanted) {
    if (!(Test-Path $path)) { Write-Warning "Caminho inexistente (ignorado): $path"; continue }
    if (-not ($entries | Where-Object { $_.TrimEnd('\') -ieq $path.TrimEnd('\') })) { $entries.Add($path); $added++ }
}
Set-ItemProperty -Path $key -Name 'Search Path' -Value ($entries -join ';')
Write-Host "$added caminho(s) acrescentado(s) ao Library Path."

# 4. Build completo (arquivos de execução em build\delphi)
if (-not $SkipBuild) {
    Step 'Build completo (scripts\build-delphi.cmd)'
    & cmd /c "`"$(Join-Path $PSScriptRoot 'build-delphi.cmd')`""
    if ($LASTEXITCODE -ne 0) { throw 'build-delphi.cmd falhou.' }
}

Step 'Pronto'
Write-Host 'Abra na IDE: src\delphi\RhemAliceFood.Server.dproj e src\delphi\RhemAliceFood.Desktop.dproj (saída em build\delphi).'
Write-Host 'Para testar: execute build\delphi\RhemAliceFood.Desktop.exe. Na primeira vez ele sobe o servidor local,'
Write-Host 'cria o banco e pede o administrador. Serviço do Windows: scripts\install-service.ps1 (PowerShell elevado).'
