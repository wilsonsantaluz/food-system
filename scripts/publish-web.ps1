<#
.SYNOPSIS
  Atualiza só o frontend (React administrativo e PWA dos tablets) publicado pelo servidor.

.DESCRIPTION
  ADR-0018: o RhemAliceFood.Server.exe lê a pasta web a cada requisição, então trocar a pasta basta;
  não é preciso reinstalar nem reiniciar o serviço. O script gera o build de produção
  (npm run build em src\web, salvo -SkipBuild), copia para uma pasta temporária ao lado do destino e
  troca as pastas por renomeação (a anterior fica em web.anterior até a próxima publicação).
  Os tablets recebem a versão nova pelo Service Worker quando estiverem sem atendimento.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\publish-web.ps1
  powershell -ExecutionPolicy Bypass -File scripts\publish-web.ps1 -Target D:\RhemAliceFood\web -SkipBuild
#>
param(
    [string]$Target = (Join-Path (Join-Path $env:ProgramFiles 'RhemAliceFood') 'web'),
    [switch]$SkipBuild
)
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$web = Join-Path $root 'src\web'
$dist = Join-Path $web 'dist'
if (-not $SkipBuild) {
    Push-Location $web
    try {
        & npm.cmd run build
        if ($LASTEXITCODE -ne 0) { throw "npm run build falhou ($LASTEXITCODE)." }
    } finally {
        Pop-Location
    }
}
foreach ($required in @('index.html', 'manifest.webmanifest', 'sw.js')) {
    if (-not (Test-Path (Join-Path $dist $required))) { throw "Build incompleto: falta $required em $dist." }
}

$Target = [IO.Path]::GetFullPath($Target)
$parent = Split-Path -Parent $Target
$staging = "$Target.nova"
$previous = "$Target.anterior"
New-Item -ItemType Directory -Force $parent | Out-Null
if (Test-Path $staging) { Remove-Item $staging -Recurse -Force }
& robocopy.exe $dist $staging /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "Falha ao copiar o build ($LASTEXITCODE)." }
if (Test-Path $previous) { Remove-Item $previous -Recurse -Force }
if (Test-Path $Target) { Rename-Item $Target (Split-Path -Leaf $previous) }
Rename-Item $staging (Split-Path -Leaf $Target)
Write-Host "Frontend publicado em $Target (versão anterior em $previous)."
