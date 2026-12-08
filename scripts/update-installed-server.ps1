# Atualiza a instalacao local com o build atual: para o servico, copia os artefatos e reinicia.
# Chamado pelo build-delphi.cmd. Sem servico instalado ou sem elevacao, apenas avisa.
param(
    [string]$Source = (Join-Path (Split-Path -Parent $PSScriptRoot) 'build\delphi'),
    [string]$Service = 'RhemAliceFoodServer'
)
$ErrorActionPreference = 'Stop'
$installed = Get-CimInstance Win32_Service -Filter "Name='$Service'"
if (!$installed) { Write-Output "Servico $Service nao instalado; nada a atualizar."; return }
$identity = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (!$identity.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Output "Sem elevacao: a instalacao NAO foi atualizada."; return
}
$target = Split-Path -Parent ([regex]::Match($installed.PathName, '^"?(.+?\.exe)').Groups[1].Value)
$processId = $installed.ProcessId
Stop-Service $Service
(Get-Service $Service).WaitForStatus('Stopped', [TimeSpan]::FromSeconds(60))
if ($processId) { Wait-Process -Id $processId -Timeout 60 -ErrorAction SilentlyContinue }
$busy = @()
try {
    foreach ($name in 'RhemAliceFood.Server.exe', 'RhemAliceFood.AdminTool.exe', 'RhemAliceFood.Desktop.exe', 'version.txt') {
        try { Copy-Item (Join-Path $Source $name) (Join-Path $target $name) -Force }
        catch { $busy += $name }
    }
    if (Test-Path (Join-Path $Source 'web\index.html')) {
        robocopy (Join-Path $Source 'web') (Join-Path $target 'web') /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { throw 'Falha ao copiar a pasta web.' }
    }
}
finally {
    Start-Service $Service
}
(Get-Service $Service).WaitForStatus('Running', [TimeSpan]::FromSeconds(60))
if ($busy) { Write-Output "NAO atualizados (em uso): $($busy -join ', '). Feche o programa e rode este script de novo."; exit 1 }
Write-Output "Instalacao atualizada em $target; servico em execucao."
exit 0
