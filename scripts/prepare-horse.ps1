<#
.SYNOPSIS
  Obtém o framework REST Horse no commit fixado em dependencies\horse.lock.json (ADR-0015).

.DESCRIPTION
  Clona o fonte em build\deps\horse (não versionado), confere o commit e a ausência de
  alterações locais e copia a licença MIT para a saída. O provider HTTP.sys é parte do
  próprio Horse (Horse.Provider.HttpSys): não há outra dependência. O servidor compila as
  units diretamente (sem pacotes nem Boss); build-delphi.cmd e o .dproj apontam para
  build\deps\horse\src. Idempotente: pode ser executado a cada build.
#>
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$lock = Get-Content (Join-Path $root 'dependencies\horse.lock.json') -Raw | ConvertFrom-Json
$target = Join-Path $root 'build\deps\horse'

if (!(Test-Path (Join-Path $target '.git'))) {
    git -c advice.detachedHead=false clone --quiet --depth 1 --branch $lock.tag $lock.source $target
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao obter o Horse.' }
}
$head = (git -C $target rev-parse HEAD).Trim()
if ($head -ne $lock.commit) { throw "Horse em $head; esperado $($lock.commit). Apague build\deps\horse e execute novamente." }
$dirty = git -C $target status --porcelain --untracked-files=no
if ($dirty) { throw 'O fonte do Horse tem alterações locais; restaure-o antes de compilar.' }

$output = if ($env:RHEMALICE_FOOD_BUILD_DIR) { $env:RHEMALICE_FOOD_BUILD_DIR } else { Join-Path $root 'build\delphi' }
New-Item -ItemType Directory -Force $output | Out-Null
Copy-Item (Join-Path $target 'LICENSE') (Join-Path $output 'Horse-LICENSE.txt') -Force
Write-Host "Horse $($lock.tag) ($head) pronto em $target."
