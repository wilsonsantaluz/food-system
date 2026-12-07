<#
.SYNOPSIS
  Lint estrutural dos DFM do Desktop Rhema (rápido, sem compilar, sem abrir janela).

.DESCRIPTION
  Lê os .dfm como texto e verifica invariantes de composição definidas em
  docs/standards/desktop-design-system.md, desktop-layout-rules.md, desktop-modal-rules.md e
  desktop-crud-lifecycle.md. O objetivo é o feedback barato antes da captura: erros de estrutura
  aparecem em segundos, sem build Delphi e sem revisão visual.

  O legado existente está congelado em scripts\dfm-baseline.json. Assim, só falham violações
  NOVAS (arquivo novo ou componente novo em arquivo alterado). Para aceitar deliberadamente uma
  nova exceção, rode -UpdateBaseline (revisando antes o que está sendo congelado).

  Regras:
    R1  PageBody: TRhemCard (Variant = cvPage, Align = alClient, Padding 24/16/24/8; o modal
        declarado usa o padding do arquétipo, 16 uniforme como Pin.dfm).
    R2  TRhemButton sempre dentro de um TRhemCard; Botões Save/Cancel no card de ações
        Align = alBottom.
    R3  Classes proibidas: TPanel, TGroupBox, TStringGrid, TDBGrid, TPageControl, TToolBar,
        TActionList.
    R4  Fonte/cor fixadas fora da raiz (o tema define essas propriedades).
    R5  Contrato do CRUD: card com "Editor" oculto, ButtonSave bkPrimary e ButtonCancel
        bkSecondary.
    R6  Fingerprint do arquétipo declarado na unit ("// Arquétipo: consulta|abas|modal"),
        conforme docs/standards/desktop-frame-grammar.md.
    R7  Respiro: card com superfície e conteúdo não pode ter Padding lateral abaixo de 12.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\check-dfm.ps1
  powershell -ExecutionPolicy Bypass -File scripts\check-dfm.ps1 -Files src\delphi\desktop\Customers\RhemAliceFood.Desktop.Customers.Frame.dfm
  powershell -ExecutionPolicy Bypass -File scripts\check-dfm.ps1 -UpdateBaseline
