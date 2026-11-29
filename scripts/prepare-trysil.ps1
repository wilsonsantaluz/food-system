<#
.SYNOPSIS
  Obtém o ORM Trysil no commit fixado em dependencies\trysil.lock.json (ADR-0014).

.DESCRIPTION
  Clona o fonte em build\deps\Trysil (não versionado), confere o commit e a ausência de
  alterações locais e copia a licença BSD-3 para build\delphi. O servidor compila as units
  diretamente (sem pacotes); build-delphi.cmd adiciona os caminhos de busca.
#>
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$lock = Get-Content (Join-Path $root 'dependencies\trysil.lock.json') -Raw | ConvertFrom-Json
$target = Join-Path $root 'build\deps\Trysil'

if (!(Test-Path (Join-Path $target '.git'))) {
    git clone --quiet --depth 1 --branch $lock.tag $lock.source $target
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao obter o Trysil.' }
}
$head = (git -C $target rev-parse HEAD).Trim()
if ($head -ne $lock.commit) { throw "Trysil em $head; esperado $($lock.commit). Apague build\deps\Trysil e execute novamente." }
$dirty = git -C $target status --porcelain --untracked-files=no
if ($dirty) { throw 'O fonte do Trysil tem alterações locais; restaure-o antes de compilar.' }

$output = Join-Path $root 'build\delphi'
New-Item -ItemType Directory -Force $output | Out-Null
Copy-Item (Join-Path $target 'LICENSE.md') (Join-Path $output 'Trysil-LICENSE.md') -Force
Write-Host "Trysil $($lock.tag) ($head) pronto em $target."
