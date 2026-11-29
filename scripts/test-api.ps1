$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$executable = Join-Path $projectRoot 'build/delphi/RhemAliceFood.Server.exe'
if (!(Test-Path -LiteralPath $executable)) { throw 'Compile com scripts\build-delphi.cmd antes deste teste.' }
$fixtureRoot = [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetTempPath()) ('RhemAliceFood.Api.Tests.' + [guid]::NewGuid())))
$listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
$listener.Start()
$port = $listener.LocalEndpoint.Port
$listener.Stop()
$start = [Diagnostics.ProcessStartInfo]::new($executable)
$start.UseShellExecute = $false
$start.CreateNoWindow = $true
$start.RedirectStandardInput = $true
$start.RedirectStandardOutput = $true
$start.RedirectStandardError = $true
$start.EnvironmentVariables['RHEMALICE_FOOD_API_PORT'] = [string]$port
$start.EnvironmentVariables['RHEMALICE_FOOD_DATA_DIR'] = $fixtureRoot
$process = [Diagnostics.Process]::new()
$process.StartInfo = $start
$client = $null
try {
    Add-Type -AssemblyName System.Net.Http
    $client = [Net.Http.HttpClient]::new()
    $client.Timeout = [TimeSpan]::FromSeconds(2)
    [void]$process.Start()
    $url = "http://127.0.0.1:$port"
    $ready = $false
    for ($attempt = 0; $attempt -lt 50; $attempt++) {
        if ($process.HasExited) { throw ('Servidor encerrou: ' + $process.StandardError.ReadToEnd()) }
        try {
            $response = $client.GetAsync("$url/health").GetAwaiter().GetResult()
            $ready = $true
            break
        } catch { Start-Sleep -Milliseconds 100 }
    }
    if (!$ready) { throw 'API nao iniciou dentro do prazo.' }
    $firstRequestId = [string]($response.Headers.GetValues('X-Request-ID') | Select-Object -First 1)
    if ([int]$response.StatusCode -ne 200 -or !$firstRequestId) { throw 'Health ou request ID invalido.' }
    $body = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
    if ($body.status -ne 'ok') { throw 'Contrato de health invalido.' }
    $response.Dispose()
    $response = $client.GetAsync("$url/unknown").GetAwaiter().GetResult()
    $body = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
    $requestId = [string]($response.Headers.GetValues('X-Request-ID') | Select-Object -First 1)
    if ([int]$response.StatusCode -ne 404 -or $body.error -ne 'not_found' -or
        $body.request_id -ne $requestId -or $requestId -eq $firstRequestId) { throw 'Contrato de erro 404 invalido.' }
    if ($response.Content.Headers.ContentType.MediaType -ne 'application/json') { throw 'Content-Type invalido.' }
    $response.Dispose()
    $response = $client.PostAsync("$url/health", [Net.Http.StringContent]::new('')).GetAwaiter().GetResult()
    $body = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
    if ([int]$response.StatusCode -ne 405 -or $body.error -ne 'method_not_allowed' -or
        $response.Content.Headers.Allow -notcontains 'GET') { throw 'Contrato de erro 405 invalido.' }
    $response.Dispose()
    if (!(Test-Path -LiteralPath (Join-Path $fixtureRoot 'rhemalice-food.sqlite3'))) { throw 'Banco nao inicializado.' }
    $probeStart = [Diagnostics.ProcessStartInfo]::new((Join-Path $projectRoot 'build/delphi/RhemAliceFood.HttpProbe.exe'))
    $probeStart.UseShellExecute = $false
    $probeStart.CreateNoWindow = $true
    $probeStart.RedirectStandardOutput = $true
    $probeStart.RedirectStandardError = $true
    $probeStart.EnvironmentVariables['RHEMALICE_FOOD_API_PORT'] = [string]$port
    $probe = [Diagnostics.Process]::Start($probeStart)
    try {
        if (!$probe.WaitForExit(10000)) { $probe.Kill(); throw 'Timeout do cliente Delphi.' }
        if ($probe.ExitCode -ne 0) { throw $probe.StandardError.ReadToEnd() }
        Write-Output $probe.StandardOutput.ReadToEnd().Trim()
    } finally { $probe.Dispose() }
    Write-Output 'API: health, 404, 405, JSON, request IDs e inicializacao SQLite passaram.'
} finally {
    if ($null -ne $client) { $client.Dispose() }
    if ($process.Id -and !$process.HasExited) {
        $process.StandardInput.WriteLine()
        if (!$process.WaitForExit(5000)) { $process.Kill(); $process.WaitForExit() }
    }
    $process.Dispose()
    # Verify the absolute target before deleting this test's unique fixture directory.
    $tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') + '\'
    if (!$fixtureRoot.StartsWith($tempRoot, [StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetFileName($fixtureRoot) -notlike 'RhemAliceFood.Api.Tests.*') { throw 'Diretorio de fixture inseguro.' }
    if (Test-Path -LiteralPath $fixtureRoot) { Remove-Item -LiteralPath $fixtureRoot -Recurse -Force }
}
