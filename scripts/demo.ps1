<#
.SYNOPSIS
  Base de demonstração persistente do RhemAlice-Food (BETA): popular, atualizar, abrir e restaurar.

.DESCRIPTION
  Usa um banco SEPARADO dos testes automatizados e do uso real:
    %LOCALAPPDATA%\RhemAliceFood-Demo   (altere com -DataDir; precisa terminar em "-Demo")
  e uma porta própria da API (8091, altere com -Port).

  Comandos:
    seed     Cria a base se necessário e acrescenta o que faltar (idempotente). Nunca altera
             nem apaga registros existentes, inclusive os cadastrados manualmente.
    update   Mesmo que seed (atualiza a base com novos dados demonstrativos do repositório).
    start    Inicia a API da demonstração e abre o administrativo já apontado para ela.
    status   Mostra caminho, porta e credenciais da demonstração.
    reset    APAGA a base de demonstração e popula de novo. Exige -Confirm e a frase
             RESTAURAR DEMONSTRACAO digitada. Nunca é chamado pelos testes.

  Credenciais: na primeira execução é gerada uma senha aleatória para "demo.admin" e para os
  usuários fictícios (ana.gerente, bruno.atendente, carla.caixa, diego.atendente). Ela fica somente
  em <DataDir>\demo-credentials.txt (fora do repositório). Todos os dados são fictícios.

  Pré-requisitos: scripts\build-delphi.cmd executado (servidor, AdminTool, desktop e libsodium em
  build\delphi) e Python 3. As ilustrações dos produtos são geradas localmente (sem download).

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\demo.ps1 seed
  powershell -ExecutionPolicy Bypass -File scripts\demo.ps1 start
