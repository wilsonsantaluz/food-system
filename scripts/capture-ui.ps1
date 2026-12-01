<#
.SYNOPSIS
  Capturas reais do administrativo VCL (temas claro e escuro) usando a base de demonstração.

.DESCRIPTION
  Inicia a API da demonstração (scripts\demo.ps1 seed precisa ter sido executado), abre o
  administrativo, entra com o administrador da demonstração, navega pelas telas e salva PNGs
  em build\evidence\ui (ou -Output). Nada é alterado na base além da sessão de login.
#>
param(
    [string]$DataDir = (Join-Path $env:LOCALAPPDATA 'RhemAliceFood-Demo'),
    [int]$Port = 8091,
    [string]$Output = '',
    [int]$Width = 1600,
    [int]$Height = 900,
    [string[]]$Pages = @('floor')
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class UiProbe {
  public delegate bool EnumProc(IntPtr hwnd, IntPtr data);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr parent, EnumProc callback, IntPtr data);
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc callback, IntPtr data);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr hwnd, StringBuilder text, int count);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr hwnd, StringBuilder text, int count);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr SendMessage(IntPtr hwnd, uint msg, IntPtr wp, IntPtr lp);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool PostMessage(IntPtr hwnd, uint msg, IntPtr wp, IntPtr lp);
  [DllImport("user32.dll", CharSet=CharSet.Unicode, EntryPoint="SendMessageW")] public static extern IntPtr TextMessage(IntPtr hwnd, uint msg, IntPtr wp, StringBuilder text);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out RECT rect);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hwnd, IntPtr dc, uint flags);
  [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
  [DllImport("user32.dll")] public static extern IntPtr GetParent(IntPtr hwnd);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hwnd);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hwnd, int command);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hwnd, IntPtr after, int x, int y, int w, int h, uint flags);
  public static IntPtr Find(IntPtr root, string value, bool byClass) {
    IntPtr found = IntPtr.Zero;
    EnumChildWindows(root, (h,d) => {
      var b = new StringBuilder(1024);
      if (byClass) GetClassName(h,b,b.Capacity); else GetWindowText(h,b,b.Capacity);
      if (b.ToString() == value) { found=h; return false; } return true;
    }, IntPtr.Zero);
    return found;
  }
  public static IntPtr FindNth(IntPtr root, string className, int index) {
    int current=0; IntPtr found=IntPtr.Zero;
    EnumChildWindows(root,(h,d)=>{
      var b=new StringBuilder(256); GetClassName(h,b,b.Capacity);
      if(b.ToString()==className && current++==index) {found=h;return false;} return true;
    },IntPtr.Zero); return found;
  }
  public static IntPtr TopWindow(int processId, string className) {
    IntPtr found = IntPtr.Zero;
    EnumWindows((h,d) => {
      uint pid; GetWindowThreadProcessId(h,out pid);
      var b = new StringBuilder(256); GetClassName(h,b,b.Capacity);
      if (pid == (uint)processId && b.ToString() == className && IsWindowVisible(h)) { found = h; return false; }
      return true;
    }, IntPtr.Zero);
    return found;
  }
  public static string ComboItem(IntPtr hwnd, int index) {
    var b = new StringBuilder(1024); TextMessage(hwnd,0x0148,new IntPtr(index),b); return b.ToString();
  }
  public static void SetText(IntPtr hwnd, string text) { TextMessage(hwnd,0x000C,IntPtr.Zero,new StringBuilder(text)); }
}
'@
[void][UiProbe]::SetThreadDpiAwarenessContext([IntPtr](-4))

$root = Split-Path -Parent $PSScriptRoot
$buildDirectory = Join-Path $root 'build\delphi'
if ($env:RHEMALICE_FOOD_BUILD_DIR) { $buildDirectory = $env:RHEMALICE_FOOD_BUILD_DIR }
if (!$Output) { $Output = Join-Path $root 'build\evidence\ui' }
New-Item -ItemType Directory -Force $Output | Out-Null
$credFile = Join-Path $DataDir 'demo-credentials.txt'
if (!(Test-Path $credFile)) { throw 'Base de demonstração inexistente: execute scripts\demo.ps1 seed.' }
$cred = @{}; foreach ($l in Get-Content $credFile -Encoding UTF8) { if ($l -match '^(\w+)=(.*)$') { $cred[$Matches[1]] = $Matches[2] } }

