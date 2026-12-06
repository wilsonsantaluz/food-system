<#
.SYNOPSIS
  Cria uma tela Desktop Rhema a partir de um dos arquétipos aprovados.

.DESCRIPTION
  Copia o esqueleto de docs/standards/desktop-frame-grammar.md para
  src\delphi\desktop, renomeia unit/classe/componentes e gera um .pas compilável
  com os campos e os tratadores de evento do .dfm (corpos vazios, prontos para o
  preenchimento de negócio). Também registra a unit em RhemAliceFood.Desktop.dpr
  antes de {$R} e roda o lint estrutural no arquivo gerado.

  O esqueleto é o próprio documento normativo: não há cópia embutida aqui.
  Mudança de composição exige atualizar o documento (política "Mudança de padrão").

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\new-screen.ps1 -Kind consulta -Name FolhaPagamento
  powershell -ExecutionPolicy Bypass -File scripts\new-screen.ps1 -Kind modal -Name PairingProbe
#>
param(
    [Parameter(Mandatory)][ValidateSet('consulta', 'abas', 'modal')][string]$Kind,
    [Parameter(Mandatory)][string]$Name,
    [switch]$Force,
    [switch]$NoProject
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$root = Split-Path -Parent $PSScriptRoot

if ($Name -notmatch '^[A-Z][A-Za-z0-9]{1,30}$') {
    throw "Nome inválido: '$Name' (use PascalCase, ex.: FolhaPagamento)."
}
$grammar = Join-Path $root 'docs\standards\desktop-frame-grammar.md'
$grammarLines = Get-Content -LiteralPath $grammar -Encoding UTF8
$heading = @{ consulta = '^## Arqu[eé]tipo 1'; abas = '^## Arqu[eé]tipo 2'; modal = '^## Arqu[eé]tipo 3' }[$Kind]
$sectionStart = -1
for ($i = 0; $i -lt $grammarLines.Count; $i++) {
    if ($grammarLines[$i] -match $heading) { $sectionStart = $i; break }
}
if ($sectionStart -lt 0) { throw "Arquétipo '$Kind' não encontrado em $grammar." }
$fenceStart = -1
for ($i = $sectionStart + 1; $i -lt $grammarLines.Count; $i++) {
    if ($grammarLines[$i] -match '^```dfm\s*$') { $fenceStart = $i; break }
    if ($grammarLines[$i] -match '^## ') { break }
}
if ($fenceStart -lt 0) { throw "Bloco ```dfm do arquétipo '$Kind' não encontrado em $grammar." }
$block = New-Object System.Collections.ArrayList
for ($i = $fenceStart + 1; $i -lt $grammarLines.Count; $i++) {
    if ($grammarLines[$i] -match '^```\s*$') { break }
    [void]$block.Add($grammarLines[$i])
}
if ($block.Count -eq 0) { throw "Esqueleto do arquétipo '$Kind' vazio em $grammar." }

# ---------------------------------------------------------------------------------------------
# DFM: renomeia os marcadores e mantém o arquivo ASCII puro (delphi lê acentos como #código).
# ---------------------------------------------------------------------------------------------
$dfmLines = @($block | ForEach-Object {
    $_.Replace('Novo xxx', 'Novo registro').Replace('Dados do xxx', 'Dados').Replace('Xxx', $Name)
})
function Convert-ToAsciiLiterals([string]$line) {
    $out = New-Object System.Text.StringBuilder
    $inString = $false
    $reopen = $false
    foreach ($ch in $line.ToCharArray()) {
        if ($ch -eq "'") { $inString = -not $inString; [void]$out.Append($ch); continue }
        if ($inString -and [int]$ch -gt 126) {
            if (!$reopen) { [void]$out.Append("'") }
            [void]$out.Append('#' + [int]$ch)
            $reopen = $true
            continue
        }
        if ($inString -and $reopen) { [void]$out.Append("'"); $reopen = $false }
        [void]$out.Append($ch)
    }
    return $out.ToString()
}
$dfmText = (($dfmLines | ForEach-Object { Convert-ToAsciiLiterals $_ }) -join "`r`n") + "`r`n"

# ---------------------------------------------------------------------------------------------
# .pas: campos e tratadores extraídos do próprio .dfm gerado.
# ---------------------------------------------------------------------------------------------
$objects = New-Object System.Collections.ArrayList
$handlers = New-Object System.Collections.ArrayList
$seenHandler = @{}
foreach ($line in $dfmLines) {
    if ($line -match '^\s*object\s+(?<name>\w+)\s*:\s*(?<class>[\w.]+)\s*$') {
        [void]$objects.Add(@{ Name = $Matches.name; Class = $Matches.class })
        continue
    }
    if ($line -match '^\s*(?<event>On\w+)\s*=\s*(?<handler>\w+)\s*$') {
        $handler = $Matches.handler
        if (!$seenHandler.ContainsKey($handler)) {
            $seenHandler[$handler] = $true
            [void]$handlers.Add(@{ Event = $Matches.event; Name = $handler })
        }
    }
}
if ($objects.Count -eq 0) { throw "Esqueleto gerado sem objeto raiz; confira $grammar." }
$rootObject = $objects[0]
$isFrame = $Kind -ne 'modal'
$className = if ($isFrame) { "T${Name}Frame" } else { "T${Name}Form" }
if ($rootObject.Class -ne $className) {
    throw "Esqueleto '$Kind' não renomeou a raiz como esperado ($($rootObject.Class) <> $className)."
}

$uses = if ($isFrame) {
    'System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, ' +
    $(if ($Kind -eq 'abas') { "Vcl.WinXPanels, `r`n  " } else { '' }) +
    'RhemAliceFood.Desktop.Api, RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls, ' +
    'RhemAliceFood.UI.DataGrid'
} else {
    'System.SysUtils, System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, ' +
    'RhemAliceFood.UI.Controls'
}

$pas = New-Object System.Text.StringBuilder
[void]$pas.AppendLine("unit RhemAliceFood.Desktop.$Name;")
[void]$pas.AppendLine()
[void]$pas.AppendLine("// Arquétipo: $Kind")
[void]$pas.AppendLine('// Tela criada por scripts/new-screen.ps1 a partir do esqueleto de')
[void]$pas.AppendLine('// docs/standards/desktop-frame-grammar.md. Preserve a composição; preencha os campos')
[void]$pas.AppendLine('// de negócio e implemente o ciclo de vida de docs/standards/desktop-crud-lifecycle.md')
[void]$pas.AppendLine('// (ShowLoading/ShowError/EmptyTitle, alternância do Editor, ações Salvar/Cancelar).')
[void]$pas.AppendLine()
[void]$pas.AppendLine('interface')
[void]$pas.AppendLine()
[void]$pas.AppendLine('uses')
[void]$pas.AppendLine("  $uses;")
[void]$pas.AppendLine()
[void]$pas.AppendLine('type')
$decl = if ($isFrame) { "  $className = class(TFrame, IDesktopPage)" } else { "  $className = class(TForm)" }
[void]$pas.AppendLine($decl)
for ($i = 1; $i -lt $objects.Count; $i++) {
    [void]$pas.AppendLine("    $($objects[$i].Name): $($objects[$i].Class);")
}
foreach ($handler in $handlers) {
    $signature = if ($handler.Event -eq 'OnRowActivate') { 'Sender: TObject; ARow: TJSONObject' } else { 'Sender: TObject' }
    [void]$pas.AppendLine("    procedure $($handler.Name)($signature);")
}
if ($isFrame) {
    [void]$pas.AppendLine('  public')
    [void]$pas.AppendLine('    procedure AttachSession(ASession: TDesktopSession);')
    [void]$pas.AppendLine('    procedure SessionChanged;')
}
[void]$pas.AppendLine('  end;')
[void]$pas.AppendLine()
[void]$pas.AppendLine('implementation')
[void]$pas.AppendLine()
[void]$pas.AppendLine('{$R *.dfm}')
if ($isFrame) {
    [void]$pas.AppendLine()
    [void]$pas.AppendLine("procedure $className.AttachSession(ASession: TDesktopSession);")
    [void]$pas.AppendLine('begin')
    [void]$pas.AppendLine('end;')
    [void]$pas.AppendLine()
    [void]$pas.AppendLine("procedure $className.SessionChanged;")
    [void]$pas.AppendLine('begin')
    [void]$pas.AppendLine('end;')
}
foreach ($handler in $handlers) {
    $signature = if ($handler.Event -eq 'OnRowActivate') { 'Sender: TObject; ARow: TJSONObject' } else { 'Sender: TObject' }
    [void]$pas.AppendLine()
    [void]$pas.AppendLine("procedure $className.$($handler.Name)($signature);")
    [void]$pas.AppendLine('begin')
    [void]$pas.AppendLine('end;')
}
[void]$pas.AppendLine()
[void]$pas.AppendLine('end.')

# ---------------------------------------------------------------------------------------------
# Grava os arquivos e registra a unit no .dpr (fonte da compilação do Desktop).
# ---------------------------------------------------------------------------------------------
$desktop = Join-Path $root 'src\delphi\desktop'
$unitName = "RhemAliceFood.Desktop.$Name"
$pasPath = Join-Path $desktop "$unitName.pas"
$dfmPath = Join-Path $desktop "$unitName.dfm"
if (!$Force -and ((Test-Path $pasPath) -or (Test-Path $dfmPath))) {
    throw "$unitName já existe. Use -Force para substituir."
}
$utf8Bom = New-Object System.Text.UTF8Encoding($true)
[IO.File]::WriteAllText($pasPath, $pas.ToString(), $utf8Bom)
[IO.File]::WriteAllText($dfmPath, $dfmText, (New-Object System.Text.UTF8Encoding($false)))

$projectLine = ''
if (!$NoProject) {
    $dprPath = Join-Path $root 'src\delphi\RhemAliceFood.Desktop.dpr'
    $dpr = [IO.File]::ReadAllText($dprPath)
    if ($dpr -notmatch [regex]::Escape("$unitName in '")) {
        $newline = if ($dpr -match "`r`n") { "`r`n" } else { "`n" }
        $annotation = if ($isFrame) { "{$Name" + 'Frame: TFrame}' } else { "{$Name" + 'Form}' }
        # Entra como última referência da lista, então termina em ';'.
        $entry = "  $unitName in 'desktop\$unitName.pas' $annotation;"
        $anchor = '{$R ''RhemAliceFood.Desktop.res''}'
        if ($dpr -notmatch [regex]::Escape($anchor)) {
            throw "Marcador '$anchor' não encontrado em $dprPath."
        }
        # A entrada precisa ficar dentro da lista de uses: entra após a última referência
        # "in '...'", que passa a terminar em vírgula em vez de ponto e vírgula.
        $dprLines = New-Object System.Collections.ArrayList
        foreach ($line in ($dpr -split "`r?`n")) { [void]$dprLines.Add($line) }
        $anchorIndex = -1
        for ($i = 0; $i -lt $dprLines.Count; $i++) {
            if ($dprLines[$i].Contains($anchor)) { $anchorIndex = $i; break }
        }
        if ($anchorIndex -lt 0) { throw "Marcador '$anchor' não encontrado em $dprPath." }
        $lastReference = -1
        for ($i = $anchorIndex - 1; $i -ge 0; $i--) {
            if ($dprLines[$i] -match "in '") { $lastReference = $i; break }
        }
        if ($lastReference -lt 0) { throw "Nenhuma unit em uses antes de $anchor em $dprPath." }
        $previous = $dprLines[$lastReference].TrimEnd()
        if ($previous -notmatch ',\s*$') { $previous = ($previous -replace ';\s*$', '') + ',' }
        $dprLines[$lastReference] = $previous
        $dprLines.Insert($lastReference + 1, $entry)
        [IO.File]::WriteAllText($dprPath, ($dprLines -join $newline), $utf8Bom)
        $projectLine = $dprPath
    }
}

Write-Output "Tela '$Name' ($Kind) criada:"
Write-Output "  $pasPath"
Write-Output "  $dfmPath"
if ($projectLine) { Write-Output "  registrada em $projectLine" }

# Lint estrutural imediato (segundos, sem compilar).
$lint = Join-Path $PSScriptRoot 'check-dfm.ps1'
if (Test-Path $lint) {
    $relative = $dfmPath.Substring($root.Length).TrimStart('\').Replace('\', '/')
    & powershell -NoProfile -ExecutionPolicy Bypass -File $lint -Files $relative
    if ($LASTEXITCODE -ne 0) {
        Write-Warning 'O lint reprovou a tela gerada; corrija antes de compilar.'
        exit 1
    }
}
Write-Output 'Próximos passos:'
Write-Output '  1. Preencha os campos de negócio no .dfm e o ciclo do CRUD no .pas.'
Write-Output '  2. Registre a tela no shell (Main) e na navegação.'
Write-Output '  3. Compile; a captura única é feita no fim, aprovada pelo humano.'