#>
param(
    [Parameter(Mandatory = $true, Position = 0)][ValidateSet('seed', 'update', 'start', 'status', 'reset')][string]$Command,
    [string]$DataDir = (Join-Path $env:LOCALAPPDATA 'RhemAliceFood-Demo'),
    [int]$Port = 8091,
    [switch]$Confirm
)
$ErrorActionPreference = 'Stop'
[Console]::InputEncoding = [Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$env:PYTHONIOENCODING = 'utf-8'

$root = Split-Path -Parent $PSScriptRoot
$bin = Join-Path $root 'build\delphi'
$DataDir = [IO.Path]::GetFullPath($DataDir)
$credentials = Join-Path $DataDir 'demo-credentials.txt'
$login = 'demo.admin'

if (-not ($DataDir.TrimEnd('\') -like '*-Demo')) { throw "Por segurança o diretório da demonstração deve terminar em '-Demo': $DataDir" }
$production = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'RhemAliceFood'))
if ($DataDir.TrimEnd('\') -ieq $production.TrimEnd('\')) { throw 'O diretório da demonstração não pode ser o diretório padrão de dados.' }

function Require-Build {
    foreach ($file in 'RhemAliceFood.Server.exe', 'RhemAliceFood.AdminTool.exe', 'RhemAliceFood.Desktop.exe', 'libsodium.dll') {
        if (!(Test-Path (Join-Path $bin $file))) { throw "Falta build\delphi\$file. Execute scripts\build-delphi.cmd (e scripts\prepare-sodium.ps1)." }
    }
}

function New-DemoProcess([string]$exe, [string]$arguments = '', [switch]$Hidden, [switch]$WithInput) {
    $info = [Diagnostics.ProcessStartInfo]::new((Join-Path $bin $exe))
    $info.Arguments = $arguments
    $info.UseShellExecute = $false
    $info.CreateNoWindow = [bool]$Hidden
    if ($WithInput) { $info.RedirectStandardInput = $true }
    if ($Hidden) { $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true }
    $info.EnvironmentVariables['RHEMALICE_FOOD_DATA_DIR'] = $DataDir
    $info.EnvironmentVariables['RHEMALICE_FOOD_API_PORT'] = [string]$Port
    return [Diagnostics.Process]::Start($info)
}

function Invoke-AdminTool([string]$mode, [string[]]$lines) {
    $p = New-DemoProcess 'RhemAliceFood.AdminTool.exe' $mode -Hidden -WithInput
    # O AdminTool lê o stdin redirecionado com a página ANSI do sistema (sem console próprio).
    # Escrever em UTF-8 aqui corromperia acentos ("demonstração" vira "demonstraÃ§Ã£o").
    $ansi = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.ANSICodePage)
    $writer = [IO.StreamWriter]::new($p.StandardInput.BaseStream, $ansi)
    foreach ($line in $lines) { $writer.WriteLine($line) }
    $writer.Close()
    $out = $p.StandardOutput.ReadToEnd(); $err = $p.StandardError.ReadToEnd()
    if (!$p.WaitForExit(60000)) { $p.Kill(); throw "AdminTool $mode excedeu o tempo." }
    if ($p.ExitCode -ne 0) { throw "AdminTool $mode falhou: $err" }
    return $out
}

function Read-Credentials {
    if (!(Test-Path $credentials)) { return $null }
    $map = @{}
    foreach ($line in Get-Content $credentials -Encoding UTF8) {
        if ($line -match '^(\w+)=(.*)$') { $map[$Matches[1]] = $Matches[2] }
    }
    return $map
}

function Start-DemoServer {
    $server = New-DemoProcess 'RhemAliceFood.Server.exe' -Hidden -WithInput
    for ($i = 0; $i -lt 100; $i++) {
        if ($server.HasExited) { throw 'A API da demonstração encerrou: ' + $server.StandardError.ReadToEnd() }
        try { [void](Invoke-RestMethod "http://127.0.0.1:$Port/health" -UseBasicParsing -TimeoutSec 2); return $server } catch { Start-Sleep -Milliseconds 150 }
    }
    $server.Kill(); throw "A API não respondeu na porta $Port (porta ocupada?)."
}

function Stop-DemoServer($server) {
    if ($null -eq $server -or $server.HasExited) { return }
    $server.StandardInput.WriteLine('')
    if (!$server.WaitForExit(10000)) { $server.Kill() }
}

function Build-Images {
    $svg = Join-Path $root 'build\demo\svg'; $png = Join-Path $root 'build\demo\png'
    python -I (Join-Path $PSScriptRoot 'demo-images.py') $svg | Out-Host
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao gerar as ilustrações.' }
    $renderer = Join-Path $root 'build\icons\tool\SvgRender.exe'
    if (!(Test-Path $renderer)) {
        $delphi = if ($env:DELPHI_ROOT) { $env:DELPHI_ROOT } else { 'C:\Program Files (x86)\Embarcadero\Studio\37.0' }
        $tool = Join-Path $root 'build\icons\tool'
        New-Item -ItemType Directory -Force $tool | Out-Null
        cmd /c "call `"$delphi\bin\rsvars.bat`" && cd /d `"$root\src\delphi\tools`" && dcc32 -B -Q -NS`"System;System.Win;Winapi;Vcl`" -U`"$delphi\lib\win32\release`" -E`"$tool`" -N0`"$tool`" SvgRender.dpr" | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'Falha ao compilar SvgRender (Delphi 13 necessário).' }
        Copy-Item "$delphi\Redist\win32\sk4d.dll" (Join-Path $tool 'sk4d.dll') -Force
    }
    & $renderer $svg $png | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao renderizar as ilustrações.' }
    return $png
}

function Invoke-Seed {
    Require-Build
    New-Item -ItemType Directory -Force $DataDir | Out-Null
    $cred = Read-Credentials
    if ($null -eq $cred) {
        if (Test-Path (Join-Path $DataDir 'rhemalice-food.sqlite3')) {
            throw "Existe banco em $DataDir sem demo-credentials.txt. Use 'reset -Confirm' para recriar a demonstração."
        }
        $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789'.ToCharArray()
        $bytes = [byte[]]::new(20); [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
        $password = 'Demo-' + (-join ($bytes | ForEach-Object { $chars[$_ % $chars.Length] }))
        Invoke-AdminTool 'bootstrap' @('CRIAR ADMINISTRADOR', $login, 'Administrador da demonstração', $password, $password) | Out-Null
        Set-Content -Path $credentials -Encoding UTF8 -Value @(
            '# Credenciais da base de DEMONSTRACAO RhemAlice-Food (dados ficticios). Nao use em producao.',
            "login=$login", "password=$password",
            'usuarios=ana.gerente, bruno.atendente, carla.caixa, diego.atendente (mesma senha)')
        $cred = Read-Credentials
        Write-Output "Administrador da demonstração criado: $login"
    }
    Invoke-AdminTool 'sample' @('CARREGAR EXEMPLO') | Out-Null
    $images = Build-Images
    $server = Start-DemoServer
    try {
        $env:RHEMALICE_FOOD_DEMO_URL = "http://127.0.0.1:$Port"
        $env:RHEMALICE_FOOD_DEMO_LOGIN = $cred.login
        $env:RHEMALICE_FOOD_DEMO_PASSWORD = $cred.password
        $env:RHEMALICE_FOOD_DEMO_IMAGES = $images
        python -I (Join-Path $PSScriptRoot 'demo-seed.py')
        if ($LASTEXITCODE -ne 0) { throw 'Falha ao popular a demonstração pela API.' }
    } finally {
        Remove-Item Env:RHEMALICE_FOOD_DEMO_PASSWORD -ErrorAction SilentlyContinue
        Stop-DemoServer $server
    }
    Write-Output "Base de demonstração pronta em $DataDir (credenciais em demo-credentials.txt)."
}

switch ($Command) {
    { $_ -in 'seed', 'update' } { Invoke-Seed }
    'status' {
        $cred = Read-Credentials
        Write-Output "Diretório: $DataDir"
        Write-Output "Porta da API: $Port"
        if ($cred) { Write-Output "Login: $($cred.login)  (senha em $credentials)" } else { Write-Output 'Base ainda não criada: execute "demo.ps1 seed".' }
    }
    'start' {
        Require-Build
        if ($null -eq (Read-Credentials)) { Invoke-Seed }
        $server = Start-DemoServer
        try {
            Write-Output "API da demonstração em http://127.0.0.1:$Port. Entre com $login (senha em $credentials)."
            $desktop = New-DemoProcess 'RhemAliceFood.Desktop.exe'
            $desktop.WaitForExit()
        } finally { Stop-DemoServer $server }
    }
    'reset' {
        if (!$Confirm) { throw 'reset apaga a base de demonstração: repita com -Confirm.' }
        $answer = Read-Host "Digite RESTAURAR DEMONSTRACAO para apagar $DataDir e recriar"
        if ($answer -cne 'RESTAURAR DEMONSTRACAO') { throw 'Confirmação incorreta; nada foi alterado.' }
        if (Test-Path $DataDir) { Remove-Item -Recurse -Force $DataDir }
        Invoke-Seed
    }
}