function Start-App([string]$exe, [switch]$Server) {
    $info = [Diagnostics.ProcessStartInfo]::new((Join-Path $buildDirectory $exe))
    $info.UseShellExecute = $false
    $info.EnvironmentVariables['RHEMALICE_FOOD_DATA_DIR'] = $DataDir
    $info.EnvironmentVariables['RHEMALICE_FOOD_API_PORT'] = [string]$Port
    $info.EnvironmentVariables['RHEMALICE_FOOD_DESKTOP_DATA_DIR'] = Join-Path $DataDir 'desktop-capture'
    if ($Server) { $info.CreateNoWindow = $true; $info.RedirectStandardInput = $true }
    return [Diagnostics.Process]::Start($info)
}
function Wait-Window($class) {
    for ($i = 0; $i -lt 150; $i++) {
        $h = [UiProbe]::TopWindow($script:desktop.Id, $class)
        if ($h -ne [IntPtr]::Zero) { $script:window = $h; return }
        Start-Sleep -Milliseconds 100
    }
    throw "Janela $class não apareceu."
}
function Find-Control($text, $byClass = $false) {
    $h = [UiProbe]::Find($script:window, $text, $byClass)
    if ($h -eq [IntPtr]::Zero) { throw "Controle não encontrado: $text" }
    return $h
}
function Capture($name) {
    Start-Sleep -Milliseconds 500
    $r = [UiProbe+RECT]::new(); [void][UiProbe]::GetWindowRect($script:window, [ref]$r)
    $img = [Drawing.Bitmap]::new($r.Right - $r.Left, $r.Bottom - $r.Top)
    $g = [Drawing.Graphics]::FromImage($img); $dc = $g.GetHdc()
    try { if (![UiProbe]::PrintWindow($script:window, $dc, 2)) { throw 'PrintWindow falhou.' } }
    finally { $g.ReleaseHdc($dc); $g.Dispose() }
    try { $img.Save((Join-Path $Output $name), [Drawing.Imaging.ImageFormat]::Png) } finally { $img.Dispose() }
    Write-Output "captura: $name"
}
function Click-Panel($text) {
    $h = Find-Control $text
    [void][UiProbe]::SendMessage($h, 0x0201, [IntPtr]1, [IntPtr]0x000A000A)
    [void][UiProbe]::SendMessage($h, 0x0202, [IntPtr]::Zero, [IntPtr]0x000A000A)
    Start-Sleep -Milliseconds 1500
}
function Select-Tab($frame, $index) {
    # A barra de abas principal é a mais larga (as demais são filtros de situação).
    $tabs = [IntPtr]::Zero; $best = 0
    for ($i = 0; $i -lt 20; $i++) {
        $h = [UiProbe]::FindNth($frame, 'TRhemTabBar', $i)
        if ($h -eq [IntPtr]::Zero) { break }
        $r = [UiProbe+RECT]::new(); [void][UiProbe]::GetWindowRect($h, [ref]$r)
        if (($r.Right - $r.Left) -gt $best) { $best = $r.Right - $r.Left; $tabs = $h }
    }
    [void][UiProbe]::SendMessage($tabs, 0x9A2, [IntPtr]$index, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 1500
}
function Select-GridRow($frame, $gridIndex, $row) {
    $grid = [UiProbe]::FindNth($frame, 'TRhemDataGrid', $gridIndex)
    [void][UiProbe]::SendMessage($grid, 0x9A4, [IntPtr]$row, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 400
}
function Select-VisibleGridRow($frame, $row) {
    # Grade da aba ativa (as demais ficam ocultas no TCardPanel).
    for ($i = 0; $i -lt 20; $i++) {
        $grid = [UiProbe]::FindNth($frame, 'TRhemDataGrid', $i)
        if ($grid -eq [IntPtr]::Zero) { break }
        if ([UiProbe]::IsWindowVisible($grid)) {
            [void][UiProbe]::SendMessage($grid, 0x9A4, [IntPtr]$row, [IntPtr]::Zero)
            Start-Sleep -Milliseconds 600
            return
        }
    }
}
function Test-DarkWindow {
    # Fundo da área de conteúdo (abaixo do cabeçalho, à direita do menu): escuro no Glow.
    $r = [UiProbe+RECT]::new(); [void][UiProbe]::GetWindowRect($script:window, [ref]$r)
    $img = [Drawing.Bitmap]::new($r.Right - $r.Left, $r.Bottom - $r.Top)
    $g = [Drawing.Graphics]::FromImage($img); $dc = $g.GetHdc()
    try { [void][UiProbe]::PrintWindow($script:window, $dc, 2) } finally { $g.ReleaseHdc($dc); $g.Dispose() }
    try { $c = $img.GetPixel([int](($r.Right - $r.Left) * 0.6), 140); return $c.GetBrightness() -lt 0.4 }
    finally { $img.Dispose() }
}
function Set-Style($name) {
    for ($i = 0; $i -lt 300; $i++) {
        $combo = [UiProbe]::FindNth($script:window, 'TComboBox', $i)
        if ($combo -eq [IntPtr]::Zero) { break }
        $count = [UiProbe]::SendMessage($combo, 0x0146, [IntPtr]::Zero, [IntPtr]::Zero).ToInt32()
        for ($j = 0; $j -lt $count; $j++) {
            if ([UiProbe]::ComboItem($combo, $j) -eq $name) {
                [void][UiProbe]::SendMessage($combo, 0x014E, [IntPtr]$j, [IntPtr]::Zero)
                [void][UiProbe]::SendMessage([UiProbe]::GetParent($combo), 0x0111, [IntPtr]0x10000, $combo)
                Start-Sleep -Milliseconds 1500
                Wait-Window 'TMainForm' # a troca de estilo recria as janelas
                return
            }
        }
    }
    # Cabeçalho atual: um botão alterna claro/escuro; só clica se o tema atual não for o pedido.
    if ((Test-DarkWindow) -eq ($name -eq 'Glow')) { return }
    $toggle = Find-Control 'Alternar tema claro/escuro'
    [void][UiProbe]::SendMessage($toggle, 0x0201, [IntPtr]1, [IntPtr]0x000A000A)
    [void][UiProbe]::SendMessage($toggle, 0x0202, [IntPtr]::Zero, [IntPtr]0x000A000A)
    Start-Sleep -Milliseconds 1500
    Wait-Window 'TMainForm'
}

$server = Start-App 'RhemAliceFood.Server.exe' -Server
$script:desktop = $null
try {
    for ($i = 0; $i -lt 80; $i++) { try { [void](Invoke-RestMethod "http://127.0.0.1:$Port/health" -UseBasicParsing); break } catch { Start-Sleep -Milliseconds 150 } }
    $script:desktop = Start-App 'RhemAliceFood.Desktop.exe'
    Wait-Window 'TLoginForm'
    $login = [UiProbe]::FindNth($script:window, 'TEdit', 0); $password = [UiProbe]::FindNth($script:window, 'TEdit', 1)
    if ([UiProbe]::SendMessage($login, 0x00D2, [IntPtr]::Zero, [IntPtr]::Zero).ToInt32() -ne 0) { $t = $login; $login = $password; $password = $t }
    [UiProbe]::SetText($login, $cred.login); [UiProbe]::SetText($password, $cred.password)
    [void][UiProbe]::SendMessage((Find-Control 'Entrar no sistema'), 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero)
    Wait-Window 'TMainForm'
    [void][UiProbe]::ShowWindow($script:window, 9)
    [void][UiProbe]::SetWindowPos($script:window, [IntPtr]::Zero, 0, 0, $Width, $Height, 0x0004)
    Start-Sleep -Milliseconds 2500
    foreach ($style in @('Glow', 'Windows Modern')) {
        Set-Style $style
        $tag = if ($style -eq 'Glow') { 'dark' } else { 'light' }
        if ($Pages -contains 'floor') {
            Click-Panel 'Salão e mesas'
            $frame = Find-Control 'TFloorFrame' $true
            Select-Tab $frame 0
            Select-GridRow $frame 0 0
            Capture "floor-rooms-$tag.png"
            Select-Tab $frame 1
            Select-GridRow $frame 1 2
            Capture "floor-tables-$tag.png"
            Select-Tab $frame 2
            Capture "floor-map-$tag.png"
        }
        if ($Pages -contains 'terminals') {
            # Fase 9.2: aba Terminais (cartão 3; a grade dos terminais é a terceira do quadro).
            Click-Panel 'Salão e mesas'
            $frame = Find-Control 'TFloorFrame' $true
            Select-Tab $frame 3
            Select-VisibleGridRow $frame 0
            Capture "terminals-list-$tag.png"
            Select-VisibleGridRow $frame 1
            $button = Find-Control 'Gerar código'
            [void][UiProbe]::SendMessage($button, 0x0201, [IntPtr]1, [IntPtr]0x000A000A)
            [void][UiProbe]::SendMessage($button, 0x0202, [IntPtr]::Zero, [IntPtr]0x000A000A)
            Start-Sleep -Milliseconds 2500
            Capture "terminals-code-$tag.png"
        }
        if ($Pages -contains 'network') {
            # Fase 9.6: modal "Rede e tablets" (ShowModal: clique postado para não bloquear o script).
            Click-Panel 'Salão e mesas'
            $frame = Find-Control 'TFloorFrame' $true
            Select-Tab $frame 3
            $button = Find-Control 'Rede e tablets'
            [void][UiProbe]::PostMessage($button, 0x0201, [IntPtr]1, [IntPtr]0x000A000A)
            [void][UiProbe]::PostMessage($button, 0x0202, [IntPtr]::Zero, [IntPtr]0x000A000A)
            $main = $script:window
            Wait-Window 'TNetworkForm'
            Start-Sleep -Milliseconds 3000
            Capture "network-app-$tag.png"
            $tabs = [UiProbe]::FindNth($script:window, 'TRhemTabBar', 0)
            [void][UiProbe]::SendMessage($tabs, 0x9A2, [IntPtr]1, [IntPtr]::Zero)
            Start-Sleep -Milliseconds 800
            Capture "network-ca-$tag.png"
            [void][UiProbe]::PostMessage($script:window, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero)
            Start-Sleep -Milliseconds 800
            $script:window = $main
        }
        if ($Pages -contains 'catalog') {
            Click-Panel 'Catálogo'
            $frame = Find-Control 'TCatalogFrame' $true
            Select-Tab $frame 0
            Start-Sleep -Milliseconds 4000   # miniaturas carregadas em segundo plano
            Capture "catalog-products-$tag.png"
            Select-GridRow $frame 0 1
            Start-Sleep -Milliseconds 2500
            Capture "catalog-product-edit-$tag.png"
            Select-Tab $frame 1
            Select-GridRow $frame 1 0
            Capture "catalog-categories-$tag.png"
        }
        foreach ($p in @(@('menus', 'Cardápios e preços', 'TMenusFrame'), @('organization', 'Organização', 'TOrganizationFrame'), @('users', 'Usuários e perfis', 'TUsersFrame'))) {
            if ($Pages -contains $p[0]) {
                Click-Panel $p[1]
                $frame = Find-Control $p[2] $true
                Select-GridRow $frame 0 0
                Capture ("{0}-{1}.png" -f $p[0], $tag)
            }
        }
        if ($Pages -contains 'options') {
            Click-Panel 'Catálogo'
            $frame = Find-Control 'TCatalogFrame' $true
            Select-Tab $frame 4
            $optionsFrame = $frame
            $combo = [IntPtr]::Zero
            for ($candidateIndex = 0; $candidateIndex -lt 100; $candidateIndex++) {
                $candidate = [UiProbe]::FindNth($optionsFrame, 'TComboBox', $candidateIndex)
                if ($candidate -eq [IntPtr]::Zero) { break }
                if ([UiProbe]::ComboItem($candidate, 0) -eq 'Perguntas') { $combo = $candidate; break }
            }
            if ($combo -eq [IntPtr]::Zero) { throw 'Seletor de cadastro de complementos ausente.' }
            for ($kind = 0; $kind -lt 3; $kind++) {
                [void][UiProbe]::SendMessage($combo, 0x014E, [IntPtr]$kind, [IntPtr]::Zero)
                [void][UiProbe]::SendMessage([UiProbe]::GetParent($combo), 0x0111, [IntPtr]0x10000, $combo)
                Start-Sleep -Milliseconds 1200
                $list = [UiProbe]::FindNth($optionsFrame, 'TListBox', 0)
                [void][UiProbe]::SendMessage($list, 0x0186, [IntPtr]::Zero, [IntPtr]::Zero)
                [void][UiProbe]::SendMessage([UiProbe]::GetParent($list), 0x0111, [IntPtr]0x10000, $list)
                Capture "catalog-options-$kind-$tag.png"
            }
        }
        if ($Pages -contains 'orders') { Click-Panel 'Pedidos'; Capture "orders-options-$tag.png" }
        if ($Pages -contains 'printing') {
            Click-Panel 'Impressão'
            $frame = Find-Control 'TPrintingFrame' $true
            for ($tab = 0; $tab -lt 4; $tab++) {
                Select-Tab $frame $tab
                Select-GridRow $frame $tab 0
                Capture "printing-$tab-$tag.png"
            }
        }
        if ($Pages -contains 'company-logo') {
            Click-Panel 'Organização'
            $frame = Find-Control 'TOrganizationFrame' $true
            Select-Tab $frame 1
            Select-GridRow $frame 1 0
            Start-Sleep -Milliseconds 1500
            Capture "company-logo-$tag.png"
        }
        if ($Pages -contains 'dashboard') { Click-Panel 'Dashboard'; Capture "dashboard-$tag.png" }
    }
} finally {
    if ($script:desktop -and !$script:desktop.HasExited) { $script:desktop.Kill() }
    if (!$server.HasExited) { $server.StandardInput.WriteLine(''); if (!$server.WaitForExit(8000)) { $server.Kill() } }
}
