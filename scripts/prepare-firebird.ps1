<#
.SYNOPSIS
  Obtém o Firebird 5 Embedded (Win32) fixado em dependencies\firebird.lock.json (ADR-0016).

.DESCRIPTION
  Baixa o pacote zip oficial para build\deps (não versionado), confere o SHA-256 e extrai em
  build\deps\firebird-<versão>-x86. Não instala serviço, não altera o registro nem o PATH.
  build-delphi.cmd copia o runtime embutido para <saída>\firebird.
#>
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$lock = Get-Content (Join-Path $root 'dependencies\firebird.lock.json') -Raw | ConvertFrom-Json
$deps = Join-Path $root 'build\deps'
$zip = Join-Path $deps ([IO.Path]::GetFileName($lock.source))
$target = Join-Path $deps ("firebird-{0}-x86" -f (($lock.version -split '\.')[0..2] -join '.'))
New-Item -ItemType Directory -Force $deps | Out-Null

if (!(Test-Path $zip)) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $lock.source -OutFile $zip -UseBasicParsing
}
$hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLowerInvariant()
if ($hash -ne $lock.sha256) { throw "SHA-256 do Firebird divergente ($hash). Apague $zip e execute novamente." }
if (!(Test-Path (Join-Path $target 'plugins\engine13.dll'))) {
    if (Test-Path $target) { Remove-Item -Recurse -Force $target }
    Expand-Archive -Path $zip -DestinationPath $target
}
Write-Host "Firebird $($lock.version) pronto em $target."