#>
param(
    [string[]]$Files = @(),
    [string]$Baseline = '',
    [switch]$UpdateBaseline,
    [switch]$Json,
    [switch]$Strict
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$root = Split-Path -Parent $PSScriptRoot
if (!$Baseline) { $Baseline = Join-Path $PSScriptRoot 'dfm-baseline.json' }

# Raízes que não são páginas padronizadas (shell, login e o frame de opções embutido em Catálogo).
$Skipped = @('RhemAliceFood.Desktop.Shell.Main.dfm', 'RhemAliceFood.Desktop.Shell.Login.dfm', 'RhemAliceFood.Desktop.Catalog.OptionsFrame.dfm')
# Conjunto fechado de classes aceitas como superfície de composição.
$Forbidden = @('TPanel', 'TGroupBox', 'TStringGrid', 'TDBGrid', 'TPageControl', 'TToolBar', 'TActionList')
$CardPadding = @{ 'Padding.Left' = '24'; 'Padding.Top' = '16'; 'Padding.Right' = '24'; 'Padding.Bottom' = '8' }

function Read-Dfm([string]$path) {
    $lines = Get-Content -LiteralPath $path -Encoding UTF8
    $stack = New-Object System.Collections.Stack
    $objects = New-Object System.Collections.ArrayList
    $last = $null
    foreach ($line in $lines) {
        if ($line -match '^\s*object\s+(?<name>\w+)\s*:\s*(?<class>[\w.]+)\s*$') {
            $obj = [pscustomobject]@{
                Name = $Matches.name; Class = $Matches.class; Props = @{}; Parent = $null
                Children = (New-Object System.Collections.ArrayList)
            }
            $parentObj = $null
            foreach ($frame in $stack) { if ($frame.Kind -eq 'object') { $parentObj = $frame.Object; break } }
            if ($null -ne $parentObj) {
                $obj.Parent = $parentObj
                [void]$parentObj.Children.Add($obj)
            }
            [void]$objects.Add($obj)
            [void]$stack.Push(@{ Kind = 'object'; Object = $obj })
            $last = $obj
            continue
        }
        if ($line -match '^\s*item\s*$') { [void]$stack.Push(@{ Kind = 'item' }); $last = $null; continue }
        if ($line -match '^\s*end\s*$') { if ($stack.Count -gt 0) { [void]$stack.Pop() }; $last = $null; continue }
        if ($line -match '^\s*(?<name>[A-Za-z0-9_.]+)\s*=\s*(?<value>.*?)\s*$') {
            if ($stack.Count -eq 0) { continue }
            $pushed = $stack.Peek()
            if ($pushed.Kind -eq 'object') { $pushed.Object.Props[$Matches.name] = $Matches.value }
            continue
        }
        if ($line -match '^\s*<.*>\s*$') { continue }  # marcadores de item de coleção
    }
    return $objects[0]
}

function Get-Ancestors($obj) {
    $list = New-Object System.Collections.ArrayList
    $p = $obj.Parent
    while ($null -ne $p) { [void]$list.Add($p); $p = $p.Parent }
    return $list
}

function Get-Descendants($obj) {
    $list = New-Object System.Collections.ArrayList
    foreach ($child in $obj.Children) {
        [void]$list.Add($child)
        foreach ($nested in Get-Descendants $child) { [void]$list.Add($nested) }
    }
    return $list
}

function Add-Finding($list, $file, $rule, $severity, $name, $message) {
    [void]$list.Add([pscustomobject]@{
        file = $file; rule = $rule; severity = $severity; component = $name; message = $message
    })
}

# Arquétipo declarado na unit irmã: "// Arquétipo: consulta|abas|modal" nas primeiras linhas.
function Get-Archetype([string]$dfmPath) {
    $pas = [IO.Path]::ChangeExtension($dfmPath, '.pas')
    if (!(Test-Path $pas)) { return '' }
    foreach ($line in (Get-Content -LiteralPath $pas -Encoding UTF8 -TotalCount 60)) {
        if ($line -match 'Arqu[eé]tipo\s*:\s*(consulta|abas|modal)') { return $Matches[1].ToLowerInvariant() }
    }
    return ''
}

function Test-Archetype($findings, $relative, $rootObject, $all, [string]$archetype) {
    $page = @($rootObject.Children | Where-Object { $_.Name -eq 'PageBody' })
    $cards = @($all | Where-Object { $_.Class -eq 'TRhemCard' })
    $hasCard = { param($name) [bool](@($cards | Where-Object { $_.Name -eq $name }).Count) }
    $actionCard = @($cards | Where-Object { $_.Props['Align'] -eq 'alBottom' -and
        @($_.Children | Where-Object { $_.Class -eq 'TRhemButton' }).Count -gt 0 })
    switch ($archetype) {
        'consulta' {
            if (!(& $hasCard 'HeaderCard')) { Add-Finding $findings $relative 'R6-archetype' 'error' 'HeaderCard' 'Consulta sem card HeaderCard.' }
            if (!(& $hasCard 'FooterBar')) { Add-Finding $findings $relative 'R6-archetype' 'error' 'FooterBar' 'Consulta sem card FooterBar.' }
            if (@($all | Where-Object { $_.Class -eq 'TRhemDataGrid' }).Count -eq 0) {
                Add-Finding $findings $relative 'R6-archetype' 'error' $rootObject.Name 'Consulta sem TRhemDataGrid.'
            }
            $editor = @($all | Where-Object { $_.Class -eq 'TRhemCard' -and $_.Name -match 'Editor$' -and $_.Props['Visible'] -eq 'False' })
            if ($editor.Count -eq 0) { Add-Finding $findings $relative 'R6-archetype' 'error' 'Editor' 'Consulta sem card Editor oculto.' }
            elseif ($actionCard.Count -eq 0) { Add-Finding $findings $relative 'R6-archetype' 'error' 'Editor' 'Editor sem card de ações (Align = alBottom com botões).' }
        }
        'abas' {
            $tabs = @($all | Where-Object { $_.Class -eq 'TRhemTabBar' -and $_.Name -eq 'TabsMain' })
            if ($tabs.Count -eq 0 -or !$tabs[0].Props['CardPanel']) {
                Add-Finding $findings $relative 'R6-archetype' 'error' 'TabsMain' 'Abas sem TabsMain: TRhemTabBar com CardPanel.'
            }
            $panel = @($all | Where-Object { $_.Class -eq 'TCardPanel' })
            if ($panel.Count -eq 0) { Add-Finding $findings $relative 'R6-archetype' 'error' 'CardPanel' 'Abas sem TCardPanel.' }
            else {
                $tabCards = @($panel[0].Children | Where-Object { $_.Class -eq 'TCard' })
                if ($tabCards.Count -lt 2) { Add-Finding $findings $relative 'R6-archetype' 'error' $panel[0].Name 'TCardPanel com menos de duas abas (TCard).' }
                if (@($panel[0].Children | ForEach-Object { Get-Descendants $_ } | Where-Object { $_.Class -eq 'TRhemDataGrid' }).Count -eq 0) {
                    Add-Finding $findings $relative 'R6-archetype' 'error' $panel[0].Name 'Abas sem TRhemDataGrid em nenhum TCard.'
                }
            }
            if (!(& $hasCard 'HeaderCard')) { Add-Finding $findings $relative 'R6-archetype' 'error' 'HeaderCard' 'Abas sem card HeaderCard.' }
            if (!(& $hasCard 'FooterBar')) { Add-Finding $findings $relative 'R6-archetype' 'error' 'FooterBar' 'Abas sem card FooterBar.' }
        }
        'modal' {
            if ($rootObject.Class -match 'Frame$') {
                Add-Finding $findings $relative 'R6-archetype' 'error' $rootObject.Name 'Modal declarado como TFrame; use TForm (bsDialog).'
            }
            if ($rootObject.Props['BorderStyle'] -ne 'bsDialog') {
                Add-Finding $findings $relative 'R6-archetype' 'error' $rootObject.Name 'Modal sem BorderStyle = bsDialog.'
            }
            if ($page.Count -eq 0) { Add-Finding $findings $relative 'R6-archetype' 'error' $rootObject.Name 'Modal sem PageBody.' }
            $primary = @($all | Where-Object { $_.Class -eq 'TRhemButton' -and $_.Props['Kind'] -eq 'bkPrimary' })
            if ($primary.Count -eq 0) { Add-Finding $findings $relative 'R6-archetype' 'error' $rootObject.Name 'Modal sem ação primária (bkPrimary).' }
            elseif ($actionCard.Count -eq 0) { Add-Finding $findings $relative 'R6-archetype' 'error' $rootObject.Name 'Modal sem card de ações (Align = alBottom).' }
        }
    }
}

function Test-Dfm([string]$file, [string]$relative, [string]$archetype) {
    $findings = New-Object System.Collections.ArrayList
    $rootObject = Read-Dfm $file
    if ($null -eq $rootObject) { Add-Finding $findings $relative 'R0-parse' 'error' '' 'DFM sem objeto raiz reconhecível.'; return $findings }
    $all = @($rootObject) + @(Get-Descendants $rootObject)
    if ($Skipped -notcontains (Split-Path -Leaf $file)) {
        # R1 — página padrão.
        $page = @($rootObject.Children | Where-Object { $_.Name -eq 'PageBody' })
        if ($page.Count -eq 0) {
            Add-Finding $findings $relative 'R1-pagebody' 'error' $rootObject.Name 'Sem PageBody: TRhemCard na raiz.'
        } else {
            $p = $page[0]
            if ($p.Props['Align'] -ne 'alClient') { Add-Finding $findings $relative 'R1-align' 'error' 'PageBody' 'PageBody sem Align = alClient.' }
            if ($p.Props['Variant'] -ne 'cvPage') { Add-Finding $findings $relative 'R1-variant' 'warn' 'PageBody' "PageBody com Variant '$($p.Props['Variant'])'; o padrão é cvPage." }
            # Modais usam o padding próprio do arquétipo (16 uniforme, como Pin.dfm); o padding
            # 24/16/24/8 é a moldura das páginas do desktop.
            if ($archetype -ne 'modal') {
                foreach ($key in $CardPadding.Keys) {
                    $value = $p.Props[$key]
                    if ($null -ne $value -and $value -ne $CardPadding[$key]) {
                        Add-Finding $findings $relative 'R1-padding' 'warn' 'PageBody' "$key = $value; o padrão é $($CardPadding[$key])."
                    }
                }
            }
        }
    }
    # R2 — ações sempre em card; save/cancel no rodapé.
    foreach ($obj in $all) {
        if ($obj.Class -ne 'TRhemButton') { continue }
        $card = $null
        foreach ($ancestor in Get-Ancestors $obj) { if ($ancestor.Class -eq 'TRhemCard') { $card = $ancestor; break } }
        if ($null -eq $card) { Add-Finding $findings $relative 'R2-button-card' 'error' $obj.Name 'Botão fora de TRhemCard.'; continue }
        if ($obj.Name -match '^Button(Save|Cancel)$' -and $card.Props['Align'] -ne 'alBottom') {
            Add-Finding $findings $relative 'R2-footer-align' 'warn' $obj.Name "Ação '$($obj.Name)' no card '$($card.Name)' sem Align = alBottom."
        }
    }
    # R3 — classes proibidas.
    foreach ($obj in $all) {
        if ($Forbidden -contains $obj.Class) {
            Add-Finding $findings $relative 'R3-class' 'error' $obj.Name "$($obj.Class) é proibido; use os componentes Rhema."
        }
    }
    # R4 — estilo fixado fora da raiz.
    foreach ($obj in $all) {
        if ($obj -eq $rootObject) { continue }
        foreach ($key in @('Font.Name', 'Font.Color', 'Font.Height', 'Font.Size', 'Color', 'StyleName')) {
            if ($obj.Props.ContainsKey($key)) {
                Add-Finding $findings $relative 'R4-style' 'warn' $obj.Name "$key = $($obj.Props[$key]) fora da raiz; o tema define esse valor."
                break
            }
        }
    }
    # R5 — contrato do editor embutido: card *Editor oculto (ciclo de vida do CRUD) com ações
    # primária e secundária no card de rodapé.
    $editors = @($all | Where-Object { $_.Class -eq 'TRhemCard' -and $_.Name -match 'Editor$' -and $_.Props['Visible'] -eq 'False' })
    foreach ($editor in $editors) {
        $editorButtons = @(Get-Descendants $editor | Where-Object { $_.Class -eq 'TRhemButton' })
        if ($editorButtons.Count -eq 0) { Add-Finding $findings $relative 'R5-editor-contract' 'error' $editor.Name 'Editor oculto sem ações de salvar/cancelar.'; continue }
        $primary = @($editorButtons | Where-Object { $_.Props['Kind'] -eq 'bkPrimary' })
        $secondary = @($editorButtons | Where-Object { $_.Props['Kind'] -eq 'bkSecondary' })
        if ($primary.Count -eq 0) { Add-Finding $findings $relative 'R5-editor-contract' 'error' $editor.Name 'Editor sem ação primária (Kind = bkPrimary).' }
        if ($secondary.Count -eq 0) { Add-Finding $findings $relative 'R5-editor-contract' 'error' $editor.Name 'Editor sem ação secundária (Kind = bkSecondary).' }
    }
    # R7 — respiro interno. Indicadores (tsMetric) e páginas/linhas de layout ficam com o componente.
    foreach ($obj in $all) {
        if ($obj.Class -ne 'TRhemCard' -or $obj.Children.Count -eq 0) { continue }
        # Moldura de grid/lista/gráfico: o próprio controle tem o respiro interno.
        if (@($obj.Children | Where-Object { $_.Class -in @('TRhemDataGrid', 'TVirtualStringTree', 'TScrollBox', 'TCardPanel') }).Count) { continue }
        if ($obj.Props['Variant'] -in @('cvPage', 'cvTransparent') -or $obj.Props['TitleStyle'] -eq 'tsMetric') { continue }
        foreach ($key in @('Padding.Left', 'Padding.Right')) {
            if ($obj.Props.ContainsKey($key) -and [int]$obj.Props[$key] -lt 12) {
                Add-Finding $findings $relative 'R7-spacing' 'error' $obj.Name "$key = $($obj.Props[$key]); o mínimo é 12 (conteúdo colado na borda)."
                break
            }
        }
    }
    # R6 — fingerprint do arquétipo declarado na unit (docs/standards/desktop-frame-grammar.md).
    if ($archetype) { Test-Archetype $findings $relative $rootObject $all $archetype }
    return $findings
}

$targets = @()
if ($Files.Count -gt 0) {
    foreach ($entry in $Files) {
        foreach ($f in ($entry -split ',')) {
            if (!$f) { continue }
            $full = if ([IO.Path]::IsPathRooted($f)) { $f } else { Join-Path $root $f }
            if (Test-Path $full) { $targets += (Resolve-Path $full).ProviderPath } else { Write-Warning "ignorado (inexistente): $f" }
        }
    }
} else {
    $targets = @(Get-ChildItem -Path (Join-Path $root 'src\delphi\desktop') -Filter '*.dfm' -Recurse | ForEach-Object { $_.FullName })
}

function Get-Relative($base, $path) {
    $prefix = [IO.Path]::GetFullPath($base).TrimEnd('\') + '\'
    return [IO.Path]::GetFullPath($path).Substring($prefix.Length)
}
$findings = New-Object System.Collections.ArrayList
foreach ($target in $targets) {
    $relative = (Get-Relative $root $target).Replace('\', '/')
    foreach ($f in (Test-Dfm $target $relative (Get-Archetype $target))) { [void]$findings.Add($f) }
}

$baselineSet = @{}
if ((Test-Path $Baseline) -and !$UpdateBaseline) {
    foreach ($key in (Get-Content -LiteralPath $Baseline -Encoding UTF8 | ConvertFrom-Json)) { $baselineSet[$key] = $true }
}
function Get-Key($f) { return "$($f.file)|$($f.rule)|$($f.component)" }

if ($UpdateBaseline) {
    $keys = @($findings | ForEach-Object { Get-Key $_ } | Sort-Object -Unique)
    Set-Content -LiteralPath $Baseline -Encoding UTF8 -Value (ConvertTo-Json $keys -Compress)
    Write-Output "Baseline atualizada: $($keys.Count) exceções congeladas em $Baseline"
    return
}

$new = @($findings | Where-Object { !$baselineSet.ContainsKey((Get-Key $_)) })
$known = $findings.Count - $new.Count

if ($Json) {
    ConvertTo-Json @{ new = $new; baselined = $known; total = $findings.Count } -Depth 5
} else {
    $byFile = $new | Group-Object file | Sort-Object Name
    foreach ($group in $byFile) {
        Write-Output $group.Name
        foreach ($f in $group.Group) { Write-Output ("  [{0}] {1}: {2} ({3})" -f $f.severity.ToUpperInvariant(), $f.rule, $f.message, $f.component) }
    }
    Write-Output "check-dfm: $($new.Count) nova(s), $known na baseline, $($findings.Count) no total."
}

$errors = @($new | Where-Object { $_.severity -eq 'error' })
if ($errors.Count -gt 0) { exit 1 }
if ($Strict -and $new.Count -gt 0) { exit 1 }
