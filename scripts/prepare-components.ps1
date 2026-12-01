<#
.SYNOPSIS
  Prepara os componentes visuais do RhemAlice-Food para compilação e para o Form Designer.

.DESCRIPTION
  1. Obtém o Virtual TreeView no commit fixado em dependencies\virtualtreeview.lock.json
     (build\deps\Virtual-TreeView, não versionado) e confere o commit.
  2. Compila os pacotes VirtualTreesR/VirtualTreesD (MSBuild, Win32 Release).
  3. Compila RhemAliceFoodR (runtime) e RhemAliceFoodD (design-time) com dcc32.
     BPL/DCP vão para as pastas padrão do Delphi (Bpl e Dcp em Documentos Públicos).
  4. Com -InstallIde, registra os pacotes de design no IDE (HKCU ...\Known Packages).
     Feche o IDE antes de instalar. Sem -InstallIde nada é alterado no registro.

  O executável do administrativo NÃO usa pacotes em runtime: build-delphi.cmd compila
  as units diretamente (Virtual TreeView incluso estaticamente).
#>
param([switch]$InstallIde)
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$lock = Get-Content (Join-Path $root 'dependencies\virtualtreeview.lock.json') -Raw | ConvertFrom-Json
$delphi = if ($env:DELPHI_ROOT) { $env:DELPHI_ROOT } else { 'C:\Program Files (x86)\Embarcadero\Studio\37.0' }
$common = Join-Path $env:PUBLIC 'Documents\Embarcadero\Studio\37.0'
$bplDir = Join-Path $common 'Bpl'
$dcpDir = Join-Path $common 'Dcp'
$vtv = Join-Path $root 'build\deps\Virtual-TreeView'
$dcuDir = Join-Path $root 'build\delphi\packages\dcu'

if (!(Test-Path (Join-Path $delphi 'bin\rsvars.bat'))) { throw "Delphi 13 não encontrado em $delphi" }

# 1. Fonte fixada do Virtual TreeView
if (!(Test-Path (Join-Path $vtv '.git'))) {
    git clone --quiet --depth 1 --branch $lock.tag $lock.source $vtv
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao obter o Virtual TreeView.' }
}
$head = (git -C $vtv rev-parse HEAD).Trim()
if ($head -ne $lock.commit) { throw "Virtual TreeView em $head; esperado $($lock.commit). Apague build\deps\Virtual-TreeView e execute novamente." }
$dirty = git -C $vtv status --porcelain --untracked-files=no
if ($dirty) { throw 'O fonte do Virtual TreeView tem alterações locais; restaure-o antes de compilar.' }
Copy-Item (Join-Path $vtv 'README.md') (Join-Path $root 'build\deps\Virtual-TreeView-README.md') -Force

function Invoke-Rsvars([string]$command) {
    cmd /c "call `"$delphi\bin\rsvars.bat`" && $command"
    if ($LASTEXITCODE -ne 0) { throw "Falha: $command" }
}

# 2. Pacotes do Virtual TreeView
$vtvPackages = Join-Path $vtv 'Packages\RAD Studio 10.4+'
foreach ($p in 'VirtualTreesR', 'VirtualTreesD') {
    Invoke-Rsvars "msbuild `"$vtvPackages\$p.dproj`" /t:Build /p:Config=Release /p:Platform=Win32 /v:minimal /nologo"
}

# 3. Pacotes RhemAlice-Food
New-Item -ItemType Directory -Force $dcuDir | Out-Null
$packages = Join-Path $root 'src\delphi\components\packages'
$ns = 'System;System.Win;Winapi;Vcl;Vcl.Imaging;Data'
$search = "$delphi\lib\win32\release;$dcpDir;$vtvPackages\Win32\Release"
foreach ($p in 'RhemAliceFoodR', 'RhemAliceFoodD') {
    Invoke-Rsvars "cd /d `"$packages`" && dcc32 -B -Q -NS`"$ns`" -U`"$search`" -LE`"$bplDir`" -LN`"$dcpDir`" -N0`"$dcuDir`" $p.dpk"
}
Write-Output "Pacotes compilados em $bplDir"

# 4. Registro no IDE (opcional)
if ($InstallIde) {
    if (Get-Process bds -ErrorAction SilentlyContinue) { throw 'Feche o RAD Studio antes de instalar os pacotes.' }
    $known = 'HKCU:\Software\Embarcadero\BDS\37.0\Known Packages'
    # Só cria a chave se não existir: New-Item -Force em chave existente APAGA todos os pacotes da IDE.
    if (!(Test-Path $known)) { New-Item -Path $known -Force | Out-Null }
    Set-ItemProperty -Path $known -Name (Join-Path $bplDir 'VirtualTreesD370.bpl') -Value 'Virtual TreeView (JAM Software)'
    Set-ItemProperty -Path $known -Name (Join-Path $bplDir 'RhemAliceFoodD370.bpl') -Value 'RhemAlice-Food - componentes visuais'
    Write-Output 'Pacotes de design registrados no IDE (paleta "RhemAlice-Food").'
}
